import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

/// An isolate that lives answers sooner.
const _timeout = Duration(seconds: 10);

/// The database of the [file] in one isolate for all Flutter engines of the
/// process, so a change of one is seen by the streams of the others. The isolate
/// stays until [stopShared] or the end of the process.
Future<DatabaseConnection> connectShared(File file) async {
  final name = _nameOf(file);

  while (true) {
    final port = IsolateNameServer.lookupPortByName(name);
    if (port == null) {
      await _start(name, file);
      continue;
    }

    try {
      return await DriftIsolate.fromConnectPort(port)
          .connect(connectTimeout: _timeout);
    } on TimeoutException {
      _forget(name, port);
    }
  }
}

/// Closes the [file] for every engine: what they still ask for fails.
Future<void> stopShared(File file) async {
  final name = _nameOf(file);
  final port = IsolateNameServer.lookupPortByName(name);
  if (port == null) return;

  try {
    await DriftIsolate.fromConnectPort(port).shutdownAll().timeout(_timeout);
  } on TimeoutException {
    // The isolate is gone, and so is its hold on the file.
  }
  _forget(name, port);
}

/// Each user has a file, so the next one does not get the data of the last one.
String _nameOf(File file) => 'vektor_db/${p.basename(file.path)}';

void _forget(String name, SendPort port) {
  if (IsolateNameServer.lookupPortByName(name) == port) {
    IsolateNameServer.removePortNameMapping(name);
  }
}

Future<void> _start(String name, File file) async {
  final started = ReceivePort();
  await Isolate.spawn(_serve, (name, file.path, started.sendPort));
  await started.first;
}

void _serve((String name, String path, SendPort started) message) {
  final (name, path, started) = message;
  final port = ReceivePort();

  if (IsolateNameServer.registerPortWithName(port.sendPort, name)) {
    DriftIsolate.inCurrent(
      () => NativeDatabase(File(path)),
      port: port,
      killIsolateWhenDone: true,
    );
  } else {
    // Another engine was faster.
    port.close();
  }

  started.send(null);
}
