import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' hide Session;
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/shared_database.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

/// On Android the UI and the capture have an engine each. Here they are two
/// clients in one isolate; two real engines are tested on the emulator.
void main() {
  late Directory directory;
  late File file;
  final clock = FakeClock(DateTime.utc(2026, 12, 25, 12));
  final random = SeededRandomSource(1);

  // They share the connection, not a file.
  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);
  setUp(() {
    directory = Directory.systemTemp.createTempSync('vektor_shared_test');
    file = File(p.join(directory.path, 'anna.sqlite'));
  });
  tearDown(() async {
    await stopShared(file);
    directory.deleteSync(recursive: true);
  });

  Future<LocalDb> open([File? other]) async {
    final db = LocalDb(
      await connectShared(other ?? file),
      clock,
      deleteFile: () async {
        await stopShared(other ?? file);
        final own = other ?? file;
        if (own.existsSync()) await own.delete();
      },
    );

    try {
      await db.load();
    } on Object {
      await db.close();
      rethrow;
    }

    return db;
  }

  Command record() => RecordTransaction(
    CommandId.random(random),
    accountId: '00000000-0000-4000-a000-000000000001',
    amount: Money(-3000, currencies['EUR']!),
    occurredAt: clock.now(),
    intent: EntryIntent.everyday,
  );

  test('what one engine records, the other one sees at once', () async {
    final [ui, capture] = await Future.wait([open(), open()]);
    final seen = StreamIterator(ui.watchFeed());
    await seen.moveNext();
    expect(seen.current.unsent, isEmpty);

    await capture.enqueue(record());

    await seen.moveNext();
    expect(seen.current.unsent, hasLength(1));
    await seen.cancel();
    await ui.close();
    await capture.close();
  });

  test('the database stays open for the other engine, and for later', () async {
    final ui = await open();
    final capture = await open();
    await capture.enqueue(record());
    await capture.close();

    expect(await ui.countUnsent(), 1);
    await ui.close();
    final next = await open();
    expect(await next.countUnsent(), 1);
    await next.close();
  });

  test('records of both engines at the same time are all kept', () async {
    final [ui, capture] = await Future.wait([open(), open()]);

    await Future.wait([
      for (var i = 0; i < 25; i++) ...[
        ui.enqueue(record()),
        capture.enqueue(record()),
      ],
    ]);

    expect(await ui.countUnsent(), 50);
    await ui.close();
    await capture.close();
  });

  test(
    'two engines that open an old database at once update it once',
    () async {
      await (await open()).enqueueAndClose(record());
      await stopShared(file);
      sqlite3.open(file.path)
        ..execute('DROP TABLE last_account')
        ..execute('PRAGMA user_version = 5')
        ..close();

      final [ui, capture] = await Future.wait([open(), open()]);

      expect(await ui.countUnsent(), 1);
      await capture.saveLastAccount('account');
      expect(await ui.watchLastAccount().first, 'account');
      await ui.close();
      await capture.close();
    },
  );

  test(
    'a sign-out deletes the file, and the other engine cannot write',
    () async {
      final ui = await open();
      final capture = await open();
      await capture.enqueue(record());

      await ui.wipe();

      expect(file.existsSync(), isFalse);
      await expectLater(capture.enqueue(record()), throwsA(anything));
      await expectLater(capture.countUnsent(), throwsA(anything));
      expect(directory.listSync(), isEmpty);

      // The same user signs in again.
      final next = await open();
      expect(await next.countUnsent(), 0);
      await next.enqueue(record());
      expect(file.existsSync(), isTrue);
      await next.close();
    },
  );

  test('an engine whose file the other one has deleted wipes too', () async {
    final ui = await open();
    final capture = await open();
    await ui.enqueue(record());
    await ui.wipe();

    await capture.wipe();

    expect(directory.listSync(), isEmpty);
  });

  test('engines that start at the same time share one connection', () async {
    final all = await Future.wait([for (var i = 0; i < 10; i++) open()]);
    final seen = [for (final db in all) StreamIterator(db.watchFeed())];
    for (final one in seen) {
      await one.moveNext();
    }

    await all.first.enqueue(record());

    for (final one in seen) {
      await one.moveNext();
      expect(one.current.unsent, hasLength(1));
      await one.cancel();
    }
    for (final db in all) {
      await db.close();
    }
  });

  test('another user has another database', () async {
    final bob = File(p.join(directory.path, 'bob.sqlite'));
    addTearDown(() => stopShared(bob));
    final [first, second] = [await open(), await open(bob)];

    await first.enqueue(record());

    expect(await second.countUnsent(), 0);
    await first.close();
    await second.close();
  });

  group('while another program holds the file', () {
    late Database other;

    Future<void> hold() async {
      other = sqlite3.open(file.path)..execute('BEGIN EXCLUSIVE');
    }

    test('it does not open, and does after that', () async {
      await (await open()).enqueueAndClose(record());
      await stopShared(file);
      await hold();

      final failures = await Future.wait([
        for (var i = 0; i < 2; i++)
          open().then<Object?>((_) => null, onError: (Object error) => error),
      ]);
      expect(failures, everyElement(isNotNull));
      await expectLater(open(), throwsA(anything));

      other
        ..execute('ROLLBACK')
        ..close();
      final db = await open();
      expect(await db.countUnsent(), 1);
      await db.close();
    });

    test('an engine that has it open already goes on', () async {
      final ui = await open();
      await ui.enqueue(record());
      await hold();

      await expectLater(open(), throwsA(anything));

      other
        ..execute('ROLLBACK')
        ..close();
      expect(await ui.countUnsent(), 1);
      final capture = await open();
      await capture.enqueue(record());
      expect(await ui.countUnsent(), 2);
      await ui.close();
      await capture.close();
    });
  });

  test('an isolate that is gone is replaced', () async {
    // Registered, but nobody answers.
    final dead = ReceivePort();
    IsolateNameServer.registerPortWithName(
      dead.sendPort,
      'vektor_db/anna.sqlite',
    );
    dead.close();

    final db = await open();

    expect(await db.countUnsent(), 0);
    await db.close();
  });
}

extension on LocalDb {
  Future<void> enqueueAndClose(Command command) async {
    await enqueue(command);
    await close();
  }
}
