import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _bank = 'com.example.bank';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
final _key = 'a1' * 32;

typedef Json = Map<String, Object?>;

Json _money(int euros, [String currency = 'EUR']) => {
  'minor': euros * 100,
  'currency': currency,
};

Json _field(String name) => {'field': 'payload.$name'};

/// 1000 is on the card, 120 in cash and 1000 on the savings account since the
/// morning of December 24, the threshold is 200. The period began on the 1st.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String cash;
  late String savings;

  Future<Object?> send(String type, Json payload) async {
    final reply = await server.command(token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> createAccount(
    String name,
    int euros, {
    String type = 'everyday',
    String role = 'primary',
    String currency = 'EUR',
  }) async {
    final result = await send('createAccount', {
      'name': name,
      'type': type,
      'currencyRole': role,
      'balance': _money(euros, currency),
    });

    return (result! as Json)['accountId']! as String;
  }

  Json goal(String name, {String? account}) => {
    'type': 'goal',
    'name': name,
    'accountId': account ?? savings,
    'target': _money(2000),
    'kind': 'asap',
    'contribution': _money(100),
  };

  Json cushion() => {
    'type': 'cushion',
    'accountId': savings,
    'size': _money(3000),
    'contribution': _money(100),
  };

  Json rent(String account) => {
    'type': 'mandatoryPayment',
    'name': 'Rent',
    'amount': _money(300),
    'frequency': {'type': 'everyPeriod', 'day': 28},
    'accountId': account,
  };

  Json schedule(String account) => {
    'type': 'incomeSchedule',
    'day': 15,
    'accountId': account,
  };

  Future<String> added(
    Json data, {
    int opening = 0,
    String from = '2026-12-24',
  }) async {
    final result = await send('addPlanItem', {
      'kind': data['type'],
      'data': data,
      'effectiveFrom': from,
      if (opening > 0) 'opening': _money(opening),
    });

    return (result! as Json)['itemId']! as String;
  }

  Future<String> record(String account, int euros) async {
    final result = await send('recordTransaction', {
      'accountId': account,
      'amount': _money(euros),
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': 'everyday',
    });

    return (result! as Json)['transactionId']! as String;
  }

  Future<Reply> archive(String account, {bool isConfirmed = false}) =>
      server.command(token, 'archiveAccount', {
        'accountId': account,
        'balanceConfirmed': isConfirmed,
      });

  Future<Reply> delete(String account) =>
      server.command(token, 'deleteAccount', {'accountId': account});

  Future<Reply> restore(String kind, String id, {String? account}) =>
      server.command(token, 'restoreArchived', {
        'kind': kind,
        'id': id,
        'accountId': ?account,
      });

  Future<void> ok(Future<Reply> reply) async {
    final Reply(:status, :json) = await reply;
    expect(status, 200, reason: '$json');
  }

  /// Nothing changes.
  Future<void> refuses(
    Future<Reply> Function() send,
    String code, [
    Object? params,
  ]) async {
    await server.sync(token);
    final before = await server.dump();
    expect(await send(), isError(422, code, params ?? isEmpty));
    expect(await server.dump(), before);
  }

  Future<FeedView> feed() async {
    final today = '${server.clock.now()}'.substring(0, 10);
    final batch = SyncBatch.fromJson(
      (await server.sync(token, feedFor: today)).json,
    );

    return batch.feed!;
  }

  Future<int> canSpend() async =>
      (await feed()).canSpend.untilPayout.minor ~/ 100;

  Future<Map<String, int>> savedIn() async => {
    for (final view in (await feed()).savings)
      view.itemId: view.accumulated.minor ~/ 100,
  };

  Future<List<Object?>> statusOf(String table, String id) async =>
      (await server.rows(
        'SELECT status, archived_at IS NOT NULL FROM $table '
        "WHERE id = '$id'",
      )).single;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    });
    card = await createAccount('Card', 1000);
    cash = await createAccount('Cash', 120);
    savings = await createAccount('Savings', 1000, type: 'savings');
    await send('updateSettings', {'setupStep': 'done'});
    await server.rows("UPDATE periods SET start_date = '2026-12-01'");
    server.clock.advance(const Duration(hours: 12));
  });

  group('an account', () {
    test('S-26a: with savings stays until they are moved', () async {
      final trip = await added(goal('Trip'));
      final safety = await added(cushion());
      final reserve = await added({
        'type': 'reserveAccount',
        'accountId': cash,
      });

      for (final (account, items) in [
        (savings, [trip, safety]),
        (cash, [reserve]),
      ]) {
        for (final send in [
          () => archive(account, isConfirmed: true),
          () => delete(account),
        ]) {
          await refuses(send, 'accountHasSavings', {
            'list': unorderedEquals(items),
          });
        }
      }

      for (final id in [safety, reserve]) {
        await refuses(
          () => server.command(token, 'deletePlanItem', {
            'itemId': id,
            'effectiveFrom': '2026-12-24',
            'reason': 'x',
          }),
          'itemNotDeletable',
        );
      }

      // Re-tied, it can go.
      await send('revisePlanItem', {
        'itemId': reserve,
        'data': {'type': 'reserveAccount', 'accountId': card},
        'effectiveFrom': '2026-12-24',
        'reason': 'x',
      });
      await ok(archive(cash, isConfirmed: true));
    });

    test('S-26b: of a payout, a payment or a rule stays', () async {
      final payouts = await added(schedule(cash));
      final payment = await added(rent(cash));
      final trip = await added(goal('Trip'));
      final rule =
          ((await send('saveTransferRule', {
                    'toAccountId': savings,
                    'fromAccountId': cash,
                    'amount': _money(50),
                    'target': {'type': 'goal', 'itemId': trip},
                  }))!
                  as Json)['ruleId']!
              as String;

      await refuses(() => archive(cash, isConfirmed: true), 'accountInUse', {
        'list': unorderedEquals([payouts, payment, rule]),
      });

      for (final (id, data) in [
        (payouts, schedule(card)),
        (payment, rent(card)),
      ]) {
        await send('revisePlanItem', {
          'itemId': id,
          'data': data,
          'effectiveFrom': '2026-12-24',
          'reason': 'x',
        });
      }

      await refuses(() => archive(cash, isConfirmed: true), 'accountInUse', {
        'list': [rule],
      });
      await send('deleteTransferRule', {'ruleId': rule});

      // The balance is the last thing to ask about.
      await refuses(() => archive(cash), 'balanceNotZero', {
        'amount': _money(120),
      });
      await ok(archive(cash, isConfirmed: true));
      expect(await statusOf('accounts', cash), ['archived', true]);
    });

    test('S-26: is in no calculation, its history stays', () async {
      await record(cash, -20);
      expect(await canSpend(), 1100);

      await ok(archive(cash, isConfirmed: true));

      final FeedView(:current, canSpend: forecast) = await feed();
      expect(forecast.untilPayout.minor, 100000);
      expect([
        for (final balance in current.balances) balance.accountId,
      ], unorderedEquals([card, savings]));
      expect(
        [
          for (final BalanceView(:accountId, :available)
              in current.archivedBalances)
            (accountId, available.minor),
        ],
        [(cash, 10000)],
      );
      expect(
        await server.rows(
          'SELECT amount::int, deleted_at FROM transactions '
          "WHERE account_id = '$cash'",
        ),
        [
          [-2000, null],
        ],
      );
    });

    test('with 0 goes without a question, below 0 it is asked', () async {
      final empty = await createAccount('Empty', 0);
      final loan = await createAccount('Loan', -50);

      await ok(archive(empty));
      await refuses(() => archive(loan), 'balanceNotZero', {
        'amount': _money(-50),
      });
      await ok(archive(loan, isConfirmed: true));
      expect(await canSpend(), 1120);
    });

    test('in the second currency has a balance of its own', () async {
      await send('updateSettings', {
        'modules': ['secondCurrency'],
        'secondCurrency': 'USD',
      });
      final travel = await createAccount(
        'Travel',
        70,
        role: 'second',
        currency: 'USD',
      );

      await refuses(() => archive(travel), 'balanceNotZero', {
        'amount': _money(70, 'USD'),
      });
      await ok(archive(travel, isConfirmed: true));
      expect(await canSpend(), 1120);
    });

    test('takes nothing new while it is archived', () async {
      await ok(archive(cash, isConfirmed: true));

      for (final (type, payload) in [
        (
          'recordTransaction',
          {
            'accountId': cash,
            'amount': _money(-1),
            'occurredAt': server.clock.now().toIso8601String(),
            'intent': 'everyday',
          },
        ),
        (
          'recordBalance',
          {
            'accountId': cash,
            'amount': _money(1),
            'kind': 'available',
            'at': server.clock.now().toIso8601String(),
          },
        ),
        (
          'addPlanItem',
          {
            'kind': 'mandatoryPayment',
            'data': rent(cash),
            'effectiveFrom': '2026-12-24',
          },
        ),
      ]) {
        await refuses(() => server.command(token, type, payload), 'notFound');
      }

      await refuses(() => archive(cash, isConfirmed: true), 'notFound');
    });

    test('S-26g: with transactions is only archived', () async {
      await record(cash, -120);

      await refuses(() => delete(cash), 'accountHasTransactions', isEmpty);
      await ok(archive(cash));
    });

    test(
      'S-26c: its notifications wait until the app has another one',
      () async {
        Json notification(int euros, {String? ref, bool isHold = false}) => {
          'sourceRef': ref ?? server.random.uuid(),
          'notificationKey': _key,
          'package': _bank,
          'postedAt': server.clock.now().toIso8601String(),
          'parsed': {
            'amount': _money(euros),
            'isHold': isHold,
            'balanceKind': 'available',
          },
        };
        final template =
            ((await send('saveTemplate', {
                      'template': {
                        'kind': 'notification',
                        'package': _bank,
                        'amount': r'(?<amount>\d+)',
                        'balanceKind': 'available',
                      },
                    }))!
                    as Json)['templateId']!
                as String;
        Future<void> bind(String account) => send('saveNotificationSource', {
          'package': _bank,
          'appLabel': 'Bank',
          'templateId': template,
          'accountId': account,
          'silenceDays': 3,
          'warningHidden': false,
        });
        Future<List<List<Object?>>> waiting() => server.rows(
          'SELECT kind, reason FROM review_items '
          "WHERE status = 'waiting' ORDER BY kind",
        );
        Future<List<List<Object?>>> recorded() => server.rows(
          'SELECT a.name, t.amount::int, t.status FROM transactions t '
          'JOIN accounts a ON a.id = t.account_id ORDER BY t.recorded_rev',
        );

        await bind(cash);
        await send('recordNotification', notification(-40, isHold: true));
        await send('recordNotification', notification(-300));
        final before = [
          ['Cash', -4000, 'hold'],
          ['Cash', -30000, 'posted'],
        ];
        expect(await recorded(), before);
        expect(await waiting(), [
          ['large', null],
        ]);

        await ok(archive(cash, isConfirmed: true));
        expect(await canSpend(), 1000);
        expect(
          await server.rows(
            'SELECT package, account_id, template_id::text '
            'FROM notification_sources',
          ),
          [
            [_bank, null, template],
          ],
        );

        // A device without a connection does not know that yet.
        final late = notification(-7);
        await send('recordNotification', late);
        expect(await recorded(), before);
        expect(await waiting(), [
          ['large', null],
          ['unrecognized', 'unbound'],
        ]);
        expect(await canSpend(), 1000);

        await bind(card);
        await send('recordNotification', late);
        expect(await recorded(), [
          ...before,
          ['Card', -700, 'posted'],
        ]);
        expect(await waiting(), [
          ['large', null],
        ]);
        expect(await canSpend(), 993);

        // What waited can still be answered.
        final [[large]] = await server.rows(
          "SELECT id::text FROM transactions WHERE amount = '-30000'",
        );
        await send('assign', {
          'transactionId': large,
          'assignment': {'type': 'largeOther'},
          'expectStatus': 'waiting',
        });
        expect(await waiting(), isEmpty);
      },
    );
  });

  group('S-26e: out of the archive', () {
    test('an account counts as before', () async {
      await record(cash, -20);
      final before = await feed();
      await ok(archive(cash, isConfirmed: true));
      await ok(restore('account', cash));

      final after = await feed();
      expect(after.canSpend.toJson(), before.canSpend.toJson());
      expect(after.current.toJson(), before.current.toJson());
      expect(await statusOf('accounts', cash), ['active', false]);
      await record(cash, -1);
      expect(await canSpend(), 1099);

      await refuses(() => restore('account', cash), 'notFound');
      await refuses(() => restore('account', _unknownId), 'notFound');
      await refuses(() => restore('goal', cash), 'notFound');
    });

    test('a goal has 0, the cushion keeps its 500', () async {
      final trip = await added(goal('Trip'), opening: 500);
      final safety = await added(cushion());
      await send('archiveGoal', {
        'goalId': trip,
        'moveTo': {'kind': 'cushion'},
      });
      expect(await savedIn(), {safety: 500});

      await ok(restore('goal', trip));

      expect(await savedIn(), {safety: 500, trip: 0});
      expect(await statusOf('plan_items', trip), ['active', false]);
      expect(
        await server.rows(
          'SELECT kind FROM plan_versions WHERE '
          "item_id = '$trip'",
        ),
        [
          ['added'],
        ],
      );
      await refuses(() => restore('goal', trip), 'notFound');
      await refuses(() => restore('goal', safety), 'notFound');
    });

    test('a contribution of the period is asked for again', () async {
      await added(schedule(card));
      final trip = await added(goal('Trip'));
      await server.rows('''
        INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
          no_payout)
        SELECT id, '$_unknownId', '2026-12-15', '2026-12-15', 0, true FROM users
      ''');
      await server.rows('''
        UPDATE periods SET kind = 'regular', start_date = '2026-12-15',
          payout_id = '$_unknownId', next_expected_date = '2027-01-15'
      ''');
      await server.rows('UPDATE users SET rev = rev + 1');
      expect(await canSpend(), 1020);

      await send('archiveGoal', {'goalId': trip});
      expect(await canSpend(), 1120);

      await ok(restore('goal', trip));
      expect(await canSpend(), 1020);
    });

    test('a goal whose account is gone needs another one', () async {
      final vault = await createAccount('Vault', 0, type: 'savings');
      final trip = await added(goal('Trip', account: vault));
      await send('archiveGoal', {'goalId': trip});
      await ok(delete(vault));

      for (final account in [null, vault, card, _unknownId]) {
        await refuses(
          () => restore('goal', trip, account: account),
          'invalidPayload',
          _field('accountId'),
        );
      }

      await ok(restore('goal', trip, account: savings));

      final view = (await feed()).savings.single;
      expect((view.itemId, view.accountId), (trip, savings));
      expect(
        await server.rows(
          "SELECT kind, effective_from::text, was->>'accountId', data, reason "
          "FROM plan_versions WHERE item_id = '$trip' ORDER BY seq",
        ),
        [
          ['added', '2026-12-24', null, goal('Trip', account: vault), null],
          ['changed', '2026-12-24', vault, goal('Trip'), null],
        ],
      );
    });

    test('so does one whose account is in the archive', () async {
      final vault = await createAccount('Vault', 0, type: 'savings');
      final trip = await added(goal('Trip', account: vault));
      await send('archiveGoal', {'goalId': trip});
      await ok(archive(vault));
      await refuses(
        () => restore('goal', trip),
        'invalidPayload',
        _field('accountId'),
      );

      // Or its account comes back first.
      await ok(restore('account', vault));
      await ok(restore('goal', trip));
      expect((await feed()).savings.single.accountId, vault);
    });

    test('without any savings account there is no place for it', () async {
      final trip = await added(goal('Trip'));
      await send('archiveGoal', {'goalId': trip});
      await ok(archive(savings, isConfirmed: true));

      await refuses(() => restore('goal', trip), 'needsSavingsAccount');
    });

    test('its later changes move to the other account too', () async {
      final vault = await createAccount('Vault', 0, type: 'savings');
      final trip = await added(goal('Trip', account: vault));
      await send('revisePlanItem', {
        'itemId': trip,
        'data': {...goal('Trip', account: vault), 'contribution': _money(70)},
        'effectiveFrom': '2027-02-01',
        'reason': 'x',
      });
      await send('archiveGoal', {'goalId': trip});
      await ok(delete(vault));

      await ok(restore('goal', trip, account: savings));

      expect(
        await server.rows(
          "SELECT effective_from::text, data->>'accountId', "
          "(data->'contribution'->>'minor')::int FROM plan_versions "
          "WHERE item_id = '$trip' ORDER BY seq OFFSET 2",
        ),
        [
          ['2026-12-24', savings, 10000],
          ['2027-02-01', savings, 7000],
        ],
      );
    });

    test('while a payout is late, it is at once on the other one', () async {
      final vault = await createAccount('Vault', 0, type: 'savings');
      await added(schedule(card));
      final trip = await added(goal('Trip', account: vault));
      await send('archiveGoal', {'goalId': trip});
      await ok(delete(vault));
      server.clock.advance(const Duration(days: 30));

      await ok(restore('goal', trip, account: savings));

      expect((await feed()).savings.single.accountId, savings);
    });
  });

  test('S-26d: a pot with money asks where it goes', () async {
    final safety = await added(cushion());

    for (final (type, payload, euros) in [
      ('archiveGoal', <String, Object?>{}, 500),
      ('deletePlanItem', {'effectiveFrom': '2026-12-24', 'reason': 'x'}, 300),
    ]) {
      final trip = await added(goal('Trip'), opening: euros);
      final was = (await savedIn())[safety]!;
      Future<Reply> end([Json? moveTo]) => server.command(token, type, {
        type == 'archiveGoal' ? 'goalId' : 'itemId': trip,
        ...payload,
        'moveTo': ?moveTo,
      });

      await refuses(end, 'moveToRequired');
      await ok(end({'kind': 'cushion'}));

      expect(await savedIn(), {safety: was + euros});
      // One event with its two sides.
      expect(
        await server.rows(
          "SELECT target->>'itemId', amount::int, count(*) OVER (PARTITION BY "
          "at)::int FROM savings_events WHERE kind = 'move' "
          'ORDER BY rev DESC LIMIT 2',
        ),
        unorderedEquals([
          [null, euros * 100, 2],
          [trip, -euros * 100, 2],
        ]),
      );
      server.clock.advance(const Duration(minutes: 1));
    }
  });
}
