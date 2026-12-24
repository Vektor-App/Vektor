import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

Future<(QueryExecutor, Future<void> Function()? delete)> openDatabase(
  String name,
) async {
  // ios/Runner/AppDelegate.swift keeps this directory out of backups.
  final directory = await getApplicationSupportDirectory();
  final file = File(p.join(directory.path, '$name.sqlite'));

  Future<void> delete() async {
    if (file.existsSync()) await file.delete();
  }

  return (NativeDatabase.createInBackground(file), delete);
}
