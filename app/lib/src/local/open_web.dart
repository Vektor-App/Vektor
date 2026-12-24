import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

/// Both files are in `web/`, from the releases of drift and sqlite3.
Future<(QueryExecutor, Future<void> Function() delete)> openDatabase(
  String name,
) async {
  final result = await WasmDatabase.open(
    databaseName: name,
    sqlite3Uri: Uri.parse('/sqlite3.wasm'),
    driftWorkerUri: Uri.parse('/drift_worker.js'),
  );

  // The empty database stays: while another tab has it open, the browser would
  // not finish the deletion.
  return (result.resolvedExecutor, () async {});
}
