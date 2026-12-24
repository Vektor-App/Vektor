import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';

import 'no_storage.dart';

// Both files are in `web/`, from the releases of drift and sqlite3.
final _sqlite3 = Uri.parse('/sqlite3.wasm');
final _worker = Uri.parse('/drift_worker.js');

Future<(QueryExecutor, Future<void> Function()? delete)> openDatabase(
  String name,
) async {
  final result = await WasmDatabase.open(
    databaseName: name,
    sqlite3Uri: _sqlite3,
    driftWorkerUri: _worker,
  );

  if (result.chosenImplementation == WasmStorageImplementation.inMemory) {
    await result.resolvedExecutor.close();
    throw const NoStorage();
  }

  // The empty database stays: while another tab has it open, the browser would
  // not finish the deletion.
  return (result.resolvedExecutor, null);
}

/// Throws [NoStorage] when a database would be only in memory.
Future<void> checkStorage() async {
  final storages = (await _probe('storage')).availableStorages;

  if (storages.every((s) => s == WasmStorageImplementation.inMemory)) {
    throw const NoStorage();
  }
}

/// For a database that is not open.
Future<void> deleteDatabase(String name) async {
  final found = await _probe(name);

  for (final database in found.existingDatabases) {
    if (database.$2 == name) await found.deleteDatabase(database);
  }
}

Future<WasmProbeResult> _probe(String name) => WasmDatabase.probe(
  sqlite3Uri: _sqlite3,
  driftWorkerUri: _worker,
  databaseName: name,
);
