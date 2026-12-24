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

/// Sends the commands of one session and keeps its replica up to date.
class SyncEngine {
  SyncEngine({
    required this._api,
    required this._store,
    required this._clock,
    required this._onWipe,
  });

  final ApiClient _api;
  final ReplicaStore _store;
  final Clock _clock;

  /// Deletes the data of the user. Called once, when nothing uses the store.
  final Future<void> Function() _onWipe;

  Job<void>? _syncing;
  Job<FlushReport>? _flushing;
  Future<void>? _wiping;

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
    if (!_status.online && (_syncing?.isActive ?? false)) {
      throw const ConnectionNeeded();
    }

    try {
      return await _api.command(command);
    } on SessionTerminated {
      _wipe();
      rethrow;
    }
  }

  /// Completes when the command is in the outbox. It is sent by [flush].
  Future<void> record(Command command) async {
    await _store.enqueue(command);
    unawaited(flush());
  }

  /// Sends the outbox in the order of creation, one command at a time, until it
  /// is empty, a sign-in is needed or [stop] is called. Without a connection it
  /// goes on trying. A call during a flush joins it.
  Future<FlushReport> flush() {
    _hasNewRecords = true;
    // Read now: a sync may be faster than the first command.
    final lastSyncAt = _store.lastSyncAt;
    final job = _flushing = Job.start(
      _flushing,
      (job) => _sendAll(job, lastSyncAt),
    );

    return job.done;
  }

  /// Keeps the replica up to date until [stop]. Throws [SessionExpired] or
  /// `passwordChangeRequired` when the user has to act first. A second call
  /// joins the first.
  Future<void> run() => (_syncing = Job.start(_syncing, _syncAll)).done;

  /// Ends [run] and [flush]: the long-poll and the pauses at once, a command
  /// that is being sent gets its answer. Completes when the engine no longer
  /// uses the store. Both can be started again.
  Future<void> stop() async {
    final jobs = [?_syncing, ?_flushing];

    for (final job in jobs) {
      job.stop();
    }

    await Future.wait([for (final job in jobs) job.settled]);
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

        try {
          await _api.command(command);
        } on DomainError catch (e) {
          if (_needsSignIn.contains(e.code)) {
            job.stop();
            if (e is SessionTerminated) _wipe();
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

        await _store.markSent(command.id);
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
          job.stop();
          _wipe();
          break;
        }

        if (_needsSignIn.contains(e.code)) rethrow;

        _setOnline(false);
        wait = Duration.zero;
        await job.pause(backoff.next());
        continue;
      }

      await _store.applyBatch(batch);
      _setOnline(true);
      backoff.reset();

      final isEarly =
          batch.changes.isEmpty && _clock.now().difference(startedAt) < wait;
      wait = maxSyncWait;
      // Another tab with this session ends the wait: without a pause the two
      // would do it to each other in a loop.
      if (isEarly) await job.pause(earlyAnswerPause);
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

    return SyncBatch(rev: page.rev, changes: changes, hasMore: false);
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

  void _wipe() => unawaited(_wiping ??= stop().then((_) => _onWipe()));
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
