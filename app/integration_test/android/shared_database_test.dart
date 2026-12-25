import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_core/vektor_core.dart';

import 'support.dart';

const _port = 'shared_database_test';

Future<LocalDb> _open([String login = 'anna']) => LocalDb.open(
  ServerUrl.parse('https://vektor.test'),
  login,
  const SystemClock(),
);

Command _record() => RecordTransaction(
  CommandId.random(SecureRandomSource()),
  accountId: '00000000-0000-4000-a000-000000000001',
  amount: Money(-3000, currencies['EUR']!),
  occurredAt: DateTime.now().toUtc(),
  intent: EntryIntent.everyday,
);

/// In an engine of its own: records once at the start and at every message.
@pragma('vm:entry-point')
Future<void> secondEngine() async {
  WidgetsFlutterBinding.ensureInitialized();
  final test = IsolateNameServer.lookupPortByName(_port)!;

  try {
    final db = await _open();
    final messages = ReceivePort();
    await db.enqueue(_record());
    test.send(messages.sendPort);

    await for (final _ in messages) {
      try {
        await db.enqueue(_record());
        test.send('recorded');
      } on Object {
        test.send('refused');
      }
    }
  } on Object catch (error) {
    test.send('$error');
  }
}

void main() {
  late StreamIterator<Object?> answers;

  Future<Object?> answer() async {
    await answers.moveNext().timeout(const Duration(seconds: 30));

    return answers.current;
  }

  Future<SendPort> start() async {
    final port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_port);
    IsolateNameServer.registerPortWithName(port.sendPort, _port);
    answers = StreamIterator(port);
    final handle = PluginUtilities.getCallbackHandle(secondEngine)!;
    await ask('startEngine ${handle.toRawHandle()}');

    return (await answer())! as SendPort;
  }

  patrolTest('the capture engine opens the database first and goes away', (
    $,
  ) async {
    await start();

    final db = await _open();
    expect(await db.countUnsent(), 1);

    await ask('stopEngine');
    await db.enqueue(_record()).timeout(const Duration(seconds: 5));
    expect(await db.countUnsent(), 2);
    final again = await _open().timeout(const Duration(seconds: 5));
    expect(await again.countUnsent(), 2);
    await again.close();
    await db.wipe();
  });

  patrolTest('both engines at once, until the user signs out', ($) async {
    final db = await _open();
    final seen = StreamIterator(db.watchFeed());
    await seen.moveNext();
    expect(seen.current.unsent, isEmpty);

    final second = await start();
    while (seen.current.unsent.isEmpty) {
      await seen.moveNext();
    }
    second.send(null);
    expect(await answer(), 'recorded');
    while (seen.current.unsent.length < 2) {
      await seen.moveNext();
    }
    await seen.cancel();

    await db.wipe();
    second.send(null);
    expect(await answer(), 'refused');

    final bob = await _open('bob');
    expect(await bob.countUnsent(), 0);
    await bob.wipe();
    final next = await _open();
    expect(await next.countUnsent(), 0);
    await next.wipe();
    await ask('stopEngine');
  });
}
