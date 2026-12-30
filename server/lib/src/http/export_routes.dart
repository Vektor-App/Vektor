import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../export/exporter.dart';
import '../ids.dart';
import '../limits.dart';
import '../slots.dart';
import '../store/sync_store.dart';
import 'json_response.dart';

class ExportRoutes {
  ExportRoutes(this._store, Clock clock, {this._encode = _encodeInIsolate})
    : _exporter = Exporter(clock);

  final SyncStore _store;
  final Exporter _exporter;
  final Future<List<int>> Function(Map<String, Object?> file) _encode;
  final _slots = Slots(maxConcurrentExports, wait: exportSlotWait);

  /// One export of a user at once, so nobody fills the queue of the others, or
  /// the memory with files that are read slowly.
  final Set<UserId> _exporting = {};

  /// All rows are from one state of the database.
  Future<Response> export(Request request, AuthContext auth) async {
    if (!_exporting.add(auth.userId)) {
      throw const DomainError(DomainErrorCode.loginBusy);
    }

    final List<int> json;
    try {
      json = await _slots.run(() async {
        final file = await _store.snapshot(auth.userId, (db) async {
          // It may have ended while the request waited.
          if (!await db.isSessionOpen(auth.sessionId)) {
            throw const SessionTerminated();
          }

          return _exporter.export(db);
        });

        return _encode(file);
      });
    } on Object {
      _exporting.remove(auth.userId);
      rethrow;
    }

    // A client can stay connected without reading.
    final limit = Timer(exportSendLimit, () => _exporting.remove(auth.userId));
    void handleEnd() {
      if (!limit.isActive) return;

      limit.cancel();
      _exporting.remove(auth.userId);
    }

    return encodedJsonResponse(
      200,
      _send(json, handleEnd),
    ).change(headers: {'content-length': '${json.length}'});
  }

  /// Calls [onEnd] when the [json] is with the client or the client is gone.
  Stream<List<int>> _send(List<int> json, void Function() onEnd) async* {
    try {
      yield json;
    } finally {
      onEnd();
    }
  }
}

/// The other requests go on meanwhile.
Future<List<int>> _encodeInIsolate(Map<String, Object?> file) =>
    Isolate.run(() => utf8.encode(jsonEncode(file)));
