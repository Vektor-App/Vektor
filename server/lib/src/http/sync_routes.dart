import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../engine/feed_builder.dart';
import '../ids.dart';
import '../limits.dart';
import '../log.dart';
import '../store/change_log.dart';
import '../store/rev_notifier.dart';
import '../store/scoped_db.dart';
import '../store/shared_store.dart';
import '../store/sync_store.dart';
import 'json_response.dart';

class SyncRoutes {
  SyncRoutes(
    this._store,
    this._settleShared,
    this._revs,
    this._clock,
    this._log,
  );

  final SyncStore _store;
  final Future<void> Function(UserId userId) _settleShared;
  final RevNotifier _revs;
  final Clock _clock;
  final Log _log;
  final _feeds = FeedBuilder();

  /// The request of each session that may be waiting. A new one ends it.
  final _open = <SessionId, Completer<void>>{};

  /// The `feedFor` of the last answer to each session.
  final _feedDates = <SessionId, LocalDate>{};

  /// Without changes since `since` waits for one up to `wait` seconds, unless
  /// the device wants a feed for another day than the last time. That day is
  /// only compared with itself: "today" of the feed is that of the user, and
  /// the device can be in another time zone.
  Future<Response> sync(Request request, AuthContext auth) async {
    final since = _number(request, 'since');
    final seconds = _number(request, 'wait');
    final feedFor = _date(request, 'feedFor');
    final wait = seconds < maxSyncWait.inSeconds
        ? Duration(seconds: seconds)
        : maxSyncWait;

    final ended = Completer<void>();
    _end(_open[auth.sessionId]);
    _open[auth.sessionId] = ended;

    // Listens before the first read, so no commit is missed in between.
    final changed = _revs.wait(auth.userId, since, wait, ended.future);

    try {
      final hasFeed = feedFor != null;
      final isSameDay = !hasFeed || _feedDates[auth.sessionId] == feedFor;
      var batch = await _read(auth, since, hasFeed: hasFeed);

      if (batch.changes.isEmpty && isSameDay) {
        await changed;
        batch = await _read(auth, since, hasFeed: hasFeed);
      }

      if (feedFor != null && !batch.hasMore) {
        _feedDates[auth.sessionId] = feedFor;
      }

      return jsonResponse(200, batch.toJson());
    } finally {
      _end(ended);
      if (_open[auth.sessionId] == ended) _open.remove(auth.sessionId);
      await changed;
    }
  }

  /// The changes and the feed are from one state of the database. What a joint
  /// payer has deleted changes the transactions of the user only now: nobody
  /// writes those of another one.
  Future<SyncBatch> _read(
    AuthContext auth,
    int since, {
    required bool hasFeed,
  }) async {
    while (true) {
      final batch = await _tryRead(auth, since, hasFeed: hasFeed);
      if (batch != null) return batch;

      await _settleShared(auth.userId);
    }
  }

  /// Null while a joint payer has undone what a transaction was for.
  Future<SyncBatch?> _tryRead(
    AuthContext auth,
    int since, {
    required bool hasFeed,
  }) => _store.snapshot(auth.userId, (db) async {
    // It may have ended while the request waited.
    if (!await db.isSessionOpen(auth.sessionId)) {
      throw const SessionTerminated();
    }

    if ((await findUndoneLinks(db)).isNotEmpty) return null;

    final page = await ChangeLog.since(db, since, maxSyncChanges);
    if (!hasFeed || page.hasMore) return page;

    return SyncBatch(
      rev: page.rev,
      changes: page.changes,
      hasMore: false,
      feed: await _feed(db),
    );
  });

  /// Null also when a sum is beyond the range of [Money]: the changes must
  /// arrive anyway, those that correct the amounts too.
  Future<FeedView?> _feed(ScopedDb db) async {
    try {
      return await _feeds.feedFor(db, _clock.now());
    } on MoneyOutOfRange catch (e) {
      _log.error('feed', e);

      return null;
    }
  }

  void _end(Completer<void>? request) {
    if (request != null && !request.isCompleted) request.complete();
  }
}

/// An app that knows no feed does not send it and gets none.
LocalDate? _date(Request request, String name) {
  final text = request.url.queryParameters[name];
  if (text == null) return null;

  try {
    return LocalDate.parse(text);
  } on FormatException {
    throw DomainError.invalidPayload(name);
  }
}

/// Zero or more.
int _number(Request request, String name) {
  final value = int.tryParse(request.url.queryParameters[name] ?? '');

  return value == null || value < 0
      ? throw DomainError.invalidPayload(name)
      : value;
}
