import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../ids.dart';
import '../limits.dart';
import '../store/change_log.dart';
import '../store/rev_notifier.dart';
import '../store/sync_store.dart';
import 'json_response.dart';

class SyncRoutes {
  SyncRoutes(this._store, this._revs);

  final SyncStore _store;
  final RevNotifier _revs;

  /// The request of each session that may be waiting. A new one ends it.
  final _open = <SessionId, Completer<void>>{};

  /// Without changes since `since` waits for one up to `wait` seconds.
  Future<Response> sync(Request request, AuthContext auth) async {
    final since = _number(request, 'since');
    final seconds = _number(request, 'wait');
    final wait = seconds < maxSyncWait.inSeconds
        ? Duration(seconds: seconds)
        : maxSyncWait;

    final ended = Completer<void>();
    _end(_open[auth.sessionId]);
    _open[auth.sessionId] = ended;

    // Listens before the first read, so no commit is missed in between.
    final changed = _revs.wait(auth.userId, since, wait, ended.future);

    try {
      var batch = await _read(auth, since);

      if (batch.changes.isEmpty) {
        await changed;
        batch = await _read(auth, since);
      }

      return jsonResponse(200, batch.toJson());
    } finally {
      _end(ended);
      if (_open[auth.sessionId] == ended) _open.remove(auth.sessionId);
      await changed;
    }
  }

  Future<SyncBatch> _read(AuthContext auth, int since) =>
      _store.snapshot(auth.userId, (db) async {
        // It may have ended while the request waited.
        if (!await db.isSessionOpen(auth.sessionId)) {
          throw const SessionTerminated();
        }

        return ChangeLog.since(db, since, maxSyncChanges);
      });

  void _end(Completer<void>? request) {
    if (request != null && !request.isCompleted) request.complete();
  }
}

/// Zero or more.
int _number(Request request, String name) {
  final value = int.tryParse(request.url.queryParameters[name] ?? '');

  return value == null || value < 0
      ? throw DomainError.invalidPayload(name)
      : value;
}
