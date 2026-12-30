import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'shared_database.dart';

/// Android has two engines, that of the app and that of the capture.
@visibleForTesting
bool isShared = Platform.isAndroid;

Future<(QueryExecutor, Future<void> Function()? delete)> openDatabase(
  String name,
) async {
  final file = await _file(name);
  final executor = isShared
      ? await connectShared(file)
      : NativeDatabase.createInBackground(file);

  return (executor, () => deleteDatabase(name));
}

/// Only a browser can lack one.
Future<void> checkStorage() async {}

/// For a database that is not open here, or not any more. The capture engine can
/// still have it.
Future<void> deleteDatabase(String name) async {
  final file = await _file(name);
  if (isShared) await stopShared(file);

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
