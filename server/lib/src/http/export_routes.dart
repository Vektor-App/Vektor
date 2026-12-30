import 'package:shelf/shelf.dart';
import 'package:vektor_core/vektor_core.dart';

import '../auth/auth_context.dart';
import '../export/exporter.dart';
import '../limits.dart';
import '../slots.dart';
import '../store/sync_store.dart';
import 'json_response.dart';

class ExportRoutes {
  ExportRoutes(this._store, Clock clock) : _exporter = Exporter(clock);

  final SyncStore _store;
  final Exporter _exporter;
  final _slots = Slots(maxConcurrentExports, wait: exportSlotWait);

  /// All rows are from one state of the database.
  Future<Response> export(Request request, AuthContext auth) async {
    final data = await _slots.run(
      () => _store.snapshot(auth.userId, (db) async {
        // It may have ended while the request waited.
        if (!await db.isSessionOpen(auth.sessionId)) {
          throw const SessionTerminated();
        }

        return _exporter.export(db);
      }),
    );

    return jsonResponse(200, data);
  }
}
