import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<(QueryExecutor, Future<void> Function()? delete)> openDatabase(
  String name,
) async {
  final file = await _file(name);

  Future<void> delete() async {
    if (file.existsSync()) await file.delete();
  }

  return (NativeDatabase.createInBackground(file), delete);
}

/// Only a browser can lack one.
Future<void> checkStorage() async {}

/// For a database that is not open.
Future<void> deleteDatabase(String name) async {
  final file = await _file(name);

  // SQLite leaves the journal of a change that was cut off.
  for (final path in [file.path, '${file.path}-journal']) {
    final file = File(path);
    if (file.existsSync()) await file.delete();
  }
}

// ios/Runner/AppDelegate.swift keeps this directory out of backups.
Future<File> _file(String name) async {
  final directory = await getApplicationSupportDirectory();

  return File(p.join(directory.path, '$name.sqlite'));
}
