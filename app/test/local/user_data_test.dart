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

const _otherDevice = '3f2504e0-4f89-41d3-9a0c-0305e82c3399';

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

    group('that was caught', () {
      final device = DeviceId.random(SeededRandomSource(2));
      final key = 'a' * 64;

      setUp(() async {
        for (final (package, deviceId, accountId) in [
          ('com.bank', device.value, card),
          ('com.bank', 'another', server.addAccount('Other', minor: 5000)),
          ('com.unbound', device.value, null),
        ]) {
          server.addSource(package, deviceId: deviceId, accountId: accountId);
        }
        data = UserData(
          db,
          engine,
          clock,
          SeededRandomSource(1),
          device: device,
        );
      });

      Future<void> load() async {
        server.change();
        await data.notificationSources.firstWhere(
          (sources) => sources.length == 3,
        );
        await data.feed.firstWhere(
          (feed) => feed.view!.current.balances.length == 2,
        );
        final isOffline = engine.status.firstWhere((status) => !status.online);
        server
          ..isOnline = false
          ..wake();
        await isOffline;
      }

      Future<void> record({
        String package = 'com.bank',
        int? minor = -3000,
        bool isHold = false,
        int? balance,
        String currency = 'EUR',
        String? ofKey,
        int hour = 10,
      }) => data.record(
        RecordNotification(
          data.newCommandId(),
          sourceRef: SeededRandomSource(hour).uuid(),
          notificationKey: ofKey ?? key,
          package: package,
          postedAt: DateTime.utc(2026, 12, 24, hour),
          parsed: minor == null
              ? null
              : ParsedNotification(
                  amount: Money(minor, currencies[currency]!),
                  isHold: isHold,
                  balance: balance == null
                      ? null
                      : Money(balance, currencies['EUR']!),
                ),
        ),
      );

      Future<FeedView> shown() async =>
          (await data.feed.firstWhere((feed) => feed.hasUnsent)).view!;

      test('S-1a: is off the account of its app at once', () async {
        await load();

        await record();

        final view = await shown();
        expect(view.provisional, isTrue);
        expect(view.canSpend.untilPayout.minor, 102000);
        expect(
          view.current.balances
              .singleWhere((balance) => balance.accountId == card)
              .available
              .minor,
          97000,
        );
      });

      test('changes nothing without an account or an amount', () async {
        await load();

        await record(package: 'com.unbound');
        await record(minor: null, hour: 11);

        expect((await shown()).canSpend.untilPayout.minor, 105000);
      });

      test('S-14: ends the silence of its app, unless it is old', () async {
        Future<List<String>> silent() async => [
          for (final warning in (await shown()).warnings)
            if (warning case Silence(:final package, :final deviceId))
              '$package ${deviceId == device.value}',
        ];
        server.editFeed = (feed) => FeedView(
          rev: feed.rev,
          computedFor: feed.computedFor,
          current: feed.current,
          canSpend: feed.canSpend,
          warnings: [
            for (final (package, deviceId) in [
              ('com.bank', device.value),
              ('com.unbound', device.value),
              ('com.bank', _otherDevice),
            ])
              Silence(
                deviceId: deviceId,
                package: package,
                appLabel: 'Bank',
                days: 4,
              ),
          ],
        );
        await load();
        clock.advance(const Duration(days: 3, hours: 10));

        // 3 days and an hour ago: the server would still call it silent.
        await record(hour: 9);
        expect(await silent(), hasLength(3));

        await record(minor: null);
        expect(await silent(), ['com.unbound true', 'com.bank false']);
      });

      test('has the balance of the bank', () async {
        await load();

        await record(balance: 90000);

        final view = await shown();
        expect(view.canSpend.untilPayout.minor, 95000);
        expect(
          view.current.balances
              .singleWhere((balance) => balance.accountId == card)
              .source,
          BalanceSource.notification,
        );
      });

      Future<int> canSpend() async =>
          (await data.feed.first).view!.canSpend.untilPayout.minor;

      Map<String, Object?> caught({String? ref, bool isHold = false}) => {
        'source': 'notification',
        'source_ref': ref,
        'notification_key': key,
        'device_id': device.value,
        if (isHold) 'status': 'hold',
      };

      test('S-1b: a hold that has its posting takes no other one', () async {
        final hold = server.addTransaction(
          card,
          -3000,
          columns: caught(isHold: true),
        );
        final posting = server.addTransaction(card, -3000, columns: caught());
        final item = server.addToReview(posting, kind: 'duplicate');
        server.reviewItems[item]!['other_transaction_id'] = hold;
        await load();
        final before = await canSpend();

        await record(hour: 11);

        expect(await canSpend(), before - 3000);
      });

      test('S-1b: a hold that two phones have caught takes one posting, also '
          'by the record of this phone', () async {
        final first = server.addTransaction(
          card,
          -3000,
          at: '2026-12-24T10:30:00.000Z',
          columns: {...caught(isHold: true), 'device_id': 'other'},
        );
        final second = server.addTransaction(
          card,
          -3000,
          columns: caught(isHold: true),
        );
        final item = server.addToReview(second, kind: 'duplicate');
        server.reviewItems[item]!['other_transaction_id'] = first;
        await load();
        final before = await canSpend();

        await record();
        expect(await canSpend(), before);

        await record(hour: 11);
        expect(await canSpend(), before - 3000);
      });

      test('S-1b: a hold takes a posting again when the user has said that the '
          'first one is another purchase', () async {
        final hold = server.addTransaction(
          card,
          -3000,
          columns: caught(isHold: true),
        );
        final posting = server.addTransaction(card, -3000, columns: caught());
        final item = server.addToReview(posting, kind: 'duplicate');
        server.reviewItems[item]!['other_transaction_id'] = hold;
        server.resolveDuplicate(item, isOne: false);
        await load();
        final before = await canSpend();

        await record(hour: 11);

        expect(await canSpend(), before);
      });

      test('S-1b: a posting takes no hold that comes after it', () async {
        server.addTransaction(
          card,
          -3000,
          at: '2026-12-24T10:30:00.000Z',
          columns: caught(isHold: true),
        );
        await load();
        final before = await canSpend();

        await record();
        expect(await canSpend(), before - 3000);

        await record(hour: 11);
        expect(await canSpend(), before - 3000);
      });

      test('S-1b: a posting takes no hold of another notification', () async {
        server.addTransaction(
          card,
          -3000,
          at: '2026-12-24T09:30:00.000Z',
          columns: caught(isHold: true),
        );
        await load();
        final before = await canSpend();

        await record(minor: -1000);
        await record(ofKey: 'b' * 64);

        expect(await canSpend(), before - 4000);
      });

      test('that is on the server already is not counted again', () async {
        // Its answer was lost.
        server.addTransaction(
          card,
          -3000,
          columns: caught(ref: SeededRandomSource(10).uuid()),
        );
        await load();
        final before = await canSpend();

        await record();

        expect((await shown()).canSpend.untilPayout.minor, before);
      });

      test('in another currency or of nothing changes nothing, as on the '
          'server', () async {
        await load();

        await record(currency: 'PLN');
        await record(balance: 90000, currency: 'PLN', hour: 11);
        await record(minor: 0, balance: 90000, hour: 12);
        await data.record(
          RecordTransaction(
            data.newCommandId(),
            accountId: card,
            amount: Money(-3000, currencies['PLN']!),
            occurredAt: DateTime.utc(2026, 12, 24, 10),
            intent: EntryIntent.everyday,
          ),
        );

        expect((await shown()).canSpend.untilPayout.minor, 105000);
        await record(hour: 13);
        expect(await canSpend(), 102000);
      });

      test('is counted next to rows that cannot be read', () async {
        await load();
        for (final table in [
          'transactions',
          'review_items',
          'notification_sources',
        ]) {
          await db.customStatement(
            "INSERT INTO $table (id, json) VALUES ('x', '{')",
          );
        }

        await record();

        expect((await shown()).canSpend.untilPayout.minor, 102000);
      });

      test('S-1b: a posting takes the place of its hold, once', () async {
        server
          ..addTransaction(
            card,
            -4500,
            columns: {'status': 'hold', 'notification_key': key},
          )
          ..addTransaction(card, -7000, columns: {'notification_key': key})
          ..addTransaction(
            card,
            -8000,
            columns: {
              'status': 'hold',
              'notification_key': key,
              'deleted_at': '2026-12-24T10:05:00.000Z',
            },
          );
        await load();
        final before = (await data.feed.first).view!.canSpend.untilPayout.minor;

        // Only the third one has a hold.
        for (final (hour, (minor, change)) in [
          (-7000, -7000),
          (-8000, -15000),
          (-4500, -15000),
          (-4500, -19500),
        ].indexed) {
          await record(minor: minor, hour: 10 + hour);
          expect(
            (await data.feed.first).view!.canSpend.untilPayout.minor,
            before + change,
          );
        }
      });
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
