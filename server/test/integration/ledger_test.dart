import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_server/src/engine/everyday_spending.dart';
import 'package:vektor_server/src/engine/state_loader.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/ledger/ingestor.dart';
import 'package:vektor_server/src/store/command_store.dart';
import 'package:vektor_server/src/store/duplicate_store.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/scoped_db.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _commandId = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _itemId = '5a4b3c2d-1e0f-4a9b-8c7d-6e5f4a3b2c1d';

/// Amounts in the tests are in cents: 20000 is 200.00.
Map<String, Object?> _money(int minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

void main() {
  late AuthHarness server;
  late String token;

  /// Has 1000.00 since 2026-12-24 00:00, the threshold is 200.00.
  late String card;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
  });

  Future<void> settings(Map<String, Object?> payload) async => expect(
    (await server.command(token, 'updateSettings', payload)).status,
    200,
  );

  Future<String> createAccount(
    int balance, {
    String role = 'primary',
    String currency = 'EUR',
  }) async {
    final reply = await server.command(token, 'createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': role,
      'balance': _money(balance, currency),
    });

    return (reply.json!['result']! as Map<String, Object?>)['accountId']!
        as String;
  }

  Future<void> setUpUser({
    String timeZone = 'Etc/UTC',
    int? threshold = 20000,
  }) async {
    await settings({'primaryCurrency': 'EUR', 'timeZone': timeZone});

    if (threshold != null) {
      await settings({
        'thresholds': {'primary': _money(threshold)},
      });
    }

    card = await createAccount(100000);
    await settings({'setupStep': 'done'});
    server.clock.advance(const Duration(hours: 18));
    // Moves last_seen_at, so that a refused command changes no row at all.
    await server.sync(token);
  }

  Map<String, Object?> transaction(
    int amount, {
    String at = '2026-12-24T10:00:00Z',
    String intent = 'everyday',
    String? account,
    String currency = 'EUR',
    String? replaces,
  }) => {
    'accountId': account ?? card,
    'amount': _money(amount, currency),
    'occurredAt': at,
    'intent': intent,
    'replacesReviewItemId': ?replaces,
  };

  Map<String, Object?> balance(
    int amount, {
    String at = '2026-12-24T12:00:00Z',
    String kind = 'available',
    String? account,
    String currency = 'EUR',
  }) => {
    'accountId': account ?? card,
    'amount': _money(amount, currency),
    'kind': kind,
    'at': at,
  };

  Future<Reply> sendTransaction(Map<String, Object?> payload, {String? id}) =>
      server.command(token, 'recordTransaction', payload, id: id);

  Future<Reply> sendBalance(Map<String, Object?> payload, {String? id}) =>
      server.command(token, 'recordBalance', payload, id: id);

  Future<void> record(Map<String, Object?> payload) async =>
      expect((await sendTransaction(payload)).status, 200);

  Future<void> enter(Map<String, Object?> payload) async =>
      expect((await sendBalance(payload)).status, 200);

  /// The transactions without the discrepancies.
  Future<List<List<Object?>>> transactions() => server.rows('''
    SELECT amount, kind FROM transactions WHERE kind <> 'discrepancy'
    ORDER BY rev
  ''');

  /// Each with what is left of it and the status of its review item.
  Future<List<List<Object?>>> discrepancies() => server.rows('''
    SELECT t.amount, t.remaining, r.status
    FROM transactions t
    LEFT JOIN review_items r ON r.transaction_id = t.id
      AND r.kind = 'discrepancy'
    LEFT JOIN balance_snapshots s ON s.id = t.discrepancy_of_snapshot
    WHERE t.kind = 'discrepancy' ORDER BY s.moment, s.rev
  ''');

  Future<List<List<Object?>>> reviewItems() => server.rows('''
    SELECT r.kind, r.status, t.amount FROM review_items r
    LEFT JOIN transactions t ON t.id = r.transaction_id ORDER BY r.rev
  ''');

  Future<FeedView> feed() async =>
      SyncBatch.fromJson((await server.sync(token, feedFor: '2026-12-24')).json)
          .feed!;

  /// The balance, "can spend" and the number of items to review.
  Future<(int, int, int)> numbers() async {
    final view = await feed();

    return (
      view.current.balances.first.available.minor,
      view.canSpend.untilPayout.minor,
      view.current.reviewCount,
    );
  }

  Future<T> inTransaction<T>(Future<T> Function(ScopedDb db) run) async {
    final user = await server.rows('SELECT id::text FROM users');

    return CommandStore(
      server.db,
      RevNotifier(),
    ).transaction(UserId(user.single.single! as String), run, ip: null);
  }

  /// Not entered by hand.
  Future<String> ingest(String sourceRef, {int amount = -20000}) =>
      inTransaction((db) async {
        final ingestor = Ingestor(server.clock, server.random);
        final id = await ingestor.recordTransaction(
          db,
          Incoming(
            accountId: card,
            currencyRole: CurrencyRole.primary,
            amount: Money(amount, currencies['EUR']!),
            occurredAt: DateTime.utc(2026, 12, 24, 10),
            source: BalanceSource.notification,
            sourceRef: sourceRef,
          ),
        );
        // As every command does at its end.
        await ingestor.resolveUnknown(db);

        return id;
      });

  Future<int> everydaySpending() => inTransaction((db) async {
    final state = (await StateLoader.load(db))!;

    return EverydaySpending.actual(state, state.openPeriod!).minor;
  });

  Future<void> expectRefused(Reply reply, String code, [String? field]) async {
    expect(
      reply,
      isError(422, code, field == null ? isEmpty : {'field': field}),
    );
  }

  group('S-16a:', () {
    // AC-80 and AC-163: the balance, everyday spending and the queue.
    for (final (entered, spent, queued) in [
      (103000, -3000, null),
      (97000, 3000, null),
      (100000, 0, null),
      (119999, -19999, null),
      (80001, 19999, null),
      (120000, -20000, 20000),
      (80000, 20000, -20000),
      (150000, -50000, 50000),
      (50000, 50000, -50000),
    ]) {
      test('the balance $entered instead of 100000', () async {
        await setUpUser();

        await enter(balance(entered));

        expect(await numbers(), (entered, entered, queued == null ? 0 : 1));
        expect(await everydaySpending(), spent);
        expect(await discrepancies(), [
          if (queued != null) [queued, queued, 'waiting'],
        ]);
      });
    }

    test(
      'the unknown expense has the moment and source of the balance',
      () async {
        // 23:30 in UTC is already the 25th in Berlin.
        await setUpUser(timeZone: 'Europe/Berlin');
        server.clock.advance(const Duration(hours: 6));
        final since = (await feed()).rev;

        await enter(balance(50000, at: '2026-12-24T23:30:00Z'));

        final batch = SyncBatch.fromJson(
          (await server.sync(token, since: since, feedFor: '2026-12-25')).json,
        );
        final [snapshot, unknown, item] = batch.changes;
        expect(
          [snapshot.entity, unknown.entity, item.entity],
          ['balance_snapshots', 'transactions', 'review_items'],
        );
        expect(
          snapshot.row,
          allOf(
            containsPair('amount', 50000),
            containsPair('kind', 'available'),
            containsPair('source', 'manual'),
            containsPair('moment', '2026-12-24T23:30:00.000Z'),
            containsPair('moment_rank', 1),
            containsPair('recorded_at', '2026-12-25T00:00:00.000Z'),
          ),
        );
        expect(
          unknown.row,
          allOf([
            containsPair('account_id', card),
            containsPair('amount', -50000),
            containsPair('remaining', -50000),
            containsPair('occurred_at', '2026-12-24T23:30:00.000Z'),
            containsPair('occurred_on', '2026-12-25'),
            containsPair('source', 'manual'),
            containsPair('status', 'posted'),
            containsPair('kind', 'discrepancy'),
            containsPair('assignment', null),
            containsPair('discrepancy_of_snapshot', snapshot.id),
          ]),
        );
        expect(
          item.row,
          allOf(
            containsPair('kind', 'discrepancy'),
            containsPair('status', 'waiting'),
            containsPair('transaction_id', unknown.id),
          ),
        );
        expect(batch.feed!.rev, batch.rev);
        expect(batch.feed!.canSpend.untilPayout.minor, 50000);
      },
    );

    test('is compared with what was recorded before its moment', () async {
      await setUpUser();
      await record(transaction(-5000));
      await record(transaction(-7000, at: '2026-12-24T13:00:00Z'));

      // 1000 − 50 = 950 at noon, 300 less than that is unknown.
      await enter(balance(65000));

      expect(await discrepancies(), [
        [-30000, -30000, 'waiting'],
      ]);
      // 650 − 70, which came after noon.
      expect(await numbers(), (58000, 58000, 1));
    });

    test('a found difference is not found again', () async {
      await setUpUser();
      await enter(balance(70000));
      // The same balance at the same moment, then later.
      await enter(balance(70000));
      await enter(balance(70000, at: '2026-12-24T14:00:00Z'));

      expect(await discrepancies(), [
        [-30000, -30000, 'waiting'],
      ]);
      expect(await numbers(), (70000, 70000, 1));

      // Back to 1000: an inflow of 300.
      await enter(balance(100000, at: '2026-12-24T15:00:00Z'));
      expect(await discrepancies(), [
        [-30000, -30000, 'waiting'],
        [30000, 30000, 'waiting'],
      ]);
      expect(await numbers(), (100000, 100000, 2));
    });

    test('an older balance than the freshest changes nothing', () async {
      await setUpUser();
      await enter(balance(100000));

      await enter(balance(50000, at: '2026-12-24T11:00:00Z'));
      // Before the account was created.
      await enter(balance(1, at: '2026-12-20T11:00:00Z'));

      expect(await discrepancies(), isEmpty);
      expect(await numbers(), (100000, 100000, 0));
      expect(
        await server.rows('SELECT amount FROM balance_snapshots ORDER BY rev'),
        [
          [100000],
          [100000],
          [50000],
          [1],
        ],
      );
    });

    test('a posted balance is compared without the open holds', () async {
      await setUpUser();
      await server.rows('''
        INSERT INTO transactions (user_id, id, account_id, amount, occurred_at,
          occurred_on, source, status, kind)
        SELECT user_id, gen_random_uuid(), id, amount, at::timestamptz,
          '2026-12-24', 'notification', 'hold', 'everyday'
        FROM accounts, (VALUES (-30000, '2026-12-24T09:00:00Z'),
          (-1000, '2026-12-24T13:00:00Z')) AS hold (amount, at)
      ''');

      // Calculated at noon: 700 available. 1000 posted − 300 = 700.
      await enter(balance(100000, kind: 'posted'));
      expect(await discrepancies(), isEmpty);
      expect(await numbers(), (69000, 69000, 0));

      // 1300 − 300 = 1000 instead of 700.
      await enter(balance(130000, kind: 'posted', at: '2026-12-24T12:30:00Z'));
      expect(await discrepancies(), [
        [30000, 30000, 'waiting'],
      ]);
      expect(await numbers(), (99000, 99000, 1));

      // An available balance already has the hold before it: still 1000.
      await enter(balance(100000, at: '2026-12-24T12:45:00Z'));
      expect(await discrepancies(), hasLength(1));
      expect(await numbers(), (99000, 99000, 1));
    });

    test('without a threshold every difference is everyday', () async {
      await setUpUser(threshold: null);

      await enter(balance(1));

      expect(await numbers(), (1, 1, 0));
      expect(await everydaySpending(), 99999);
      expect(await discrepancies(), isEmpty);
    });

    test('with the threshold 0 no difference is still none', () async {
      await setUpUser(threshold: 0);

      await enter(balance(100000));
      expect(await discrepancies(), isEmpty);

      await enter(balance(100001, at: '2026-12-24T13:00:00Z'));
      expect(await discrepancies(), [
        [1, 1, 'waiting'],
      ]);
    });

    test(
      'a balance is taken when the calculated one is out of range',
      () async {
        await setUpUser();

        for (var i = 0; i < 10; i++) {
          await record(transaction(maxAmountMinor));
        }

        await enter(balance(100000));

        expect(await discrepancies(), isEmpty);
        expect(await numbers(), (100000, 100000, 0));
      },
    );
  });

  group('S-16c:', () {
    test('a repeated transaction is recorded once', () async {
      await setUpUser();
      final payload = transaction(-30000, intent: 'review');

      final first = await sendTransaction(payload, id: _commandId);
      expect(first.status, 200);
      expect((await sendTransaction(payload, id: _commandId)).json, first.json);

      expect(await transactions(), [
        [-30000, 'large'],
      ]);
      expect(await numbers(), (70000, 70000, 1));
    });

    test('two equal ones at once are recorded once', () async {
      await setUpUser();

      final replies = await Future.wait([
        for (var i = 0; i < 2; i++)
          sendTransaction(transaction(-3000), id: _commandId),
      ]);

      expect([for (final reply in replies) reply.status], [200, 200]);
      expect(await numbers(), (97000, 97000, 0));
    });

    test('a repeated late one reduces the unknown expense once', () async {
      await setUpUser();
      await enter(balance(50000));

      for (var i = 0; i < 2; i++) {
        final reply = await sendTransaction(
          transaction(-20000),
          id: _commandId,
        );
        expect(reply.status, 200);
      }

      expect(await discrepancies(), [
        [-50000, -30000, 'waiting'],
      ]);
    });

    test('a repeated balance is recorded once', () async {
      await setUpUser();

      final first = await sendBalance(balance(50000), id: _commandId);
      expect(first.status, 200);
      final dump = await server.dump();
      final second = await sendBalance(balance(50000), id: _commandId);
      expect(second.json, first.json);

      expect(await server.dump(), dump);
      expect(await discrepancies(), hasLength(1));
    });

    test('one source is recorded once, whatever the command', () async {
      await setUpUser();
      await enter(balance(50000));
      final first = await ingest(_commandId);
      expect(await ingest(_commandId), first);
      expect(await transactions(), [
        [-20000, 'large'],
      ]);
      expect(await discrepancies(), [
        [-50000, -30000, 'waiting'],
      ]);

      expect(await ingest(_unknownId), isNot(first));
      expect(await transactions(), hasLength(2));
    });
  });

  group('S-16d:', () {
    test('an offline expense arrives after the balance', () async {
      // AC-138.
      await setUpUser();
      final other = await server.token('anna', _password, deviceId: deviceB);
      expect(
        (await server.command(other, 'recordBalance', balance(70000))).status,
        200,
      );
      expect(await numbers(), (70000, 70000, 1));
      final since = (await feed()).rev;

      await record(transaction(-30000));

      expect(await numbers(), (70000, 70000, 0));
      expect(await everydaySpending(), 30000);
      expect(await transactions(), [
        [-30000, 'everyday'],
      ]);
      expect(await discrepancies(), [
        [-30000, 0, 'resolved'],
      ]);

      // The other device gets all of it.
      final batch = SyncBatch.fromJson(
        (await server.sync(other, since: since)).json,
      );
      expect(
        [for (final change in batch.changes) (change.entity, change.op)],
        unorderedEquals([
          ('transactions', ChangeOp.upsert),
          ('transactions', ChangeOp.upsert),
          ('review_items', ChangeOp.upsert),
        ]),
      );
    });

    test('it stays large when it was entered so', () async {
      await setUpUser();
      await enter(balance(70000));

      await record(transaction(-30000, intent: 'review'));

      expect(await reviewItems(), [
        ['large', 'waiting', -30000],
        ['discrepancy', 'resolved', -30000],
      ]);
      expect(await numbers(), (70000, 70000, 1));
    });

    // An unknown expense of 500 or an inflow of 500, and what is left of it.
    for (final (entered, late, left) in [
      (50000, -20000, -30000),
      (50000, -45000, -5000),
      (50000, -49999, -1),
      (50000, -50000, 0),
      (50000, -70000, 0),
      (50000, 20000, -50000),
      (150000, 20000, 30000),
      (150000, 50000, 0),
      (150000, 70000, 0),
      (150000, -20000, 50000),
    ]) {
      test('$late after the balance $entered leaves $left', () async {
        await setUpUser();
        await enter(balance(entered));

        await record(transaction(late));

        expect(await discrepancies(), [
          [entered - 100000, left, left == 0 ? 'resolved' : 'waiting'],
        ]);
        expect(await numbers(), (entered, entered, left == 0 ? 0 : 1));
      });
    }

    test('two late ones reduce it one after another', () async {
      await setUpUser();
      await enter(balance(70000));

      await record(transaction(-10000));
      await record(transaction(-20000, at: '2026-12-24T12:00:00Z'));
      // Nothing is left for the third one.
      await record(transaction(-1000));

      expect(await discrepancies(), [
        [-30000, 0, 'resolved'],
      ]);
      expect(await numbers(), (70000, 70000, 0));
    });

    test('one after the balance is not late', () async {
      await setUpUser();
      await enter(balance(70000));

      await record(transaction(-30000, at: '2026-12-24T12:00:01Z'));

      expect(await discrepancies(), [
        [-30000, -30000, 'waiting'],
      ]);
      expect(await numbers(), (40000, 40000, 1));
    });

    test('reduces the difference that it was a part of', () async {
      await setUpUser();
      await enter(balance(70000));
      await enter(balance(30000, at: '2026-12-24T14:00:00Z'));

      // Between the two balances: only the second one did not know of it.
      await record(transaction(-10000, at: '2026-12-24T13:00:00Z'));
      expect(await discrepancies(), [
        [-30000, -30000, 'waiting'],
        [-40000, -30000, 'waiting'],
      ]);

      // Before both. The second was compared with the first, which has it.
      await record(transaction(-40000));
      expect(await discrepancies(), [
        [-30000, 0, 'resolved'],
        [-40000, -30000, 'waiting'],
      ]);

      // Already in the first balance of the account.
      await record(transaction(-30000, at: '2026-12-20T10:00:00Z'));
      expect((await discrepancies()).last, [-40000, -30000, 'waiting']);
      expect(await numbers(), (30000, 30000, 1));
    });

    // 1000 at noon, 700 at 14:00 and an expense of 300 at 10:00: the first
    // balance already had it, so 300 between the two is unknown.
    for (final (order, unknown) in [
      ('700, 1000, expense', [-30000]),
      ('1000, 700, expense', [-30000]),
      ('1000, expense, 700', [-30000]),
      // Without the 1000 the expense explains the 700, and a balance for the
      // past compares nothing.
      ('700, expense, 1000', <int>[]),
      ('expense, 700, 1000', <int>[]),
      // 1000 is 300 more than calculated.
      ('expense, 1000, 700', [30000, -30000]),
    ]) {
      test('$order leaves $unknown unknown', () async {
        await setUpUser();

        for (final step in order.split(', ')) {
          await switch (step) {
            '700' => enter(balance(70000, at: '2026-12-24T14:00:00Z')),
            '1000' => enter(balance(100000)),
            _ => record(transaction(-30000)),
          };
        }

        expect([
          for (final [_, remaining, status] in await discrepancies())
            if (status == 'waiting') remaining,
        ], unknown);
        expect(await numbers(), (70000, 70000, unknown.length));
      });
    }

    test(
      'of two balances of one moment the first one had the difference',
      () async {
        await setUpUser();
        await enter(balance(70000));
        await enter(balance(30000));

        await record(transaction(-10000));

        expect(await discrepancies(), [
          [-30000, -20000, 'waiting'],
          [-40000, -40000, 'waiting'],
        ]);
      },
    );

    test('a reviewed difference and other accounts stay', () async {
      await setUpUser();
      // At 18:00, later than the balance of the card.
      final cash = await createAccount(100000);
      await enter(balance(70000));

      await record(
        transaction(-30000, account: cash, at: '2026-12-24T19:00:00Z'),
      );
      expect((await discrepancies()).single, [-30000, -30000, 'waiting']);

      await server.rows("UPDATE review_items SET status = 'reviewed'");
      await record(transaction(-30000));
      expect(await discrepancies(), [
        [-30000, -30000, 'reviewed'],
      ]);
    });
  });

  group('a transaction', () {
    test('changes the balance and "can spend"', () async {
      await setUpUser();
      final since = (await feed()).rev;

      await record(transaction(-3000, at: '2026-12-24T12:00:00+02:00'));

      expect(await numbers(), (97000, 97000, 0));
      expect(await everydaySpending(), 3000);
      final change = SyncBatch.fromJson(
        (await server.sync(token, since: since)).json,
      ).changes.single;
      expect(
        change.row,
        allOf([
          containsPair('account_id', card),
          containsPair('amount', -3000),
          containsPair('occurred_at', '2026-12-24T10:00:00.000Z'),
          containsPair('occurred_on', '2026-12-24'),
          containsPair('source', 'manual'),
          containsPair('source_ref', null),
          containsPair('status', 'posted'),
          containsPair('kind', 'everyday'),
          containsPair('remaining', null),
        ]),
      );

      await record(transaction(7000));
      expect(await numbers(), (104000, 104000, 0));
    });

    // The user chose "everyday" or "review later" in the entry.
    for (final (amount, intent, kind) in [
      (-1, 'review', 'large'),
      (-20000, 'review', 'large'),
      (1, 'review', 'large'),
      (20000, 'review', 'large'),
      (-20000, 'everyday', 'everyday'),
    ]) {
      test('of $amount for "$intent" is $kind', () async {
        await setUpUser();

        await record(transaction(amount, intent: intent));

        final isQueued = kind == 'large';
        expect(await transactions(), [
          [amount, kind],
        ]);
        expect(await reviewItems(), [
          if (isQueued) ['large', 'waiting', amount],
        ]);
        expect(await numbers(), (
          100000 + amount,
          100000 + amount,
          isQueued ? 1 : 0,
        ));
      });
    }

    test('goes to the queue without a threshold too', () async {
      await setUpUser(threshold: null);

      await record(transaction(-100, intent: 'review'));

      expect(await reviewItems(), [
        ['large', 'waiting', -100],
      ]);
    });

    test('that was not entered by hand is large from the threshold', () async {
      await setUpUser();
      await ingest(_commandId, amount: -19999);
      await ingest(_unknownId);

      expect(await reviewItems(), [
        ['large', 'waiting', -20000],
      ]);
    });

    test('that was not entered by hand is everyday without it', () async {
      await setUpUser(threshold: null);
      await ingest(_commandId);

      expect(await reviewItems(), isEmpty);
    });

    test('cannot be of tomorrow', () async {
      // 18:00 in UTC is 19:00 in Berlin, tomorrow starts at 23:00 in UTC.
      await setUpUser(timeZone: 'Europe/Berlin');
      final before = await server.dump();

      for (final at in ['2026-12-24T23:00:00Z', '9998-12-31T23:59:59Z']) {
        await expectRefused(
          await sendTransaction(transaction(-100, at: at)),
          'futureDate',
        );
        await expectRefused(
          await sendBalance(balance(100, at: at)),
          'futureDate',
        );
      }

      expect(await server.dump(), before);

      await record(transaction(-100, at: '2026-12-24T22:59:59Z'));
      await enter(balance(100, at: '2026-12-24T22:59:59Z'));
    });

    test('can be 5 min ahead, also over midnight', () async {
      await setUpUser(threshold: 1);
      server.clock.advance(const Duration(hours: 5, minutes: 58));
      await server.sync(token);
      final before = await server.dump();

      // The server has 23:58.
      const late = '2026-12-25T00:03:00.001Z';
      await expectRefused(
        await sendTransaction(transaction(-5000, at: late)),
        'futureDate',
      );
      await expectRefused(
        await sendBalance(balance(100000, at: late)),
        'futureDate',
      );
      expect(await server.dump(), before);

      await enter(balance(100000, at: '2026-12-25T00:02:00Z'));
      await record(transaction(-5000, at: '2026-12-25T00:03:00Z'));

      expect(await numbers(), (95000, 95000, 0));
      expect(await server.rows('SELECT occurred_on::text FROM transactions'), [
        ['2026-12-24'],
      ]);
    });

    test('has the date of the time zone of the user', () async {
      // 04:59 in UTC is 23:59 of the day before in New York.
      await setUpUser(timeZone: 'America/New_York');

      await record(transaction(-100, at: '2026-12-24T04:59:00Z'));

      expect(await server.rows('SELECT occurred_on::text FROM transactions'), [
        ['2026-12-23'],
      ]);
    });
  });

  // The server has 18:00. The commands of one batch can get the same moment.
  group('when the clock of the phone is ahead,', () {
    for (final pause in [Duration.zero, const Duration(seconds: 1)]) {
      test('an expense after the balance is not in it, $pause', () async {
        await setUpUser(threshold: 1);

        await enter(balance(100000, at: '2026-12-24T18:05:00Z'));
        server.clock.advance(pause);
        await record(transaction(-5000, at: '2026-12-24T18:06:00Z'));

        expect(await numbers(), (95000, 95000, 0));
      });

      test('an expense before the balance is in it, $pause', () async {
        await setUpUser(threshold: 1);

        await record(transaction(-5000, at: '2026-12-24T18:05:00Z'));
        server.clock.advance(pause);
        await enter(balance(95000, at: '2026-12-24T18:06:00Z'));

        expect(await numbers(), (95000, 95000, 0));
      });
    }

    test('a batch keeps its order', () async {
      await setUpUser(threshold: 1);

      // 1000, −50, 950, −70 and −30: 850 is left, nothing is unknown.
      await enter(balance(100000, at: '2026-12-24T18:05:00Z'));
      await record(transaction(-5000, at: '2026-12-24T18:06:00Z'));
      await enter(balance(95000, at: '2026-12-24T18:07:00Z'));
      await record(transaction(-7000, at: '2026-12-24T18:08:00Z'));
      await record(transaction(-3000, at: '2026-12-24T18:09:00Z'));

      expect(await numbers(), (85000, 85000, 0));
    });

    test('the moment is that of the server', () async {
      await setUpUser(threshold: 1);
      // Has a balance of the same moment, but is another account.
      await createAccount(0);

      await record(transaction(-5000, at: '2026-12-24T23:00:00Z'));
      expect(await server.rows('SELECT occurred_at FROM transactions'), [
        [DateTime.utc(2026, 12, 24, 18)],
      ]);

      // An hour later the bank shows 950.
      server.clock.advance(const Duration(hours: 1));
      await enter(balance(95000, at: '2026-12-24T19:00:00Z'));
      expect(await numbers(), (95000, 95000, 0));

      // After the balance of the same moment.
      await enter(balance(90000, at: '2026-12-24T23:00:00Z'));
      expect(await server.rows('SELECT max(moment) FROM balance_snapshots'), [
        [DateTime.utc(2026, 12, 24, 19, 0, 0, 0, 1)],
      ]);
      expect(
        await server.rows('''
        SELECT occurred_at FROM transactions WHERE kind = 'discrepancy'
      '''),
        [
          [DateTime.utc(2026, 12, 24, 19, 0, 0, 0, 1)],
        ],
      );
    });

    test('a statement of today does not move it to tomorrow', () async {
      await setUpUser();
      await server.rows('''
        INSERT INTO balance_snapshots (user_id, id, account_id, amount, kind,
          source, moment, moment_rank, recorded_at)
        SELECT user_id, gen_random_uuid(), id, 100000, 'posted', 'statement',
          '2026-12-25T00:00:00Z', 0, '2026-12-24T17:00:00Z' FROM accounts
      ''');

      await record(transaction(-5000, at: '2026-12-24T18:05:00Z'));

      expect(await server.rows('SELECT occurred_on::text FROM transactions'), [
        ['2026-12-24'],
      ]);
    });
  });

  group('is refused and changes nothing:', () {
    test('an amount that is 0 or in another currency', () async {
      await setUpUser();
      final before = await server.dump();

      await expectRefused(await sendTransaction(transaction(0)), 'zeroAmount');
      await expectRefused(
        await sendTransaction(transaction(-1, currency: 'USD')),
        'invalidPayload',
        'payload.amount',
      );
      await expectRefused(
        await sendBalance(balance(1, currency: 'USD')),
        'invalidPayload',
        'payload.amount',
      );

      expect(await server.dump(), before);
      // But an account can be empty.
      await enter(balance(0));
    });

    test('a value beyond its limit', () async {
      await setUpUser();
      final before = await server.dump();
      const limit = maxAmountMinor;

      for (final (type, payload, field) in [
        ('recordTransaction', transaction(limit + 1), 'amount.minor'),
        ('recordTransaction', transaction(-limit - 1), 'amount.minor'),
        ('recordTransaction', transaction(1, at: '0001-01-01'), 'occurredAt'),
        ('recordBalance', balance(limit + 1), 'amount.minor'),
        ('recordBalance', balance(-limit - 1), 'amount.minor'),
      ]) {
        await expectRefused(
          await server.command(token, type, payload),
          'invalidPayload',
          'payload.$field',
        );
      }

      expect(await server.dump(), before);

      await record(transaction(limit));
      await record(transaction(-limit));
      await enter(balance(-limit));
      // 1000 + 10^15 − 10^15 before, −10^15 after.
      expect((await discrepancies()).single.first, -limit - 100000);
    });

    test('an archived or unknown account', () async {
      await setUpUser();
      final archived = await createAccount(100000);
      await server.rows(
        "UPDATE accounts SET status = 'archived', archived_at = now() "
        "WHERE id = '$archived'",
      );
      final before = await server.dump();

      for (final account in [archived, _unknownId]) {
        await expectRefused(
          await sendTransaction(transaction(-1, account: account)),
          'notFound',
        );
        await expectRefused(
          await sendBalance(balance(1, account: account)),
          'notFound',
        );
      }

      expect(await server.dump(), before);
    });

    test('a user without a time zone', () async {
      await settings({'primaryCurrency': 'EUR'});
      card = await createAccount(100000);
      final before = await server.dump();

      await expectRefused(
        await sendTransaction(transaction(-1)),
        'invalidPayload',
        'payload.occurredAt',
      );
      await expectRefused(
        await sendBalance(balance(1)),
        'invalidPayload',
        'payload.at',
      );

      expect(await server.dump(), before);
    });
  });

  test('the second currency has its own threshold and module', () async {
    await setUpUser();
    await settings({
      'modules': ['secondCurrency'],
      'secondCurrency': 'USD',
    });
    final dollars = await createAccount(
      100000,
      role: 'second',
      currency: 'USD',
    );
    server.clock.advance(const Duration(hours: 1));
    Map<String, Object?> spent(int amount) => transaction(
      amount,
      account: dollars,
      currency: 'USD',
      at: '2026-12-24T18:10:00Z',
    );
    Map<String, Object?> entered(int amount, String time) => balance(
      amount,
      account: dollars,
      currency: 'USD',
      at: '2026-12-24T18:$time:00Z',
    );

    // It has no threshold yet, the one of the first currency is 200.
    await record(spent(-30000));
    await enter(entered(100000, '20'));
    expect(await reviewItems(), isEmpty);

    await settings({
      'thresholds': {'primary': _money(20000), 'second': _money(5000, 'USD')},
    });
    // 60 of 1000, then 50 of them arrive late.
    await enter(entered(94000, '30'));
    await record({...spent(-5000), 'occurredAt': '2026-12-24T18:25:00Z'});
    expect(await reviewItems(), [
      ['discrepancy', 'waiting', -6000],
    ]);
    expect(await discrepancies(), [
      [-6000, -1000, 'waiting'],
    ]);
    // The first currency does not change.
    expect((await feed()).canSpend.untilPayout.minor, 100000);

    await settings({'modules': <String>[]});
    final before = await server.dump();
    await expectRefused(
      await sendTransaction(spent(-1)),
      'secondCurrencyModuleOff',
    );
    await expectRefused(
      await sendBalance(entered(1, '40')),
      'secondCurrencyModuleOff',
    );
    expect(await server.dump(), before);
  });

  group('instead of an unrecognized notification', () {
    Future<void> addItem({
      String kind = 'unrecognized',
      String status = 'waiting',
      String login = 'anna',
    }) async {
      await server.rows('DELETE FROM review_items');
      await server.rows('''
        INSERT INTO review_items (user_id, id, kind, reason, status)
        SELECT id, '$_itemId', '$kind', 'notParsed', '$status'
        FROM users WHERE login = '$login'
      ''');
    }

    test('the item leaves the queue', () async {
      await setUpUser();
      await addItem();
      final since = (await feed()).rev;

      await record(transaction(-4500, replaces: _itemId));

      expect(await reviewItems(), [
        // With the entry, for a re-run of the notification.
        ['unrecognized', 'reviewed', -4500],
      ]);
      expect(await numbers(), (95500, 95500, 0));
      final changes = SyncBatch.fromJson(
        (await server.sync(token, since: since)).json,
      ).changes;
      expect([
        for (final change in changes) change.entity,
      ], unorderedEquals(['transactions', 'review_items']));
    });

    test('nothing is recorded when the item does not wait', () async {
      await setUpUser();
      await server.createUser('boris', _password);

      for (final (add, code) in [
        (() => addItem(status: 'reviewed'), 'alreadyReviewed'),
        (() => addItem(status: 'dismissed'), 'alreadyReviewed'),
        (() => addItem(status: 'resolved'), 'alreadyReviewed'),
        (() => addItem(kind: 'large'), 'notFound'),
        (() => addItem(login: 'boris'), 'notFound'),
      ]) {
        await add();
        final before = await server.dump();
        await expectRefused(
          await sendTransaction(transaction(-4500, replaces: _itemId)),
          code,
        );
        expect(await server.dump(), before);
      }
    });
  });

  for (final (inner, outer, stay) in [
    (true, false, [3]),
    (false, true, [0, 2, 3]),
    (false, false, [3]),
    (true, true, [0, 1, 2, 3]),
  ]) {
    test('an attempt in another one, $inner, in $outer: only what has worked '
        'as a whole stays', () async {
      await setUpUser();
      const error = DomainError(DomainErrorCode.notFound);
      final ids = [
        for (var i = 0; i < 4; i++) await ingest(server.random.uuid()),
      ];

      await inTransaction((db) async {
        final outerError = await db.attempt(() async {
          await cancelHold(db, ids[0]);
          final innerError = await db.attempt(() async {
            await cancelHold(db, ids[1]);
            if (!inner) throw error;
          });
          expect(innerError, inner ? null : error);
          await cancelHold(db, ids[2]);
          if (!outer) throw error;
        });
        expect(outerError, outer ? null : error);
        await cancelHold(db, ids[3]);
      });

      final rows = await server.rows(
        "SELECT id::text FROM transactions WHERE status = 'cancelled'",
      );
      expect([
        for (final row in rows) row.single,
      ], unorderedEquals([for (final i in stay) ids[i]]));
    });
  }
}
