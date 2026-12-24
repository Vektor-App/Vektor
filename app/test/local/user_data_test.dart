import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:test/test.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../support/fake_server.dart';

void main() {
  late FakeServer server;
  late LocalDb db;
  late SyncEngine engine;
  late FakeClock clock;

  setUp(() async {
    server = FakeServer()
      ..users['alex'] = (password: 'x', isTemporary: false)
      ..sessions['token'] = 'alex';
    clock = FakeClock(DateTime.utc(2026, 12, 24));
    db = LocalDb(NativeDatabase.memory(), clock);
    addTearDown(db.close);
    await db.load();
    engine = SyncEngine(
      api: ApiClient(
        Uri.parse('https://vektor.example.org'),
        server.client,
        token: 'token',
      ),
      store: db,
      clock: clock,
      onWipe: () async {},
      onError: (error, _) => fail('$error'),
    );
  });

  test(
    'a saved change that never comes back is not waited for forever',
    () async {
      final data = UserData(
        db,
        engine,
        clock,
        SeededRandomSource(1),
        syncTimeout: const Duration(milliseconds: 20),
      );

      // Nothing syncs, and nothing says that there is no connection.
      await expectLater(
        data.submit(UpdateSettings(data.newCommandId(), language: Language.ru)),
        throwsA(isA<ServerUnavailable>()),
      );
      expect(server.applied, hasLength(1));
    },
  );

  test('without a connection a saved change is not waited for', () async {
    final data = UserData(
      db,
      engine,
      clock,
      SeededRandomSource(1),
      syncTimeout: const Duration(hours: 1),
    );
    unawaited(engine.run());
    addTearDown(engine.stop);
    await data.settings.firstWhere((settings) => settings != null);
    server.losesSync = true;

    await expectLater(
      data.submit(UpdateSettings(data.newCommandId(), language: Language.ru)),
      throwsA(isA<ServerUnavailable>()),
    );
    expect(server.applied, hasLength(1));
  });

  test('the end of the session ends the wait for a saved change', () async {
    final data = UserData(
      db,
      engine,
      clock,
      SeededRandomSource(1),
      syncTimeout: const Duration(hours: 1),
    );

    final submitted = expectLater(
      data.submit(UpdateSettings(data.newCommandId(), language: Language.ru)),
      throwsA(isA<ServerUnavailable>()),
    );
    await pumpEventQueue();
    expect(server.applied, hasLength(1));
    await db.close();

    await submitted;
  }, timeout: const Timeout(Duration(seconds: 10)));

  test('a change that came before its answer needs no connection', () async {
    final data = UserData(db, engine, clock, SeededRandomSource(1));
    unawaited(engine.run());
    addTearDown(engine.stop);
    await data.settings.firstWhere((settings) => settings != null);
    server.beforeAnswer = (request) async {
      if (request != 'POST /v1/commands') return;

      await data.settings.firstWhere(
        (settings) => settings?.language == Language.ru,
      );
      server.losesSync = true;
      // The next sync request may not wait yet.
      while ((await engine.status.first).online) {
        server.wake();
        await pumpEventQueue();
      }
    };

    await data.submit(
      UpdateSettings(data.newCommandId(), language: Language.ru),
    );

    expect(server.applied, hasLength(1));
  });

  test('a feed that cannot be read is not a feed that is missing', () async {
    final data = UserData(db, engine, clock, SeededRandomSource(1));
    expect(await data.feed.first, (view: null, isUnreadable: false));

    await db
        .into(db.feedCache)
        .insert(
          FeedCacheCompanion.insert(id: const Value(1), json: '{"rev": "x"}'),
        );

    expect(await data.feed.firstWhere((feed) => feed.isUnreadable), (
      view: null,
      isUnreadable: true,
    ));
    expect(await data.balances.first, isEmpty);
  });
}
