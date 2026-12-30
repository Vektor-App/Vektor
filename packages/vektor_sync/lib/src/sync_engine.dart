import 'dart:async';

import 'package:vektor_core/vektor_core.dart';

import 'api_client.dart';
import 'api_errors.dart';
import 'job.dart';
import 'limits.dart';
import 'replica_store.dart';

class SyncStatus {
  const SyncStatus({required this.online, required this.dataAsOf});

  /// Whether the last sync request was answered.
  final bool online;

  /// Null before the first sync.
  final DateTime? dataAsOf;
}

/// What one [SyncEngine.flush] has done.
class FlushReport {
  const FlushReport({
    required this.sent,
    required this.failed,
    required this.wasLongOffline,
  });

  final int sent;
  final int failed;

  /// The last sync before the flush was more than 30 days ago.
  final bool wasLongOffline;
}

const _needsSignIn = {
  DomainErrorCode.sessionExpired,
  DomainErrorCode.sessionTerminated,
  DomainErrorCode.passwordChangeRequired,
  DomainErrorCode.wrongCredentials,
  DomainErrorCode.temporaryPasswordExpired,
};

const _isTemporary = {
  DomainErrorCode.serverUnavailable,
  DomainErrorCode.loginBusy,
  DomainErrorCode.loginLocked,
};

/// Sends the commands of one session and keeps its replica up to date. After
/// [SessionTerminated] it stores and sends nothing more, also when the wipe
/// fails: a new session needs a new engine.
class SyncEngine {
  SyncEngine({
    required this._api,
    required this._store,
    required this._clock,
    required this._onWipe,
    required this._onError,
    this._onFlushed,
    this._onSent,
  });

  final ApiClient _api;
  final ReplicaStore _store;
  final Clock _clock;

  /// Deletes the data of the user. Called when nothing uses the store any more,
  /// and again only by [retryWipe].
  final Future<void> Function() _onWipe;

  /// Gets the errors of a flush started by [record] and of the wipe. A caller of
  /// [flush] or [retryWipe] who has joined that work gets the same error too.
  /// After a failed wipe the data is still on the device.
  final void Function(Object error, StackTrace stack) _onError;

  /// Gets the report of every flush that was not ended by [stop], also of one
  /// started by [record].
  final void Function(FlushReport report)? _onFlushed;

  /// Gets the answer to every command of the outbox that was applied, also while
  /// a [stop] waits for it.
  final void Function(Command command, CommandResult result)? _onSent;

  Job<void>? _syncing;
  Job<FlushReport>? _flushing;
  final _enqueuing = <Future<void>>{};
  var _isTerminated = false;

  /// Null before the wipe and after a failed one.
  Future<void>? _wiping;

  /// How many times [stop] was called. An answer to a request from before the
  /// last one ends nothing.
  var _stops = 0;

  /// The command being sent, until its answer is in the store. Never fails.
  Future<void>? _sending;

  /// The outbox may have changed since the flush has read it.
  var _hasNewRecords = false;

  final _statuses = StreamController<SyncStatus>.broadcast();
  late var _status = SyncStatus(online: true, dataAsOf: _store.lastSyncAt);

  /// Every listener gets the current status first.
  late final Stream<SyncStatus> status = Stream.multi((listener) {
    listener.add(_status);
    final subscription = _statuses.stream.listen(listener.add);
    listener.onCancel = subscription.cancel;
  });

  /// Sends a command that cannot wait. Throws [ConnectionNeeded] without
  /// sending it while [run] finds no server. After [ServerUnavailable] the
  /// command may have been applied: only the same one may be sent again.
  Future<CommandResult> submit(Command command) async {
    if (_isTerminated) throw const SessionTerminated();

    if (!_status.online && (_syncing?.isActive ?? false)) {
      throw const ConnectionNeeded();
    }

    final stops = _stops;

    try {
      return await _api.command(command);
    } on SessionTerminated {
      if (stops == _stops) _terminate();
      rethrow;
    }
  }

  /// Whether the server answers. While [run] finds none, it tries once more at
  /// once and does not wait for the end of its pause.
  Future<bool> checkOnline() async {
    final syncing = _syncing;
    if (_status.online || syncing == null || !syncing.isActive) return true;

    final next = _statuses.stream.first;
    syncing.skipPause();
    await Future.any([next, syncing.settled]);

    return _status.online;
  }

  /// Completes when the command is in the outbox. It is sent by [flush], which
  /// starts here, unless [stop] was called meanwhile.
  Future<void> record(Command command) async {
    if (_isTerminated) throw const SessionTerminated();

    final stops = _stops;
    final enqueued = _store.enqueue(command);
    _enqueuing.add(enqueued);

    try {
      await enqueued;
    } finally {
      _enqueuing.remove(enqueued);
    }

    // The wipe deletes it.
    if (_isTerminated) throw const SessionTerminated();
    // After a stop nothing starts by itself.
    if (stops != _stops) return;

    final last = _flushing;
    final report = flush();
    // A flush that was already running reports to those who started it.
    if (_flushing != last) unawaited(report.then((_) {}, onError: _onError));
  }

  /// Sends the outbox in the order of creation, one command at a time, until it
  /// is empty, a sign-in is needed or [stop] is called. Without a connection it
  /// goes on trying; when [run] gets an answer again, it tries at once. A call
  /// during a flush joins it.
  Future<FlushReport> flush() async {
    if (_isTerminated) {
      return const FlushReport(sent: 0, failed: 0, wasLongOffline: false);
    }

    _hasNewRecords = true;
    // Read now: a sync may be faster than the first command.
    final lastSyncAt = _store.lastSyncAt;
    final stops = _stops;
    final job = _flushing = Job.start(_flushing, (job) async {
      final report = await _sendAll(job, lastSyncAt);
      if (stops == _stops) _onFlushed?.call(report);

      return report;
    });

    return job.done;
  }

