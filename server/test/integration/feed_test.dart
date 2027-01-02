import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/time_zone.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/ledger/ingestor.dart';
import 'package:vektor_server/src/store/command_store.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/scoped_db.dart';
import 'package:vektor_server/src/store/settings_store.dart';
import 'package:vektor_server/src/store/sync_store.dart';

// The app is a Flutter package, the server cannot depend on it.
// ignore: avoid_relative_lib_imports
import '../../../app/lib/src/local/time_zones.dart' as app;
import '../support/auth_harness.dart';
import '../support/held_timers.dart';

const _password = 'correct horse';
const _item = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
const _version = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _maxWait = Duration(seconds: 25);
const _answerTimeout = Duration(seconds: 10);

Map<String, Object?> _eur(int minor) => {'minor': minor, 'currency': 'EUR'};

void main() {
  late AuthHarness server;
  late String token;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
  });

  Future<Reply> settings(Map<String, Object?> payload, {String? of}) =>
      server.command(of ?? token, 'updateSettings', payload);

  Future<String> createAccount(int balance, {String? of}) async {
    final reply = await server.command(of ?? token, 'createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _eur(balance),
    });
    expect(reply.status, 200);

    return (reply.json!['result']! as Map<String, Object?>)['accountId']!
        as String;
  }

  /// The whole setup with one account. The clock is at 2026-12-24 00:00 UTC.
  Future<String> setUpUser({
    int balance = 100000,
    String timeZone = 'Europe/Berlin',
    String? of,
  }) async {
    await settings({'primaryCurrency': 'EUR', 'timeZone': timeZone}, of: of);
    final account = await createAccount(balance, of: of);
    expect((await settings({'setupStep': 'done'}, of: of)).status, 200);

    return account;
  }

  Future<SyncBatch> sync({
    String? of,
    int since = 0,
    String feedFor = '2026-12-24',
  }) async {
    final reply = await server.sync(
      of ?? token,
      since: since,
      feedFor: feedFor,
    );
    expect(reply.status, 200);

    return SyncBatch.fromJson(reply.json);
  }

  /// A payout schedule on [day] or a payment of 300, before any command can
  /// create them (phase 26).
  Future<void> addItem(String data) async {
    await server.rows('''
      INSERT INTO plan_items (user_id, id, kind, status)
      SELECT id, '$_item', 'incomeSchedule', 'active' FROM users
    ''');
    await server.rows('''
      INSERT INTO plan_versions
        (user_id, id, item_id, seq, kind, effective_from, data, created_at)
      SELECT id, '$_version', '$_item', 1, 'added', '2026-01-01', '$data',
        now() FROM users
    ''');
  }

  test('the last page has the feed of its rev', () async {
    final account = await setUpUser();

    final batch = await sync();

    final feed = batch.feed!;
    expect(feed.rev, batch.rev);
    expect('${feed.computedFor}', '2026-12-24');
    expect(feed.current.kind, PeriodKind.initial);
    expect('${feed.current.start}', '2026-12-24');
    expect(feed.canSpend.untilPayout.toJson(), _eur(100000));
    final balance = feed.current.balances.single;
    expect(balance.accountId, account);
    expect(balance.source, BalanceSource.manual);
    expect(balance.asOf, server.clock.now());

    // Also without changes, but not when the app does not ask for it.
    expect((await sync(since: batch.rev)).feed!.rev, batch.rev);
    expect((await server.sync(token)).json, isNot(contains('feed')));
  });

  test('#129 a replica that is up to date gets an earlier first balance when '
      'it is entered later', () async {
    final account = await setUpUser();
    final before = await sync();
    final first = before.feed!.current.balances.single;
    expect(first.firstAt, server.clock.now());

    final earlier = server.clock.now().subtract(const Duration(days: 2));
    final reply = await server.command(token, 'recordBalance', {
      'accountId': account,
      'amount': _eur(90000),
      'kind': 'available',
      'at': earlier.toIso8601String(),
    });
    expect(reply.status, 200);

    final after = await sync(since: before.rev);
    expect(
      [for (final change in after.changes) change.entity],
      ['balance_snapshots'],
    );
    final balance = after.feed!.current.balances.single;
    expect((balance.firstAt, balance.asOf), (earlier, first.asOf));
  });

  test('a page that is not the last has no feed', () async {
    await setUpUser();
    await server.rows('''
      INSERT INTO change_log (user_id, rev, entity, entity_id, op)
      SELECT u.id, u.rev + n, 'sessions', gen_random_uuid(), 'delete'
      FROM users u, generate_series(1, 1000) n
    ''');
    await server.rows('UPDATE users SET rev = rev + 1000');

    final first = await sync();
    expect(first.hasMore, isTrue);
    expect(first.feed, isNull);

    final last = await sync(since: first.rev);
    expect(last.hasMore, isFalse);
    expect(last.feed!.rev, last.rev);
  });

  test('there is no feed before the currency and the time zone', () async {
    expect((await sync()).feed, isNull);
    await settings({'primaryCurrency': 'EUR'});
    expect((await sync()).feed, isNull);
    await settings({'timeZone': 'Europe/Berlin'});

    final feed = (await sync()).feed!;
    expect(feed.canSpend.untilPayout.toJson(), _eur(0));
    expect(feed.current.kind, isNull);
  });

  test('a wrong feedFor is invalidPayload', () async {
    for (final text in ['', 'today', '2026-02-30']) {
      expect(
        await server.sync(token, feedFor: text),
        isError(422, 'invalidPayload', {'field': 'feedFor'}),
        reason: text,
      );
    }
  });

  test('a new day of the device ends the wait, but only once', () async {
    await setUpUser();
    final since = (await sync()).rev;
    final timers = HeldTimers(_maxWait);
    Future<Reply> poll(String feedFor) => timers.run(
      () => server.sync(token, since: since, wait: 25, feedFor: feedFor),
    );

    // The device is in another time zone: its day is not that of the user.
    final reply = await poll('2026-12-25').timeout(_answerTimeout);
    final feed = SyncBatch.fromJson(reply.json).feed!;
    expect('${feed.computedFor}', '2026-12-24');
    expect(timers.active, 0);

    final next = poll('2026-12-25');
    await timers.waitFor(1);
    await createAccount(5000);
    // It waited for the change.
    final batch = SyncBatch.fromJson((await next.timeout(_answerTimeout)).json);
    expect(batch.changes, isNotEmpty);
  });

  test('the feed after the wait is that of the change', () async {
    await setUpUser();
    final since = (await sync()).rev;
    final timers = HeldTimers(_maxWait);
    final reply = timers.run(
      () => server.sync(token, since: since, wait: 25, feedFor: '2026-12-24'),
    );
    await timers.waitFor(1);

    await createAccount(5000);

    final batch = SyncBatch.fromJson(
      (await reply.timeout(_answerTimeout)).json,
    );
    expect(batch.feed!.rev, batch.rev);
    expect(batch.feed!.canSpend.untilPayout.toJson(), _eur(105000));
  });

  group('the end of the setup', () {
    Future<List<List<Object?>>> periods() => server.rows(
      'SELECT kind, status, start_date::text, next_expected_date::text '
      'FROM periods',
    );

    test('opens the initial period on the day of the user, once', () async {
      // Already the 24th in UTC, still the 23rd in New York.
      await setUpUser(timeZone: 'America/New_York');
      expect(await periods(), [
        ['initial', 'open', '2026-12-23', null],
      ]);

      server.clock.advance(const Duration(days: 2));
      expect((await settings({'setupStep': 'done'})).status, 200);
      expect(await periods(), hasLength(1));

      final row = (await sync()).changes
          .singleWhere((change) => change.entity == 'periods')
          .row!;
      expect(row, containsPair('start_date', '2026-12-23'));
    });

    test('takes the first payout from the schedule', () async {
      await addItem(
        '{"type": "incomeSchedule", "day": 31, "accountId": "$_item"}',
      );
      await setUpUser();

      expect((await periods()).single.last, '2026-12-31');
      final view = (await sync()).feed!.canSpend;
      expect('${view.nextExpectedPayout}', '2026-12-31');
      // 1000.00 for 7 days.
      expect(view.perDay(LocalDate(2026, 12, 24))!.toJson(), _eur(14285));
    });

    test('is refused without the currency or the time zone', () async {
      for (final payload in [
        {'timeZone': 'Europe/Berlin'},
        {'primaryCurrency': 'EUR'},
      ]) {
        await server.createUser(payload.keys.single, _password);
        token = await server.token(payload.keys.single, _password);
        await settings(payload);

        expect(
          await settings({'setupStep': 'done'}),
          isError(422, 'invalidPayload', {'field': 'payload.setupStep'}),
        );
      }
      expect(await periods(), isEmpty);
    });
  });

  test('all tables reach the feed', () async {
    final account = await setUpUser();
    await addItem(
      '{"type": "mandatoryPayment", "name": "Rent", "amount": '
      '{"minor": 30000, "currency": "EUR"}, "frequency": '
      '{"type": "everyPeriod", "day": 28}, "accountId": "$account"}',
    );
    await server.rows('''
      INSERT INTO transactions (user_id, id, account_id, amount, occurred_at,
        occurred_on, source, status, kind, assignment)
      SELECT id, '$_item', '$account', -4500, '2026-12-24 12:00Z',
        '2026-12-24', 'notification', 'hold', 'large', '{"type": "largeOther"}'
      FROM users
    ''');
    await server.rows('''
      INSERT INTO transactions (user_id, id, account_id, amount, occurred_on,
        source, status, kind)
      SELECT id, '$_version', '$account', -4500, '2026-12-25', 'statement',
        'posted', 'everyday' FROM users
    ''');
    await server.rows('''
      INSERT INTO review_items (user_id, id, kind, status, transaction_id,
        other_transaction_id)
      SELECT id, '$_item', 'duplicate', 'waiting', '$_version', '$_item'
      FROM users
    ''');

    final feed = (await sync()).feed!;
    final balance = feed.current.balances.single;
    expect(balance.available.toJson(), _eur(95500));
    // The line is its posting, also while the user has not said so.
    expect(balance.holds.toJson(), _eur(0));
    expect(feed.current.reviewCount, 1);
    expect(feed.canSpend.untilPayout.toJson(), _eur(65500));

    await server.rows('''
      INSERT INTO item_marks (user_id, id, item_id, occurrence, mark)
      SELECT id, '$_item', '$_item', '2026-12-28', 'paid' FROM users
    ''');
    await server.rows('UPDATE users SET rev = rev + 1');
    expect((await sync()).feed!.canSpend.untilPayout.toJson(), _eur(95500));

    await server.rows('''
      INSERT INTO deviations (user_id, id, period_id, item_id, occurrence,
        change)
      SELECT user_id, '$_item', id, '$_item', '2026-12-28',
        '{"type": "skip"}' FROM periods
    ''');
    await server.rows('DELETE FROM item_marks');
    await server.rows('UPDATE users SET rev = rev + 1');
    expect((await sync()).feed!.canSpend.untilPayout.toJson(), _eur(95500));
  });

  test('a payment is suggested without a threshold and below it', () async {
    final account = await setUpUser();
    await addItem(
      '{"type": "mandatoryPayment", "name": "Rent", "amount": '
      '{"minor": 30000, "currency": "EUR"}, "frequency": '
      '{"type": "everyPeriod", "day": 26}, "accountId": "$account"}',
    );
    final user = await server.rows('SELECT id::text FROM users');
    // Not entered by hand: the threshold decides.
    final transaction = await CommandStore(server.db, RevNotifier())
        .transaction(
          UserId(user.single.single! as String),
          (db) => Ingestor(server.clock, server.random).recordTransaction(
            db,
            Incoming(
              accountId: account,
              currencyRole: CurrencyRole.primary,
              amount: Money(-30000, currencies['EUR']!),
              occurredAt: server.clock.now(),
              source: BalanceSource.notification,
            ),
          ),
          ip: null,
        );

    Future<void> expectSuggested() async {
      final suggestion = (await sync()).feed!.suggestions.single;
      expect(suggestion.toJson(), {
        'type': 'paymentMatch',
        'itemId': _item,
        'occurrence': '2026-12-26',
        'transactionId': transaction,
      });
    }

    expect(await server.rows('SELECT kind FROM transactions'), [
      ['everyday'],
    ]);
    await expectSuggested();

    await settings({'thresholdPrimary': _eur(30001)});
    await expectSuggested();

    // Marked by the user.
    await server.rows('''
      UPDATE transactions SET assignment = '{"type": "everyday"}'
    ''');
    await server.rows('UPDATE users SET rev = rev + 1');
    await expectSuggested();
  });

  test('the second currency is only among the balances', () async {
    await settings({
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
    });
    await setUpUser();
    await server.command(token, 'createAccount', {
      'name': 'Dollars',
      'type': 'everyday',
      'currencyRole': 'second',
      'balance': {'minor': 700, 'currency': 'USD'},
    });

    final feed = (await sync()).feed!;
    expect(feed.canSpend.untilPayout.toJson(), _eur(100000));
    expect([
      for (final balance in feed.current.balances)
        '${balance.available.minor} ${balance.available.currency.code}',
    ], unorderedEquals(['100000 EUR', '700 USD']));
  });

  test(
    'amounts beyond the limit leave out the feed, not the changes',
    () async {
      // The sum of ten such accounts is above 2^53.
      await setUpUser(balance: maxAmountMinor);
      for (var i = 2; i <= 9; i++) {
        await createAccount(maxAmountMinor);
      }
      final before = await sync();
      expect(before.feed!.canSpend.untilPayout.minor, 9 * maxAmountMinor);

      await createAccount(maxAmountMinor);

      final batch = await sync(since: before.rev);
      expect(batch.changes, isNotEmpty);
      expect(batch.hasMore, isFalse);
      expect(batch.feed, isNull);
      expect('${server.log}', contains('error feed: MoneyOutOfRange'));
      expect('${server.log}', isNot(contains('$maxAmountMinor')));
    },
  );

  test('another range error of the engine is still an error', () async {
    await setUpUser();
    // Three days later is after the last moment that a DateTime can have.
    await server.rows(
      "UPDATE balance_snapshots SET moment = '275760-09-12 00:00Z'",
    );

    expect((await server.sync(token, feedFor: '2026-12-24')).status, 500);
    expect((await server.sync(token)).status, 200);
  });

  group('the cache', () {
    /// Changes the balance without a new rev, which no command does: only a
    /// feed computed again shows it.
    Future<void> changeBalance(int amount) =>
        server.rows('UPDATE balance_snapshots SET amount = $amount');

    Future<Object?> untilPayout({String? of}) async =>
        (await sync(of: of)).feed!.canSpend.untilPayout.minor;

    test('keeps a feed until the rev or the day changes', () async {
      await setUpUser();
      expect(await untilPayout(), 100000);

      await changeBalance(1);
      expect(await untilPayout(), 100000);
      await settings({'language': 'ru'});
      expect(await untilPayout(), 1);

      // Midnight in Berlin is 23:00 in UTC.
      await changeBalance(2);
      server.clock.advance(const Duration(hours: 22, minutes: 59));
      expect(await untilPayout(), 1);
      server.clock.advance(const Duration(minutes: 1));
      expect(await untilPayout(), 2);
      expect('${(await sync()).feed!.computedFor}', '2026-12-25');
    });

    test('follows a change of the time zone', () async {
      await setUpUser();
      expect('${(await sync()).feed!.computedFor}', '2026-12-24');

      await settings({'timeZone': 'America/New_York'});

      expect('${(await sync()).feed!.computedFor}', '2026-12-23');
    });

    test('is not shared between users', () async {
      await setUpUser();
      await server.createUser('boris', _password);
      final boris = await server.token('boris', _password);
      await setUpUser(balance: 700, of: boris);
      await server.rows('''
        UPDATE users SET rev = (SELECT max(rev) FROM users)
      ''');

      for (var i = 0; i < 2; i++) {
        final (a, b) = (await sync(), await sync(of: boris));
        expect(a.feed!.rev, b.feed!.rev);
        expect(a.feed!.canSpend.untilPayout.minor, 100000);
        expect(b.feed!.canSpend.untilPayout.minor, 700);
      }
    });

    test('does not hide that a balance becomes too old', () async {
      await setUpUser();
      server.clock.advance(const Duration(days: 3));
      expect((await sync()).feed!.canSpend.balanceAsOf, isNull);

      // The same day and rev.
      server.clock.advance(const Duration(minutes: 1));
      expect(
        (await sync()).feed!.canSpend.balanceAsOf,
        DateTime.utc(2026, 12, 24),
      );
    });

    test('does not keep what was rolled back', () async {
      await setUpUser();
      final user = UserId(
        (await server.rows('SELECT id::text FROM users')).single.single!
            as String,
      );
      final feeds = FeedBuilder();
      Future<FeedView?> feedIn(ScopedDb db) =>
          feeds.feedFor(db, server.clock.now());
      late FeedView rolledBack;

      await expectLater(
        CommandStore(server.db, RevNotifier()).transaction(user, (db) async {
          await updateSettings(db, primaryCurrency: 'JPY');
          rolledBack = (await feedIn(db))!;

          throw const FormatException();
        }, ip: null),
        throwsFormatException,
      );
      expect(rolledBack.canSpend.untilPayout.currency.code, 'JPY');

      await settings({'language': 'ru'});
      final feed = (await SyncStore(server.db).snapshot(user, feedIn))!;
      expect(feed.rev, rolledBack.rev);
      expect(feed.canSpend.untilPayout.toJson(), _eur(100000));
    });

    test('holds 64 feeds, the last used ones', () async {
      await setUpUser();
      final user = UserId(
        (await server.rows('SELECT id::text FROM users')).single.single!
            as String,
      );
      final feeds = FeedBuilder();
      Future<int> on(int day) => SyncStore(server.db).snapshot(
        user,
        (db) async => (await feeds.feedFor(
          db,
          server.clock.now().add(Duration(days: day)),
        ))!.canSpend.untilPayout.minor,
      );

      for (var day = 0; day < 64; day++) {
        await on(day);
      }
      await changeBalance(1);
      expect(await on(0), 100000);
      // The oldest is now day 1.
      expect(await on(64), 1);
      expect(await on(0), 100000);
      expect(await on(2), 100000);
      expect(await on(1), 1);
    });
  });

  test('the engine knows every time zone that can be set', () async {
    final names = [
      for (final [name] in await server.rows(
        'SELECT name FROM pg_timezone_names ORDER BY name',
      ))
        name! as String,
    ];
    final user = UserId(
      (await server.rows('SELECT id::text FROM users')).single.single!
          as String,
    );
    final allowed = await SyncStore(server.db).snapshot(
      user,
      (db) async => [
        for (final name in names)
          if (await isTimeZone(db, name)) name,
      ],
    );

    expect(allowed, hasLength(greaterThan(300)));
    expect(allowed.where((name) => !TimeZone.isKnown(name)), isEmpty);

    // The lists of the app: what it offers can be set, an old name becomes one
    // of these.
    expect(app.timeZones.toSet().difference(allowed.toSet()), isEmpty);
    expect(app.timeZones, containsAll(app.renamedTimeZones.values.toSet()));
  });
}
