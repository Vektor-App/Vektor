import 'dart:math';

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

  /// Signs in as a new user, and all that follows is theirs.
  Future<void> openUser(String name) async {
    await server.createUser(name, _password);
    token = await server.token(name, _password);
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
  }

  setUp(() async {
    server = await AuthHarness.start();
    await openUser('anna');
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

  group('S-26c: what waits on an archived account', () {
    const people = {'type': 'peopleUnexpected'};

    /// "Can spend", what is left of the line and of the reserve, and the everyday
    /// spending.
    Future<List<int?>> numbers() async {
      final FeedView(:canSpend, :current) = await feed();

      return [
        canSpend.untilPayout.minor,
        current.reserve?.lineLeft.minor,
        current.reserve?.amount.minor,
        current.everydaySpent?.minor,
      ];
    }

    Future<String> hold(int euros, {String? on, bool isPosted = false}) async {
      await send('recordNotification', {
        'sourceRef': server.random.uuid(),
        'notificationKey': _key,
        'package': _bank,
        'postedAt': server.clock.now().toIso8601String(),
        'parsed': {
          'amount': _money(euros),
          'isHold': !isPosted,
          'balanceKind': 'available',
        },
      });
      final [[id]] = await server.rows(
        'SELECT id::text FROM transactions WHERE user_id = '
        "(SELECT user_id FROM accounts WHERE id = '${on ?? cash}') "
        'ORDER BY recorded_rev DESC LIMIT 1',
      );

      return id! as String;
    }

    Future<Reply> assign(String id, Json assignment) => server.command(
      token,
      'assign',
      {'transactionId': id, 'assignment': assignment},
    );

    /// Line 200, reserve 50, everyday 400, the event is in January. The bank app
    /// is of the account [cash].
    Future<({String rent, String event})> live() async {
      final [[user]] = await server.rows(
        "SELECT user_id::text FROM accounts WHERE id = '$cash'",
      );
      await added(schedule(card));
      await added({'type': 'peopleLine', 'amount': _money(200)});
      await added({'type': 'everydaySpending', 'amount': _money(400)});
      final payment = await added(rent(card));
      final event = await added({
        'type': 'yearlyEvent',
        'name': 'Birthday',
        'amount': _money(90),
        'date': '2027-01-05',
        'repeats': true,
      });
      final payout = server.random.uuid();
      await server.rows('''
        INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
          no_payout)
        VALUES ('$user', '$payout', '2026-12-15', '2026-12-15', 0, true)
      ''');
      await server.rows('''
        UPDATE periods SET kind = 'regular', start_date = '2026-12-15',
          payout_id = '$payout', next_expected_date = '2027-01-15'
        WHERE user_id = '$user'
      ''');
      await server.rows('''
        INSERT INTO reserve_entries (user_id, id, at, kind, amount, was, became)
        VALUES ('$user', '${server.random.uuid()}', now(), 'correction', 5000,
          0, 5000)
      ''');
      await server.rows("UPDATE users SET rev = rev + 1 WHERE id = '$user'");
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
      await send('saveNotificationSource', {
        'package': _bank,
        'appLabel': 'Bank',
        'templateId': template,
        'accountId': cash,
        'silenceDays': 3,
        'warningHidden': false,
      });
      server.clock.advance(const Duration(minutes: 1));

      return (rent: payment, event: event);
    }

    test('its answer counts when the account is back', () async {
      await live();
      final large = await record(cash, -300);
      final before = await numbers();
      expect(before.skip(1), [20000, 5000, 30000]);

      await ok(archive(cash, isConfirmed: true));
      final archived = await numbers();
      // The account had 120 - 300.
      expect(archived, [before[0]! + 18000, 20000, 5000, 30000]);

      await ok(assign(large, people));
      expect(await numbers(), archived);

      await ok(restore('account', cash));
      expect(await numbers(), [before[0]! + 25000, 0, 0, 0]);
    });

    test('a hold is not counted, whatever becomes of it', () async {
      await live();
      final held = await hold(-40);
      await ok(assign(held, people));
      final before = await numbers();
      expect(before.skip(1), [16000, 5000, 0]);

      await ok(archive(cash, isConfirmed: true));
      final archived = await numbers();
      // 80 was on the account, and the line has its 40 again.
      expect(archived, [before[0]! - 8000 - 4000, 20000, 5000, 0]);

      await ok(
        server.command(token, 'resolveHold', {
          'transactionId': held,
          'decision': 'cancelled',
        }),
      );
      expect(await numbers(), archived);
      await ok(restore('account', cash));
      expect(await numbers(), [before[0], 20000, 5000, 0]);
    });

    test('what was named before stays as it was', () async {
      await live();
      await record(cash, -70);
      await ok(assign(await record(cash, -30), people));
      final before = await numbers();
      expect(before.skip(1), [17000, 5000, 7000]);

      await ok(archive(cash, isConfirmed: true));
      final archived = await numbers();
      // Its everyday spending is not reserved again.
      expect(archived, [before[0]! - 2000, 17000, 5000, 7000]);
      expect((await feed()).current.everydayLeft?.minor, 33000);
    });

    test('what a closed period has covered stays, too', () async {
      Future<List<int?>> answered({required bool isArchived}) async {
        await live();
        final large = await record(cash, -300);
        if (isArchived) await ok(archive(cash, isConfirmed: true));
        server.clock.advance(const Duration(days: 22));
        await send('confirmPayout', {
          'expectedDate': '2027-01-15',
          'actualDate': '2027-01-15',
          'amount': _money(0),
          'noPayout': true,
          'closingMarks': <Object?>[],
        });
        final before = await numbers();
        await ok(assign(large, people));
        if (!isArchived) return numbers();

        expect(await numbers(), before);
        // Nor does another command take it.
        await record(card, -1);
        expect((await numbers())[2], before[2]);
        await record(card, 1);
        await ok(restore('account', cash));

        return numbers();
      }

      final archived = await answered(isArchived: true);
      server.clock.advance(const Duration(days: -22));
      await openUser('boris');
      expect(archived, await answered(isArchived: false));
    });

    test('an answer before the period is closed changes nothing in it', () async {
      Future<List<Object?>> closed({required bool isAnswered}) async {
        await live();
        final trip = await added({
          'type': 'yearlyEvent',
          'name': 'Trip',
          'amount': _money(90),
          'date': '2027-02-01',
          'repeats': false,
        });
        final large = await record(cash, -300);
        final early = await record(cash, -60);
        await ok(archive(cash, isConfirmed: true));
        if (isAnswered) {
          await ok(assign(large, people));
          await ok(assign(early, {'type': 'eventSpend', 'itemId': trip}));
        }
        server.clock.advance(const Duration(days: 22));
        await send('confirmPayout', {
          'expectedDate': '2027-01-15',
          'actualDate': '2027-01-15',
          'amount': _money(0),
          'noPayout': true,
          'closingMarks': <Object?>[],
        });
        final written = await server.rows(
          "SELECT kind, amount::text, '' FROM reserve_entries WHERE user_id = "
          "(SELECT user_id FROM accounts WHERE id = '$cash') "
          "UNION ALL SELECT 'period', '', allocation::text FROM periods "
          "WHERE status = 'open' AND user_id = "
          "(SELECT user_id FROM accounts WHERE id = '$cash') ORDER BY 1, 2",
        );
        final ids = RegExp('[0-9a-f]{8}-[0-9a-f-]{27}');

        return [...await numbers(), '$written'.replaceAll(ids, 'id')];
      }

      final answered = await closed(isAnswered: true);
      server.clock.advance(const Duration(days: -22));
      await openUser('boris');
      expect(answered, await closed(isAnswered: false));
    });

    test('a payment is paid with it only while it is there', () async {
      final (:rent, event: _) = await live();
      final paid = {
        'type': 'paymentPaid',
        'itemId': rent,
        'occurrence': '2026-12-28',
      };
      final held = await hold(-300);
      await ok(assign(held, paid));
      final late = await record(cash, -310);
      final [spent, ...] = await numbers();

      await ok(archive(cash, isConfirmed: true));
      // Nothing has paid it any more, and 490 were missing on the account.
      expect(await canSpend(), spent! ~/ 100 + 490 - 300);
      expect((await feed()).current.balances, hasLength(2));

      for (final (type, payload) in [
        ('assign', {'transactionId': late, 'assignment': paid}),
        (
          'markPayment',
          {
            'itemId': rent,
            'occurrence': '2026-12-28',
            'mark': 'paid',
            'transactionId': late,
          },
        ),
      ]) {
        await refuses(
          () => server.command(token, type, payload),
          'invalidPayload',
          _field('transactionId'),
        );
      }

      // The user can say that it is paid.
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-28',
        'mark': 'paid',
      });
      expect(await canSpend(), spent ~/ 100 + 490);
    });

    Json paidRent(String rent) => {
      'type': 'paymentPaid',
      'itemId': rent,
      'occurrence': '2026-12-28',
    };

    Future<List<(PaymentMark, bool)>> payments(String rent) async => [
      for (final view in (await feed()).current.payments)
        if (view.itemId == rent && view.occurrence == LocalDate(2026, 12, 28))
          (view.mark, view.transactionId != null),
    ];

    test('a payment that it has paid stays paid until it is back', () async {
      final (rent: payment, event: _) = await live();
      final gym = await added({...rent(card), 'name': 'Gym'});
      final spent = await record(cash, -300);
      final other = await record(card, -300);
      await ok(assign(spent, paidRent(payment)));
      await ok(archive(cash, isConfirmed: true));
      final archived = await numbers();
      expect(await payments(payment), [(PaymentMark.paid, true)]);

      Json marked(String mark, [String? transaction]) => {
        'itemId': payment,
        'occurrence': '2026-12-28',
        'mark': mark,
        'transactionId': ?transaction,
      };
      for (final (type, payload) in [
        ('unassign', {'transactionId': spent, 'assignment': paidRent(payment)}),
        for (final assignment in [
          {'type': 'largeOther'},
          people,
          {'type': 'ownTransfer'},
          paidRent(gym),
        ])
          ('assign', {'transactionId': spent, 'assignment': assignment}),
        ('markPayment', marked('unpaid')),
        ('markPayment', marked('skipped')),
        ('markPayment', marked('outside')),
        ('markPayment', marked('paid', other)),
        ('assign', {'transactionId': other, 'assignment': paidRent(payment)}),
      ]) {
        await refuses(
          () => server.command(token, type, payload),
          'accountArchived',
          {'accountId': cash},
        );
      }

      // The same again is no change.
      await send('markPayment', marked('paid'));
      await ok(assign(spent, paidRent(payment)));
      expect(await numbers(), archived);

      await ok(restore('account', cash));
      await send('unassign', {
        'transactionId': spent,
        'assignment': paidRent(payment),
      });
      expect(await payments(payment), [(PaymentMark.unpaid, false)]);
    });

    for (final (name, type, changes, isPaid) in [
      ('deleted', 'deleteTransaction', <String, Object?>{}, false),
      ('smaller', 'editTransaction', {'amount': _money(-200)}, true),
      ('earlier', 'editTransaction', {'date': '2026-12-20'}, true),
    ]) {
      test('an expense that has paid is $name at once', () async {
        Future<(List<int?>, List<int?>)> corrected({
          required bool isArchived,
        }) async {
          final (:rent, event: _) = await live();
          final spent = await record(cash, -300);
          await ok(assign(spent, paidRent(rent)));
          if (isArchived) await ok(archive(cash, isConfirmed: true));
          await send(type, {'transactionId': spent, ...changes});
          expect(await payments(rent), [
            (isPaid ? PaymentMark.paid : PaymentMark.unpaid, isPaid),
          ]);

          final first = await numbers();
          final FeedView(:current) = await feed();
          final left = [
            ...current.balances,
            ...current.archivedBalances,
          ].singleWhere((view) => view.accountId == cash).available.minor;
          if (isArchived) await ok(restore('account', cash));

          return (
            [first[0]! - (isArchived ? 0 : left), ...first.skip(1)],
            await numbers(),
          );
        }

        final (first, back) = await corrected(isArchived: true);
        await openUser('boris');
        final (firstOther, other) = await corrected(isArchived: false);
        expect(first, firstOther);
        expect(back, other);
      });
    }

    test('records that are taken apart leave the payment paid', () async {
      final (:rent, event: _) = await live();
      await hold(-300, isPosted: true);
      await send('recordTransaction', {
        'accountId': cash,
        'amount': _money(-300),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'review',
        'assignment': paidRent(rent),
      });
      final [[item, later]] = await server.rows(
        'SELECT id::text, transaction_id::text FROM review_items '
        "WHERE kind = 'duplicate' AND status = 'waiting'",
      );
      await send('resolveDuplicate', {
        'reviewItemId': item,
        'decision': 'merge',
      });
      expect(await payments(rent), [(PaymentMark.paid, true)]);
      final [merged, ...] = await numbers();
      await ok(archive(cash, isConfirmed: true));
      final [archived, ...] = await numbers();

      // The other one is an expense of its own at once, like a new record.
      await send('unmerge', {'transactionId': later});
      expect(await payments(rent), [(PaymentMark.paid, true)]);
      expect(await numbers(), [archived, 20000, 5000, 30000]);
      await ok(restore('account', cash));
      expect(await payments(rent), [(PaymentMark.paid, true)]);
      expect(await numbers(), [merged! - 30000, 20000, 5000, 30000]);
    });

    test('no more is free for a goal than the feed says', () async {
      await live();
      final trip = await added(goal('Trip'), opening: 100);
      final event = await added({
        'type': 'yearlyEvent',
        'name': 'Wedding',
        'amount': _money(90),
        'date': '2027-02-01',
        'repeats': false,
      });
      // Before the payout: the new period needs less for the event.
      final early = await record(cash, -60);
      server.clock.advance(const Duration(days: 22));
      await send('confirmPayout', {
        'expectedDate': '2027-01-15',
        'actualDate': '2027-01-15',
        'amount': _money(2000),
        'closingMarks': <Object?>[],
      });
      await ok(archive(cash, isConfirmed: true));
      Future<int> free() async =>
          (await feed()).current.allocation!.free.minor ~/ 100;
      final before = await free();
      await ok(assign(early, {'type': 'eventSpend', 'itemId': event}));
      expect(await free(), before);

      final [[period]] = await server.rows(
        "SELECT id::text FROM periods WHERE status = 'open'",
      );
      Json extra(int euros) => {
        'periodId': period,
        'item': {'itemId': trip},
        'change': {'type': 'extraContribution', 'amount': _money(euros)},
      };
      await refuses(
        () => server.command(token, 'setDeviation', extra(before + 1)),
        'invalidPayload',
        _field('change.amount'),
      );
      await send('setDeviation', extra(before));
      expect(await free(), 0);
    });

    test('what a hold has set aside is kept for when it is back', () async {
      await live();
      final trip = await added(goal('Trip'), opening: 100);
      final gym = await added(goal('Gym'));
      final held = await hold(-80);
      await ok(
        assign(held, {
          'type': 'toSavings',
          'splits': [
            for (final (id, euros) in [(trip, 50), (gym, 30)])
              {
                'target': {'type': 'goal', 'itemId': id},
                'amount': _money(euros),
              },
          ],
        }),
      );
      server.clock.advance(const Duration(days: 1));
      await send('recordBalance', {
        'accountId': savings,
        'amount': _money(1000),
        'kind': 'available',
        'at': server.clock.now().toIso8601String(),
      });
      await ok(archive(cash, isConfirmed: true));
      expect(await savedIn(), {trip: 100, gym: 0});

      // 180 of the 1000 are for the two goals then.
      await refuses(
        () => server.command(token, 'addPlanItem', {
          'kind': 'goal',
          'data': goal('Bike'),
          'effectiveFrom': '2026-12-25',
          'opening': _money(821),
        }),
        'invalidPayload',
        _field('opening'),
      );
      final [[version]] = await server.rows(
        "SELECT id::text FROM plan_versions WHERE item_id = '$gym'",
      );
      await refuses(
        () => server.command(token, 'undoPlanVersion', {
          'itemId': gym,
          'versionId': version,
        }),
        'undoUnavailable',
      );
      for (final (day, code, params) in [
        ('2026-12-30', 'invalidPayload', _field('effectiveFrom')),
        ('2026-12-25', 'moveToRequired', null),
      ]) {
        await refuses(
          () => server.command(token, 'deletePlanItem', {
            'itemId': gym,
            'effectiveFrom': day,
            'reason': 'x',
          }),
          code,
          params,
        );
      }

      final spent = await record(savings, -150);
      await ok(assign(spent, {'type': 'fromGoal', 'goalId': trip}));
      await ok(restore('account', cash));
      expect(await savedIn(), {trip: 0, gym: 30});
    });

    test('a payment of a hold is changed as it is shown', () async {
      final (:rent, event: _) = await live();
      final held = await hold(-300);
      await ok(assign(held, paidRent(rent)));
      await ok(archive(cash, isConfirmed: true));
      expect(await payments(rent), [(PaymentMark.unpaid, false)]);

      final [[period]] = await server.rows(
        "SELECT id::text FROM periods WHERE status = 'open'",
      );
      await send('setDeviation', {
        'periodId': period,
        'item': {'itemId': rent, 'occurrence': '2026-12-28'},
        'change': {'type': 'setAmount', 'amount': _money(250)},
      });
    });

    test('a payment that was carried is carried again without it', () async {
      final (:rent, event: _) = await live();
      server.clock.advance(const Duration(days: 22));
      await send('confirmPayout', {
        'expectedDate': '2027-01-15',
        'actualDate': '2027-01-15',
        'amount': _money(0),
        'noPayout': true,
        'closingMarks': [
          {
            'item': {'itemId': rent, 'occurrence': '2026-12-28'},
            'mark': 'carried',
          },
        ],
      });
      Future<List<(PaymentMark, bool)>> payments() async => [
        for (final view in (await feed()).current.payments)
          if (view.occurrence == LocalDate(2026, 12, 28))
            (view.mark, view.transactionId != null),
      ];
      expect(await payments(), [(PaymentMark.unpaid, false)]);

      final held = await hold(-300);
      await ok(
        assign(held, {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2026-12-28',
        }),
      );
      expect(await payments(), [(PaymentMark.paid, true)]);
      final [paid, ...] = await numbers();

      await ok(archive(cash, isConfirmed: true));
      expect(await payments(), [(PaymentMark.unpaid, false)]);
      // 180 were missing on the account.
      expect(await canSpend(), paid! ~/ 100 + 180 - 300);
    });

    test('a deposit is not everyday spending when it is undone', () async {
      await live();
      final trip = await added(goal('Trip'), opening: 600);
      final deposit = await record(cash, -50);
      final toTrip = {
        'type': 'toSavings',
        'splits': [
          {
            'target': {'type': 'goal', 'itemId': trip},
            'amount': _money(50),
          },
        ],
      };
      await ok(assign(deposit, toTrip));
      expect(await savedIn(), {trip: 650});
      await ok(archive(cash, isConfirmed: true));
      final archived = await numbers();
      expect(archived.skip(1), [20000, 5000, 0]);

      await send('unassign', {'transactionId': deposit, 'assignment': toTrip});
      expect(await savedIn(), {trip: 600});
      expect((await numbers()).skip(1), archived.skip(1));
    });

    test('a goal on another account from today takes nothing again', () async {
      await live();
      final vault = await createAccount('Vault', 0, type: 'savings');
      final trip = await added(goal('Trip'));
      final glasses = await added({
        'type': 'goal',
        'name': 'Glasses',
        'accountId': savings,
        'target': _money(900),
        'kind': 'byDate',
        'date': '2027-06-01',
      });
      server.clock.advance(const Duration(days: 22));
      await send('confirmPayout', {
        'expectedDate': '2027-01-15',
        'actualDate': '2027-01-15',
        'amount': _money(0),
        'noPayout': true,
        'closingMarks': <Object?>[],
      });
      Future<Object?> move(
        String id,
        String account, {
        int contribution = 100,
      }) => send('revisePlanItem', {
        'itemId': id,
        'data': id == trip
            ? {
                ...goal('Trip', account: account),
                'contribution': _money(contribution),
              }
            : {
                'type': 'goal',
                'name': 'Glasses',
                'accountId': account,
                'target': _money(900),
                'kind': 'byDate',
                'date': '2027-06-01',
              },
        'effectiveFrom': '2027-01-15',
        'reason': 'x',
      });
      var home = savings;

      // Nothing, a part and all of the contribution is set aside.
      for (final euros in [0, 40, 60]) {
        if (euros > 0) {
          for (final id in [trip, glasses]) {
            await ok(
              assign(await record(card, -euros), {
                'type': 'toSavings',
                'splits': [
                  {
                    'target': {'type': 'goal', 'itemId': id},
                    'amount': _money(euros),
                  },
                ],
              }),
            );
          }
        }

        final before = await numbers();
        final other = home == savings ? vault : savings;
        for (final id in [trip, glasses]) {
          await move(id, other);
          expect(await numbers(), before, reason: '$euros');
        }
        home = other;
      }

      // Another contribution does take the rest.
      final before = await canSpend();
      await move(trip, home, contribution: 150);
      expect(await canSpend(), before - 50);
    });

    test(
      'while a payout is late, the plan before it holds the account',
      () async {
        final (rent: payment, event: _) = await live();
        await send('revisePlanItem', {
          'itemId': payment,
          'data': rent(cash),
          'effectiveFrom': '2026-12-24',
          'reason': 'x',
        });
        server.clock.advance(const Duration(days: 30));
        await send('revisePlanItem', {
          'itemId': payment,
          'data': rent(card),
          'effectiveFrom': '2027-01-20',
          'reason': 'x',
        });

        await refuses(() => archive(cash, isConfirmed: true), 'accountInUse', {
          'list': [payment],
        });
      },
    );

    for (var seed = 0; seed < 12; seed++) {
      test('no answer and no hold changes a number, seed $seed', () async {
        /// The numbers at the end, and whether each answer was taken.
        Future<List<Object?>> play({required bool isArchived}) async {
          final random = Random(seed);
          final (:rent, :event) = await live();
          final purposes = [
            people,
            {'type': 'largeOther'},
            {'type': 'everyday'},
            {'type': 'eventSpend', 'itemId': event},
            {'type': 'paymentPaid', 'itemId': rent, 'occurrence': '2026-12-28'},
          ];
          final statuses = <int>[];
          // A payment only before the archiving: see the test above.
          Future<void> answer(String id, {bool isLate = false}) async =>
              statuses.add(
                (await assign(
                  id,
                  purposes[random.nextInt(isLate ? 4 : 5)],
                )).status,
              );
          final named = <String>[];
          final open = <String>[];
          final holds = <String>[];

          for (var i = 0; i < 6; i++) {
            server.clock.advance(const Duration(minutes: 1));
            final euros = -10 * (1 + random.nextInt(30));
            final isHold = random.nextInt(3) == 0;
            final id = isHold ? await hold(euros) : await record(cash, euros);
            final isNamed = random.nextBool();
            if (isNamed) await answer(id);
            (isHold
                    ? holds
                    : isNamed
                    ? named
                    : open)
                .add(id);
          }

          var before = await feed();
          final onCash = before.current.balances.firstWhere(
            (view) => view.accountId == cash,
          );
          if (isArchived) await ok(archive(cash, isConfirmed: true));
          final archived = await numbers();

          if (isArchived) {
            // The screen has said so.
            expect(
              archived.first,
              before.canSpend.untilPayout.minor -
                  onCash.available.minor +
                  (onCash.besides?.minor ?? 0),
            );
          }

          for (final id in [...open, ...holds, ...open]) {
            server.clock.advance(const Duration(minutes: 1));
            if (holds.contains(id) && random.nextBool()) {
              final reply = await server.command(token, 'resolveHold', {
                'transactionId': id,
                'decision': 'cancelled',
              });
              statuses.add(reply.status);
            } else {
              await answer(id, isLate: true);
            }
            if (isArchived) expect(await numbers(), archived);
          }

          if (isArchived) {
            before = await feed();
            final gone = before.current.archivedBalances.single;
            await ok(restore('account', cash));
            expect(
              (await numbers()).first,
              before.canSpend.untilPayout.minor +
                  gone.available.minor +
                  (gone.besides?.minor ?? 0),
            );
          }

          return [
            ...await numbers(),
            for (final PaymentView(:mark) in (await feed()).current.payments)
              mark.name,
            ...statuses,
          ];
        }

        final archived = await play(isArchived: true);
        await openUser('boris');
        expect(archived, await play(isArchived: false));
      });
    }
  });

  group('a pot with transactions and a rule', () {
    late String trip;
    late String put;
    late String spent;

    Future<Reply> assign(String id, Json assignment) => server.command(
      token,
      'assign',
      {'transactionId': id, 'assignment': assignment},
    );

    /// What the rule does with a new transfer.
    Future<int?> setAside() async {
      final before = (await savedIn())[trip];
      server.clock.advance(const Duration(minutes: 1));
      await record(savings, 70);
      final after = (await savedIn())[trip];

      return before == null || after == null ? null : after - before;
    }

    setUp(() async {
      trip = await added(goal('Trip'), opening: 200);
      put = await record(savings, 100);
      await ok(
        assign(put, {
          'type': 'toSavings',
          'splits': [
            {
              'target': {'type': 'goal', 'itemId': trip},
              'amount': _money(100),
            },
          ],
        }),
      );
      spent = await record(savings, -50);
      await ok(assign(spent, {'type': 'fromGoal', 'goalId': trip}));
      await send('saveTransferRule', {
        'toAccountId': savings,
        'amount': _money(70),
        'target': {'type': 'goal', 'itemId': trip},
      });
      expect(await savedIn(), {trip: 250});
      expect(await setAside(), 70);
    });

    test('S-26d: deleted, its transactions stay as they are', () async {
      await send('deletePlanItem', {
        'itemId': trip,
        'effectiveFrom': '2026-12-24',
        'reason': 'x',
        'moveTo': {'kind': 'release'},
      });

      for (final id in [put, spent]) {
        for (final (type, changes) in [
          if (id == spent)
            ('cancelWithdrawal', <String, Object?>{})
          else
            (
              'unassign',
              {
                'assignment': {
                  'type': 'toSavings',
                  'splits': [
                    {
                      'target': {'type': 'goal', 'itemId': trip},
                      'amount': _money(100),
                    },
                  ],
                },
              },
            ),
          ('editTransaction', {'amount': _money(id == put ? 90 : -40)}),
          ('deleteTransaction', <String, Object?>{}),
        ]) {
          await refuses(
            () =>
                server.command(token, type, {'transactionId': id, ...changes}),
            'savingsUsed',
            {
              'list': [trip],
            },
          );
        }
      }

      expect(await setAside(), isNull);
      await refuses(() => restore('goal', trip), 'notFound');

      // Only the undo brings it back, without its money.
      final [[version]] = await server.rows(
        "SELECT id::text FROM plan_versions WHERE item_id = '$trip' "
        "AND kind = 'deleted'",
      );
      await send('undoPlanVersion', {'itemId': trip, 'versionId': version});
      expect(await savedIn(), {trip: 0});
      expect(await setAside(), 70);
    });

    test('S-26e: in the archive its rule waits for it', () async {
      final vault = await createAccount('Vault', 0, type: 'savings');
      Future<void> archived() => send('archiveGoal', {
        'goalId': trip,
        'moveTo': {'kind': 'release'},
      });

      await archived();
      expect(await setAside(), isNull);
      await ok(restore('goal', trip));
      expect(await savedIn(), {trip: 0});
      expect(await setAside(), 70);

      // The rule is for transfers to the account that it was on.
      await archived();
      await ok(restore('goal', trip, account: vault));
      expect(await setAside(), 0);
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