  /// Keeps the replica up to date until [stop]. Throws [SessionExpired] or
  /// `passwordChangeRequired` when the user has to act first. A second call
  /// joins the first.
  Future<void> run() async {
    if (_isTerminated) return;

    final last = _syncing;
    final job = _syncing = Job.start(last, _syncAll);
    // What the last run knew about the connection is old.
    if (job != last && !_status.online) _setOnline(true);

    return job.done;
  }

  /// Ends [run] and [flush]: the long-poll and the pauses at once, a command
  /// that is being sent gets its answer. Completes when the engine no longer
  /// uses the store. Both can be started again. A [SessionTerminated] that comes
  /// later in answer to an old request does not wipe.
  Future<void> stop() async {
    _stops++;
    final jobs = [?_syncing, ?_flushing];

    for (final job in jobs) {
      job.stop();
    }

    await Future.wait([
      for (final job in jobs) job.settled,
      for (final enqueued in _enqueuing) enqueued.then((_) {}, onError: (_) {}),
    ]);
  }

  /// Wipes again after a failed wipe, else does nothing.
  Future<void> retryWipe() async {
    if (_isTerminated) await (_wiping ??= _wipe());
  }

  Future<FlushReport> _sendAll(
    Job<FlushReport> job,
    DateTime? lastSyncAt,
  ) async {
    final backoff = _Backoff();
    var sent = 0;
    var failed = 0;

    while (job.isActive) {
      _hasNewRecords = false;
      final entries = await _store.pending();
      // From here on a new record starts a new flush.
      if (entries.isEmpty && !_hasNewRecords) job.stop();

      for (final OutboxEntry(:command) in entries) {
        if (!job.isActive) break;

        final sending = _send(command);
        _sending = sending.then((_) {}, onError: (_) {});

        try {
          await sending;
        } on DomainError catch (e) {
          if (_needsSignIn.contains(e.code)) {
            if (e is SessionTerminated && job.isActive) _terminate();
            job.stop();
            break;
          }

          if (_isTemporary.contains(e.code)) {
            await job.pause(backoff.next());
            break;
          }

          await _store.markFailed(command.id, e);
          failed++;
          backoff.reset();
          continue;
        }

        sent++;
        backoff.reset();
      }
    }

    return FlushReport(
      sent: sent,
      failed: failed,
      wasLongOffline:
          lastSyncAt != null &&
          _clock.now().difference(lastSyncAt) > longOfflineAfter,
    );
  }

  Future<void> _send(Command command) async {
    final result = await _api.command(command);
    await _store.markSent(command.id, result.rev);
    _onSent?.call(command, result);
  }

  Future<void> _syncAll(Job<void> job) async {
    final backoff = _Backoff();
    // The first answer comes at once and shows that the server is there.
    var wait = Duration.zero;

    while (job.isActive) {
      final startedAt = _clock.now();
      final SyncBatch batch;

      try {
        batch = await _readPages(job, wait);
      } on DomainError catch (e) {
        if (!job.isActive) break;

        if (e is SessionTerminated) {
          _terminate();
          break;
        }

        if (_needsSignIn.contains(e.code)) rethrow;

        _setOnline(false);
        wait = Duration.zero;
        await job.pause(backoff.next());
        continue;
      }

      // The batch can have the command that is being sent in it. Only its answer
      // says so, and the store must know it first.
      await _sending;
      await _store.applyBatch(batch);
      _setOnline(true);
      backoff.reset();

      final isEarly =
          batch.changes.isEmpty && _clock.now().difference(startedAt) < wait;
      wait = maxSyncWait;
      // Another tab with this session ends the wait: without a pause the two
      // would do it to each other in a loop.
      if (isEarly) {
        await job.pause(earlyAnswerPause);
      } else {
        _flushing?.skipPause();
      }
    }
  }

  /// All pages as one batch: a page can end in the middle of a command.
  Future<SyncBatch> _readPages(Job<void> job, Duration wait) async {
    Future<SyncBatch> read(int since, Duration wait) =>
        _api.sync(since, _today(), wait, abort: job.untilStop());

    var page = await read(_store.rev, wait);
    final changes = [...page.changes];

    while (page.hasMore) {
      page = await read(page.rev, Duration.zero);
      changes.addAll(page.changes);
    }

    return SyncBatch(
      rev: page.rev,
      changes: changes,
      hasMore: false,
      feed: page.feed,
      feedJson: page.feedJson,
    );
  }

  /// On the calendar of the device.
  LocalDate _today() {
    final now = _clock.now().toLocal();

    return LocalDate(now.year, now.month, now.day);
  }

  void _setOnline(bool online) {
    _status = SyncStatus(online: online, dataAsOf: _store.lastSyncAt);
    _statuses.add(_status);
  }

  void _terminate() {
    if (_isTerminated) return;

    _isTerminated = true;
    unawaited(retryWipe().then((_) {}, onError: _onError));
  }

  Future<void> _wipe() async {
    try {
      await stop();
      await _onWipe();
    } catch (_) {
      _wiping = null;
      rethrow;
    }
  }
}

class _Backoff {
  var _next = firstRetryDelay;

  Duration next() {
    final delay = _next;
    final doubled = delay * 2;
    _next = doubled < maxRetryDelay ? doubled : maxRetryDelay;

    return delay;
  }

  void reset() => _next = firstRetryDelay;
}
