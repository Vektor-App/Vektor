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

  group('a record', () {
    late UserData data;
    late String card;

    setUp(() async {
      card = server.addAccount('Card', minor: 100000);
      data = UserData(db, engine, clock, SeededRandomSource(1));
      unawaited(engine.run());
      addTearDown(engine.stop);
      await data.feed.firstWhere((feed) => feed.view != null);
    });

    RecordTransaction spend(int minor) => RecordTransaction(
      data.newCommandId(),
      accountId: card,
      amount: Money(0 - minor, currencies['EUR']!),
      occurredAt: DateTime.utc(2026, 12, 24, 10),
      intent: EntryIntent.everyday,
    );

    test('S-1a: is in the feed at once and never twice', () async {
      final seen = <(int, bool)>[];
      final subscription = data.feed.listen(
        (feed) => seen.add((
          feed.view!.canSpend.untilPayout.minor,
          feed.view!.provisional,
        )),
      );
      final isOffline = engine.status.firstWhere((status) => !status.online);
      server
        ..isOnline = false
        ..wake();
      await isOffline;

      await data.record(spend(3000));
      final offline = await data.feed.firstWhere(
        (feed) => feed.view!.provisional,
      );
      expect(offline.view!.canSpend.untilPayout.minor, 97000);
      expect(server.applied, isEmpty);

      server.isOnline = true;
      await data.feed.firstWhere((feed) => !feed.view!.provisional);
      await subscription.cancel();
      expect(server.applied, hasLength(1));
      expect(seen.toSet(), {(100000, false), (97000, true), (97000, false)});
    });

    test('of a balance takes the place of the old one', () async {
      server.syncHeld = Completer<void>().future;

      await data.record(
        RecordBalance(
          data.newCommandId(),
          accountId: card,
          amount: Money(80000, currencies['EUR']!),
          kind: BalanceKind.available,
          at: DateTime.utc(2026, 12, 24, 10),
        ),
      );

      final feed = await data.feed.firstWhere((feed) => feed.view!.provisional);
      expect(feed.view!.canSpend.untilPayout.minor, 80000);
      expect(feed.view!.current.balances.single.source, BalanceSource.manual);
      expect(await data.lastAccount.first, isNull);
    });

    test('that makes the numbers too large leaves no feed', () async {
      const most = 9007199254740991;
      server
        ..balances[card] = most
        ..change();
      await data.feed.firstWhere(
        (feed) => feed.view!.canSpend.untilPayout.minor == most,
      );
      server.syncHeld = Completer<void>().future;

      await data.record(spend(-1));

      expect(await data.feed.firstWhere((feed) => feed.view == null), (
        view: null,
        isUnreadable: false,
        hasUnsent: true,
      ));
    });

    test('of a transaction is remembered as the last account', () async {
      await data.record(spend(3000));

      expect(await data.lastAccount.first, card);
    });

    test('is kept and sent also when the feed cannot be read', () async {
      final isOffline = engine.status.firstWhere((status) => !status.online);
      server
        ..isOnline = false
        ..wake();
      await isOffline;
      await db
          .into(db.feedCache)
          .insertOnConflictUpdate(
            FeedCacheCompanion.insert(id: const Value(1), json: '{"rev": "x"}'),
          );

      await data.record(spend(3000));
      expect(await data.feed.first, (
        view: null,
        isUnreadable: true,
        hasUnsent: true,
      ));
      expect(await db.countUnsent(), 1);

      server.isOnline = true;
      final feed = await data.feed.firstWhere(
        (feed) => feed.view?.provisional == false,
      );
      expect(feed.view!.canSpend.untilPayout.minor, 97000);
      expect(server.applied, hasLength(1));
    });
  });

  test('a feed of a newer server stops neither the changes nor the outbox, and '
      'is saved as it is', () async {
    final card = server.addAccount('Card', minor: 100000);
    final data = UserData(db, engine, clock, SeededRandomSource(1));
    unawaited(engine.run());
    addTearDown(engine.stop);
    await data.feed.firstWhere((feed) => feed.view != null);

    // Readable, but a newer app reads more.
    server
      ..newerFeed = {'news': 1}
      ..change();
    await db.watchFeed().firstWhere((saved) => saved.feed?['news'] == 1);
    expect((await data.feed.first).view, isNotNull);

    server.newerFeed = {'canSpend': 5};
    await data.submit(
      UpdateSettings(data.newCommandId(), language: Language.ru),
    );
    await data.record(
      RecordTransaction(
        data.newCommandId(),
        accountId: card,
        amount: Money(-3000, currencies['EUR']!),
        occurredAt: clock.now(),
        intent: EntryIntent.everyday,
      ),
    );

    expect(await data.feed.firstWhere((feed) => !feed.hasUnsent), (
      view: null,
      isUnreadable: true,
      hasUnsent: false,
    ));
    expect((await data.settings.first)!.language, Language.ru);
    expect(server.applied, hasLength(2));
    expect((await engine.status.first).online, isTrue);
    expect((await db.watchFeed().first).feed?['canSpend'], 5);
  });

  test('a feed that cannot be read is not a feed that is missing', () async {
    final data = UserData(db, engine, clock, SeededRandomSource(1));
    expect(await data.feed.first, (
      view: null,
      isUnreadable: false,
      hasUnsent: false,
    ));

    await db
        .into(db.feedCache)
        .insert(
          FeedCacheCompanion.insert(id: const Value(1), json: '{"rev": "x"}'),
        );

    expect(await data.feed.firstWhere((feed) => feed.isUnreadable), (
      view: null,
      isUnreadable: true,
      hasUnsent: false,
    ));
    expect(await data.balances.first, isEmpty);
  });

  group('a template', () {
    const template = NotificationTemplate(
      package: 'com.bank',
      amount: r'(?<amount>\d+)',
    );
    late UserData data;
    late String card;

    setUp(() async {
      server.deviceId = annaDevice;
      card = server.addAccount('Card');
      data = UserData(db, engine, clock, SeededRandomSource(1));
      unawaited(engine.run());
      addTearDown(engine.stop);
      await data.settings.firstWhere((settings) => settings != null);
    });

    Future<void> import(SaveTemplate command) => data.importTemplate(
      command,
      appLabel: 'Bank',
      accountId: card,
      device: DeviceId.parse(annaDevice),
    );

    test('is saved without its samples, which stay here', () async {
      await data.saveTemplate(
        SaveTemplate(data.newCommandId(), template: template),
        ['Purchase 5.00 at Anna'],
      );

      final saved = (await data.templates.first).single;
      expect(saved.template.toJson(), template.toJson());
      expect(await data.samplesOf(saved.id), ['Purchase 5.00 at Anna']);
      expect('${server.applied}', isNot(contains('Anna')));
    });

    test('that is saved again keeps its id and gets other samples', () async {
      final id = server.addTemplate(template.toJson());
      server.change();
      await data.templates.firstWhere((templates) => templates.isNotEmpty);

      await data.saveTemplate(
        SaveTemplate(data.newCommandId(), templateId: id, template: template),
        ['5.00'],
      );

      expect((await data.templates.first).single.id, id);
      expect(await data.samplesOf(id), ['5.00']);
    });

    test('from a file is used for the app and the account', () async {
      await import(SaveTemplate(data.newCommandId(), template: template));

      final id = (await data.templates.first).single.id;
      expect((await data.notificationSources.first).single, (
        deviceId: annaDevice,
        deviceName: 'Phone',
        package: 'com.bank',
        appLabel: 'Bank',
        templateId: id,
        accountId: card,
        chosenAt: DateTime.utc(2026, 12, 24, 12),
        lastNotificationAt: null,
        silenceDays: 3,
        warningHidden: false,
      ));
    });

    test('from a file keeps when to warn of the app', () async {
      server
        ..addSource('com.bank', deviceId: annaDevice, silenceDays: 14)
        ..addSource('com.bank', deviceId: 'another', silenceDays: 30)
        ..change();
      await data.notificationSources.firstWhere((all) => all.isNotEmpty);

      await import(SaveTemplate(data.newCommandId(), template: template));

      final sources = await data.notificationSources.first;
      expect(
        {for (final source in sources) source.deviceId: source.silenceDays},
        {annaDevice: 14, 'another': 30},
      );
    });

    test('from a file takes nothing from another device', () async {
      server
        ..addSource('com.bank', deviceId: 'another', silenceDays: 30)
        ..change();
      await data.notificationSources.firstWhere((all) => all.isNotEmpty);

      await import(SaveTemplate(data.newCommandId(), template: template));

      final sources = await data.notificationSources.first;
      expect(
        {for (final source in sources) source.deviceId: source.silenceDays},
        {annaDevice: defaultSilenceDays, 'another': 30},
      );
    });

    test('from a file is added once when the first try has failed', () async {
      final command = SaveTemplate(data.newCommandId(), template: template);
      server.losesAnswerTo = 'POST /v1/commands';
      await expectLater(import(command), throwsA(isA<ServerUnavailable>()));
      await data.settings.first;

      await import(command);

      expect(await data.templates.first, hasLength(1));
      expect(await data.notificationSources.first, hasLength(1));
    });

    test('that another device has deleted is deleted', () async {
      server.commandRefusal = ('notFound', const {});

      await data.submit(
        DeleteTemplate(data.newCommandId(), templateId: annaDevice),
      );
    });

    test('of a newer version or of statements is left out', () async {
      server
        ..addTemplate(const {'kind': 'another'})
        ..addTemplate(const {
          'kind': 'statement',
          'fileType': 'csv',
          'header': 'Date;Text;Amount',
          'encoding': 'utf8',
          'separator': 'semicolon',
          'decimal': 'point',
          'dateFormat': 'dd.MM.yyyy',
          'date': 1,
          'description': [2],
          'amount': 3,
          'sign': 'minusIsExpense',
        })
        ..addTemplate(template.toJson())
        ..change();

      final templates = await data.templates.firstWhere(
        (all) => all.isNotEmpty,
      );
      expect(templates, hasLength(1));
    });
  });
}
