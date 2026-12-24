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

  setUp(() async {
    server = FakeServer()
      ..users['alex'] = (password: 'x', isTemporary: false)
      ..sessions['token'] = 'alex';
    final clock = FakeClock(DateTime.utc(2026, 12, 24));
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

  test('a feed that cannot be read gives no balances', () async {
    final data = UserData(db, engine, SeededRandomSource(1));

    await db
        .into(db.feedCache)
        .insert(
          FeedCacheCompanion.insert(id: const Value(1), json: '{"rev": "x"}'),
        );

    expect(await data.balances.first, isEmpty);
  });
}
