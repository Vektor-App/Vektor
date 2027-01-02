import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../support/auth_harness.dart';
import '../support/member.dart';

const _nobody = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';
const _outside = {'type': 'largeOther'};
const _income = {'type': 'otherIncome'};

Json _shared(Object? id) => {'type': 'shared', 'expenseId': id};

Json _settled(Object? id) => {'type': 'settlement', 'settlementId': id};

void main() {
  late AuthHarness server;
  late Member anna;
  late Member boris;
  late String pair;

  /// What both see of a ledger: the balance of [anna], against that of [boris].
  Future<int> balance() async {
    final own = await anna.balance(pair);
    expect(await boris.balance(pair), -own!);

    return own;
  }

  Future<Json> expenseOf(Member member, Object? id) =>
      member.rowOf('shared_expenses', id);

  /// The history of the record [id] as [member] sees it, the first one first.
  Future<List<Json>> history(Member member, Object? id) async => [
    for (final row in await member.rowsOf('shared_history'))
      if (row['record_id'] == id)
        {'isOwn': row['is_own'], 'was': row['was'], 'became': row['became']},
  ];

  /// What [anna] sees of her money without the account [besides] and without
  /// the ledgers.
  Future<Json> numbers([String? besides]) async {
    final feed = (await anna.feed()).toJson()
      ..remove('rev')
      ..remove('shared');
    (feed['current']! as Json).update(
      'balances',
      (balances) => [
        for (final balance in balances! as List<Object?>)
          if ((balance! as Json)['accountId'] != besides) balance,
      ],
    );

    return feed;
  }

  /// What a device of [anna] knows, which reads only what is new.
  var known = <Object?, Json?>{};
  var knownRev = 0;

  /// The [column] of a row of [anna], which that device has got too.
  Future<Object?> toldOf(String entity, Object? id, String column) async {
    final batch = await anna.sync(knownRev);
    knownRev = batch.rev;
    for (final change in batch.changes) {
      known[change.id] = change.row;
    }
    final row = await anna.rowOf(entity, id);
    expect(row, contains(column));
    expect(known[id]![column], row[column], reason: 'no change says it');

    return row[column];
  }

  /// Whether the record of the transaction [id] was made of it.
  Future<Object?> isAuthor(Object? id) =>
      toldOf('transactions', id, 'is_record_author');

  setUp(() async {
    final (started, [a, b]) = await startMembers(['anna', 'boris']);
    (known, knownRev) = ({}, 0);
    (server, anna, boris) = (started, a, b);
    pair = await link(anna, boris);
  });

  test('S-24a: AC-66: both see what the other one has edited, and the balance by the '
      'new shares', () async {
    final id = (await anna.expense(pair, 10000, {
      'whatFor': 'Groceries',
      'shares': {'type': 'percent', 'own': 60},
    }))['expenseId'];
    expect(await balance(), 4000);
    server.clock.advance(const Duration(minutes: 5));

    await boris.send('editSharedExpense', {
      'expenseId': id,
      'amount': eur(12000),
      'shares': {'type': 'percent', 'own': 50},
    });

    expect(await balance(), 6000);
    expect(await expenseOf(anna, id), {
      'id': id,
      'pair_id': pair,
      'amount': 12000,
      'date': Member.today,
      'payer': 'me',
      'shares': {'type': 'percent', 'own': 50},
      'what_for': 'Groceries',
      'deleted': false,
      'is_other_currency': false,
    });
    expect(await expenseOf(boris, id), containsPair('payer', 'partner'));
    expect(await history(anna, id), [
      {
        'isOwn': true,
        'was': null,
        'became': {
          'amount': eur(10000),
          'date': Member.today,
          'payer': 'me',
          'shares': {'type': 'percent', 'own': 60},
          'whatFor': 'Groceries',
        },
      },
      {
        'isOwn': false,
        'was': {
          'amount': eur(10000),
          'shares': {'type': 'percent', 'own': 60},
        },
        'became': {
          'amount': eur(12000),
          'shares': {'type': 'percent', 'own': 50},
        },
      },
    ]);
    expect((await history(boris, id)).last, {
      'isOwn': true,
      'was': {
        'amount': eur(10000),
        'shares': {'type': 'percent', 'own': 40},
      },
      'became': {
        'amount': eur(12000),
        'shares': {'type': 'percent', 'own': 50},
      },
    });
    expect(
      (await boris.rowsOf('shared_history')).last['at'],
      server.clock.now().toIso8601String(),
    );
  });

  test(
    'S-23c: AC-42: a broken pair takes nothing new, and both read what there '
    'was',
    () async {
      final id = (await anna.expense(pair, 10000))['expenseId'];
      final settlement = (await boris.settlement(pair, 1000))['settlementId'];
      final before = [
        for (final member in [anna, boris])
          jsonEncode([
            await member.rowsOf('shared_expenses'),
            await member.rowsOf('settlements'),
            await member.rowsOf('shared_history'),
          ]),
      ];
      await boris.send('breakPair', {'pairId': pair});

      for (final member in [anna, boris]) {
        for (final (type, payload) in [
          ('recordSharedExpense', member.expenseOf(pair, 100)),
          (
            'recordSettlement',
            {...member.expenseOf(pair, 100)}..remove('shares'),
          ),
          ('editSharedExpense', {'expenseId': id, 'amount': eur(1)}),
          ('deleteSharedExpense', {'expenseId': id}),
          ('editSettlement', {'settlementId': settlement, 'amount': eur(1)}),
          ('deleteSettlement', {'settlementId': settlement}),
        ]) {
          expect(
            await member.command(type, payload),
            isError(422, 'pairBroken', isEmpty),
            reason: '${member.login} $type',
          );
        }
      }

      expect([
        for (final member in [anna, boris])
          jsonEncode([
            await member.rowsOf('shared_expenses'),
            await member.rowsOf('settlements'),
            await member.rowsOf('shared_history'),
          ]),
      ], before);
      expect(await balance(), 4000);
    },
  );

  test('S-24c: parts that are not the whole amount are refused, nothing '
      'is saved', () async {
    Json parts(int own, int partner) => {
      'shares': {'type': 'amounts', 'own': eur(own), 'partner': eur(partner)},
    };
    final mismatch = isError(422, 'sharesMismatch', isEmpty);
    final before = await server.dump();

    expect(
      await anna.command(
        'recordSharedExpense',
        anna.expenseOf(pair, 10000, parts(7000, 2000)),
      ),
      mismatch,
    );
    expect(await server.dump(), before);

    final id = (await anna.expense(
      pair,
      10000,
      parts(7000, 3000),
    ))['expenseId'];
    expect(await balance(), 3000);
    expect((await expenseOf(boris, id))['shares'], parts(3000, 7000)['shares']);

    // The parts were of the old amount.
    expect(
      await boris.command('editSharedExpense', {
        'expenseId': id,
        'amount': eur(12000),
      }),
      mismatch,
    );
    expect(await balance(), 3000);
    await boris.send('editSharedExpense', {
      'expenseId': id,
      'amount': eur(12000),
      ...parts(5000, 7000),
    });
    expect(await balance(), 5000);
  });

  test('S-24d: sent again after a lost answer it is saved once', () async {
    const command = '11111111-1111-4111-8111-111111111111';
    final payload = anna.expenseOf(pair, 10000, {'accountId': anna.account});

    final first = await anna.command(
      'recordSharedExpense',
      payload,
      id: command,
    );
    final again = await anna.command(
      'recordSharedExpense',
      payload,
      id: command,
    );

    expect(first.status, 200);
    expect(again.json, first.json);
    expect(await balance(), 5000);
    expect(await boris.rowsOf('shared_expenses'), hasLength(1));
    expect(await anna.rowsOf('transactions'), hasLength(1));

    // An edit that comes again does not undo what the other one did since.
    const edit = '22222222-2222-4222-8222-222222222222';
    final id = (first.json!['result']! as Json)['expenseId'];
    Future<Reply> send() => anna.command('editSharedExpense', {
      'expenseId': id,
      'amount': eur(12000),
    }, id: edit);
    await send();
    await boris.send('editSharedExpense', {
      'expenseId': id,
      'amount': eur(8000),
    });
    expect((await send()).status, 200);
    expect(await balance(), 4000);
  });

  test(
    'S-24e: AC-198: both see what it was for, and it can be empty',
    () async {
      final id = (await anna.expense(pair, 10000, {
        'whatFor': 'Groceries',
      }))['expenseId'];

      await boris.send('editSharedExpense', {
        'expenseId': id,
        'whatFor': 'Dinner',
      });

      for (final member in [anna, boris]) {
        expect((await expenseOf(member, id))['what_for'], 'Dinner');
        expect((await history(member, id)).last, {
          'isOwn': member == boris,
          'was': {'whatFor': 'Groceries'},
          'became': {'whatFor': 'Dinner'},
        });
      }
      expect(await balance(), 5000);

      await anna.send('editSharedExpense', {'expenseId': id, 'whatFor': ' '});

      expect((await expenseOf(boris, id))['what_for'], isNull);
      expect((await history(boris, id)).last, {
        'isOwn': false,
        'was': {'whatFor': 'Dinner'},
        'became': {'whatFor': null},
      });
      expect(await balance(), 5000);

      final blank = await anna.expense(pair, 10000, {'whatFor': ' '});
      final row = await expenseOf(boris, blank['expenseId']);
      expect(row['what_for'], isNull);
    },
  );

  group('S-25a: AC-109: with the module off', () {
    test('the other one goes on, and all of it is there after', () async {
      await anna.expense(pair, 10000, {'accountId': anna.account});
      await anna.turn(isOn: false);

      final id = (await boris.expense(pair, 6000))['expenseId'];
      expect(await anna.balance(pair), isNull);
      expect(await boris.balance(pair), -2000);
      expect(
        await anna.command(
          'recordSettlement',
          {...anna.expenseOf(pair, 100)}..remove('shares'),
        ),
        isError(422, 'moduleDisabled', {'module': 'sharedExpenses'}),
      );

      await anna.turn(isOn: true);

      expect((await expenseOf(anna, id))['amount'], 6000);
      expect(await balance(), 2000);
    });

    test('an own transaction stays shared, its record follows it', () async {
      final result = await anna.expense(pair, 10000, {
        'accountId': anna.account,
      });
      await boris.expense(pair, 6000);
      expect(await anna.spent(), 8000);
      final canSpend = await anna.canSpend();
      await anna.turn(isOn: false);

      // What only the ledger knows is hidden, half of the own purchase is not
      // spent anyway.
      expect(await anna.spent(), 5000);
      expect(await anna.canSpend(), canSpend);
      final refused = isError(422, 'moduleDisabled', {
        'module': 'sharedExpenses',
      });
      final id = result['transactionId'];
      final purpose = _shared(result['expenseId']);
      expect(
        await anna.command('unassign', {
          'transactionId': id,
          'assignment': purpose,
        }),
        refused,
      );
      expect(
        await anna.command('assign', {
          'transactionId': id,
          'assignment': _outside,
        }),
        refused,
      );

      await anna.send('editTransaction', {
        'transactionId': id,
        'amount': eur(-8000),
      });
      expect((await expenseOf(boris, result['expenseId']))['amount'], 8000);
      await anna.turn(isOn: true);
      expect(await balance(), 1000);
    });
  });

  group('a ledger in the second currency of one', () {
    late Member chris;
    late String ledger;

    setUp(() async {
      chris = Member(server, 'chris', currency: 'CZK');
      await chris.start();
      await anna.send('updateSettings', {
        'secondCurrency': 'CZK',
        'thresholds': {'primary': eur(10000), 'second': czk(15000)},
        'module': {'name': 'secondCurrency', 'isOn': true},
      });
      ledger = await link(anna, chris, currency: 'CZK');
    });

    /// In the currency of the ledger, above zero [chris] owes.
    Future<int> owed() async {
      final [own, other] = [
        for (final member in [anna, chris])
          (await member.feed()).shared
              .singleWhere((view) => view.pairId == ledger)
              .balance,
      ];
      expect(own.currency.code, 'CZK');
      expect(other, Money(-own.minor, own.currency));

      return own.minor;
    }

    /// [chris] owes 70.
    Future<String> owing() async =>
        (await anna.expense(ledger, 14000, {
              'amount': czk(14000),
            }))['expenseId']!
            as String;

    Future<String> inPurse(String purse, int amount) async {
      server.clock.advance(const Duration(seconds: 1));

      return (await anna.send('recordTransaction', {
            'accountId': purse,
            'amount': czk(amount),
            'occurredAt': server.clock.now().toIso8601String(),
            'intent': 'review',
          }))['transactionId']!
          as String;
    }

    test('a possible duplicate stays in the currency of its ledger', () async {
      final purse = await anna.addAccount(role: 'second');
      await anna.send('saveNotificationSource', {
        'package': 'com.example.bank',
        'appLabel': 'Bank',
        'accountId': purse,
        'silenceDays': 3,
        'warningHidden': false,
      });
      server.clock.advance(const Duration(seconds: 1));
      await anna.send('recordNotification', {
        'sourceRef': server.random.uuid(),
        'notificationKey': 'a' * 64,
        'package': 'com.example.bank',
        'postedAt': server.clock.now().toIso8601String(),
        'parsed': {
          'amount': czk(-14000),
          'isHold': false,
          'balanceKind': 'available',
        },
      });
      final later = (await anna.expense(ledger, 14000, {
        'amount': czk(14000),
        'accountId': purse,
      }))['transactionId'];
      expect(
        await anna.rowsOf('review_items'),
        contains(
          allOf(
            containsPair('transaction_id', later),
            containsPair('kind', 'duplicate'),
            containsPair('status', 'waiting'),
          ),
        ),
      );
      final before = await server.dump();

      expect(
        await anna.command('editTransaction', {
          'transactionId': later,
          'accountId': anna.account,
          'amount': eur(-14000),
        }),
        isError(422, 'invalidPayload', {'field': 'payload.accountId'}),
      );
      expect(await server.dump(), before);
      expect(await owed(), 7000);
    });

    test('S-24f: AC-205: counts for the one whose primary one it is', () async {
      final purse = await anna.addAccount(role: 'second');
      final before = await numbers(purse);
      Future<int> inIt() async => (await anna.feed()).current.balances
          .singleWhere((balance) => balance.accountId == purse)
          .available
          .minor;

      await anna.expense(ledger, 20000, {
        'amount': czk(20000),
        'accountId': purse,
      });
      expect(await inIt(), 80000);
      expect(await numbers(purse), before);
      expect(await chris.spent(), 10000);
      expect(await owed(), 10000);

      final canSpend = await chris.canSpend();
      await chris.expense(ledger, 6000, {'accountId': chris.account});
      expect(await chris.canSpend(), canSpend - 6000);
      expect(await chris.spent(), 13000);
      expect(await numbers(purse), before);
      expect(await owed(), 7000);

      final settlement = (await chris.settlement(ledger, 7000, {
        'accountId': chris.account,
      }))['settlementId'];
      expect(await owed(), 0);
      expect(await chris.spent(), 13000);

      // The money has come to her account in this currency.
      final inflow = await inPurse(purse, 7000);
      await anna.assign(inflow, _settled(settlement));
      expect(await anna.assignmentOf(inflow), _settled(settlement));
      expect(await numbers(purse), before);
      expect(await owed(), 0);

      // The other ledger is in the primary one, and nothing is added up.
      await anna.expense(pair, 6000);
      expect(await owed(), 0);
      expect(await balance(), 3000);
    });

    test('S-24g: AC-205: the mark of another currency changes no number of '
        'it', () async {
      final before = await numbers();
      final result = await anna.expense(ledger, 14000, {
        'amount': czk(14000),
        'isOtherCurrency': true,
      });

      for (final isOther in [true, false]) {
        await anna.send('editSharedExpense', {
          'expenseId': result['expenseId'],
          'isOtherCurrency': isOther,
        });
        expect(
          (await expenseOf(anna, result['expenseId']))['is_other_currency'],
          isOther,
        );
        expect(await numbers(), before);
        expect(await chris.spent(), 7000);
        expect(await owed(), 7000);
      }
    });

    test('S-24f: the threshold is that of the account', () async {
      final purse = await anna.addAccount(role: 'second');
      final [small, large] = [
        for (final amount in [14900, 15000])
          await anna.expense(ledger, amount, {
            'amount': czk(amount),
            'accountId': purse,
          }),
      ];

      for (final (result, member) in [(small, anna), (large, chris)]) {
        await member.send('deleteSharedExpense', {
          'expenseId': result['expenseId'],
        });
      }

      for (final (result, isLarge) in [(small, false), (large, true)]) {
        final id = result['transactionId']! as String;
        expect(await anna.assignmentOf(id), isNull);
        expect(await anna.isWaiting(id), isLarge);
      }
    });

    test('S-24f: takes nothing in another currency', () async {
      final purse = await anna.addAccount(role: 'second');
      final given = await owing();
      final common = (await anna.expense(pair, 500))['expenseId'];
      final own = await anna.transaction(-500);
      final other = await inPurse(purse, -500);
      final before = await server.dump();

      for (final (type, payload, field) in [
        ('recordSharedExpense', anna.expenseOf(ledger, 500), 'amount'),
        (
          'recordSharedExpense',
          anna.expenseOf(ledger, 500, {
            'amount': czk(500),
            'accountId': anna.account,
          }),
          'accountId',
        ),
        (
          'recordSharedExpense',
          anna.expenseOf(ledger, 500, {
            'amount': czk(500),
            'transactionId': own,
          }),
          'transactionId',
        ),
        (
          'recordSharedExpense',
          anna.expenseOf(pair, 500, {'transactionId': other}),
          'transactionId',
        ),
        (
          'recordSharedExpense',
          anna.expenseOf(pair, 500, {'accountId': purse}),
          'accountId',
        ),
        (
          'recordSettlement',
          {...anna.expenseOf(ledger, 500)}..remove('shares'),
          'amount',
        ),
        ('editSharedExpense', {'expenseId': given, 'amount': eur(1)}, 'amount'),
        (
          'assign',
          {'transactionId': own, 'assignment': _shared(given)},
          'assignment',
        ),
        (
          'assign',
          {'transactionId': other, 'assignment': _shared(common)},
          'assignment',
        ),
      ]) {
        expect(
          await anna.command(type, payload),
          isError(422, 'invalidPayload', {'field': 'payload.$field'}),
          reason: '$type $payload',
        );
        expect(await server.dump(), before, reason: '$type $payload');
      }
    });

    group('S-25c: AC-206: while that module is off', () {
      late Json before;
      late String given;

      setUp(() async {
        await anna.expense(pair, 6000);
        before = await numbers();
        given = await owing();
        await anna.turn(isOn: false, module: Module.secondCurrency);
      });

      test('nothing of it is told, and no number is another one', () async {
        expect((await anna.feed()).shared.map((view) => view.pairId), [pair]);
        expect(await numbers(), before);
        expect(await chris.balance(ledger), -7000);

        // The ledger from before is as it was.
        expect(await balance(), 3000);
        expect(
          await anna.rowsOf('pairs'),
          contains(
            allOf(containsPair('id', pair), containsPair('currency', 'EUR')),
          ),
        );

        final id = (await chris.expense(ledger, 6000))['expenseId'];
        await chris.send('deleteSharedExpense', {'expenseId': given});
        expect((await anna.feed()).shared.map((view) => view.pairId), [pair]);
        await anna.turn(isOn: true, module: Module.secondCurrency);

        expect(await owed(), -3000);
        expect((await expenseOf(anna, id))['amount'], 6000);
        expect(await expenseOf(anna, given), containsPair('deleted', true));
        expect(await numbers(), before);
      });

      test('its commands are refused', () async {
        final settlement = (await chris.settlement(
          ledger,
          1000,
        ))['settlementId'];
        final own = await anna.transaction(-500);
        final dump = await server.dump();

        for (final (type, payload) in [
          ('setDefaultShares', {'pairId': ledger, 'shares': equalShares}),
          (
            'recordSharedExpense',
            anna.expenseOf(ledger, 1, {'amount': czk(1)}),
          ),
          (
            'recordSettlement',
            {
              ...anna.expenseOf(ledger, 1, {'amount': czk(1)}),
            }..remove('shares'),
          ),
          ('editSharedExpense', {'expenseId': given, 'amount': czk(1)}),
          ('deleteSharedExpense', {'expenseId': given}),
          ('editSettlement', {'settlementId': settlement, 'amount': czk(1)}),
          ('deleteSettlement', {'settlementId': settlement}),
          ('assign', {'transactionId': own, 'assignment': _shared(given)}),
        ]) {
          expect(
            await anna.command(type, payload),
            isError(422, 'moduleDisabled', {'module': 'secondCurrency'}),
            reason: type,
          );
        }
        expect(await server.dump(), dump);

        // That of the other ledger is not.
        await anna.expense(pair, 100);
      });

      test('the link can be broken', () async {
        await anna.send('breakPair', {'pairId': ledger});

        expect(
          await chris.rowsOf('pairs'),
          contains(
            allOf(
              containsPair('id', ledger),
              containsPair('status', 'broken'),
              containsPair('currency', 'CZK'),
            ),
          ),
        );
        expect(await chris.balance(ledger), -7000);
      });
    });

    test('S-25c: a transaction keeps what it was for while the module is off, '
        'and the other one can delete its record', () async {
      final purse = await anna.addAccount(role: 'second');
      final result = await anna.expense(ledger, 20000, {
        'amount': czk(20000),
        'accountId': purse,
      });
      final id = result['transactionId']! as String;
      await anna.turn(isOn: false, module: Module.secondCurrency);
      expect(await anna.assignmentOf(id), _shared(result['expenseId']));

      expect(
        await anna.command('unassign', {
          'transactionId': id,
          'assignment': _shared(result['expenseId']),
        }),
        isError(422, 'moduleDisabled', {'module': 'secondCurrency'}),
      );

      await chris.send('deleteSharedExpense', {
        'expenseId': result['expenseId'],
      });
      await anna.turn(isOn: true, module: Module.secondCurrency);
      expect(await anna.assignmentOf(id), isNull);
      expect(await anna.isWaiting(id), isTrue);
    });

    test('S-25c, S-25d: AC-206: the second currency is fixed until the link is '
        'broken, and the ledger stays in the old one', () async {
      await owing();
      final before = await numbers();
      final toUsd = {
        'secondCurrency': 'USD',
        'thresholds': {
          'primary': eur(10000),
          'second': {'minor': 15000, 'currency': 'USD'},
        },
      };
      Matcher invalid(String field) =>
          isError(422, 'invalidPayload', {'field': 'payload.$field'});

      expect(
        await anna.command('updateSettings', toUsd),
        invalid('secondCurrency'),
      );
      await chris.send('breakPair', {'pairId': ledger});
      await anna.send('updateSettings', toUsd);

      for (final isOn in [true, false]) {
        await anna.turn(isOn: isOn, module: Module.secondCurrency);

        expect(await owed(), 7000, reason: '$isOn');
        expect(await numbers(), before, reason: '$isOn');
        expect(await anna.rowsOf('shared_expenses'), hasLength(1));
        final export = await server.request(
          'GET',
          '/v1/export',
          token: anna.token,
        );
        expect(export.status, 200);
        expect(
          export.json!['pairs'],
          contains(
            allOf(containsPair('id', ledger), containsPair('currency', 'CZK')),
          ),
        );
        expect(
          await anna.command(
            'recordSharedExpense',
            anna.expenseOf(ledger, 1, {'amount': czk(1)}),
          ),
          isError(422, 'pairBroken', isEmpty),
        );
      }

      expect(
        await anna.command('updateSettings', {
          'primaryCurrency': 'JPY',
          'thresholds': {
            'primary': {'minor': 1, 'currency': 'JPY'},
          },
        }),
        invalid('primaryCurrency'),
      );

      // It is in the second currency again, and that is hidden.
      await anna.turn(isOn: true, module: Module.secondCurrency);
      await anna.send('updateSettings', {
        'secondCurrency': 'CZK',
        'thresholds': {'primary': eur(10000), 'second': czk(15000)},
      });
      expect(await owed(), 7000);
      await anna.turn(isOn: false, module: Module.secondCurrency);
      expect(await anna.balance(ledger), isNull);
      expect(await numbers(), before);
    });
  });

  group('S-24g: AC-205: paid from an account in another currency', () {
    const marked = {'isOtherCurrency': true};

    /// The type of the record [result], for the commands and for the replica.
    (String, String, Object?) kindOf(Json result) =>
        switch (result['expenseId']) {
          null => ('Settlement', 'settlements', result['settlementId']),
          final id => ('SharedExpense', 'shared_expenses', id),
        };

    Future<Object?> isMarked(Json result) {
      final (_, entity, id) = kindOf(result);

      return toldOf(entity, id, 'is_other_currency');
    }

    Future<Reply> edit(Json result, Json changes) {
      final (type, _, id) = kindOf(result);

      return anna.command('edit$type', {
        type == 'Settlement' ? 'settlementId' : 'expenseId': id,
        ...changes,
      });
    }

    Future<void> mark(Json result, {bool isOther = true}) async {
      final reply = await edit(result, {'isOtherCurrency': isOther});
      expect(reply.status, 200, reason: '${reply.json}');
    }

    /// The links of [anna], of which only she knows.
    Future<List<List<Object?>>> links() => server.rows(
      'SELECT transaction_id::text, amount, is_author, is_other_currency '
      'FROM shared_links l JOIN users u ON u.id = l.user_id '
      "WHERE u.login = 'anna'",
    );

    /// An outflow of [anna] on an account that is archived since.
    Future<String> archived(int amount) async {
      final cash = await anna.addAccount();
      server.clock.advance(const Duration(seconds: 1));
      final id = (await anna.send('recordTransaction', {
        'accountId': cash,
        'amount': eur(-amount),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
      }))['transactionId'];
      await anna.send('archiveAccount', {
        'accountId': cash,
        'balanceConfirmed': true,
      });

      return id! as String;
    }

    test('counts in the ledger and not in the own spending', () async {
      final before = await numbers();

      final expense = await anna.expense(pair, 10000, marked);
      expect(await numbers(), before);
      expect(await boris.spent(), 5000);
      expect(await balance(), 5000);

      final settlement = await anna.settlement(pair, 5000, {
        'payer': 'partner',
        ...marked,
      });
      expect(await numbers(), before);
      expect(await boris.spent(), 0);
      expect(await balance(), 0);

      for (final result in [expense, settlement]) {
        expect(await isMarked(result), isTrue);
        final (_, entity, _) = kindOf(result);

        for (final member in [anna, boris]) {
          final export = await server.request(
            'GET',
            '/v1/export',
            token: member.token,
          );
          final name = entity == 'settlements' ? entity : 'sharedExpenses';
          expect(export.json![name], [
            containsPair('is_other_currency', member == anna),
          ], reason: '${member.login} $name');
        }
      }
    });

    test('without the mark it is cash, as before', () async {
      final expense = await anna.expense(pair, 10000);
      expect(await anna.spent(), -5000);
      expect(await isMarked(expense), isFalse);

      await anna.settlement(pair, 5000, {
        'payer': 'partner',
        'isOtherCurrency': false,
      });
      expect(await anna.spent(), 0);
      expect(await balance(), 0);
      expect(await links(), isEmpty);
    });

    for (final (name, record, amount) in [
      ('an own expense', () => anna.expense(pair, 10000), 12000),
      (
        'an expense that the other one has made',
        () => boris.expense(pair, 10000, {'payer': 'partner'}),
        12000,
      ),
      ('an own settlement', () => anna.settlement(pair, 5000), 6000),
      (
        'a settlement that the other one has made',
        () => boris.settlement(pair, 5000),
        6000,
      ),
    ]) {
      test('can be said of $name later, and taken back', () async {
        final result = await record();
        final (_, _, id) = kindOf(result);
        final spent = await anna.spent();
        expect(spent, isNot(0));
        expect(await isMarked(result), isFalse);
        final told = await history(anna, id);

        await mark(result);
        await mark(result);
        expect(await anna.spent(), 0);
        expect(await isMarked(result), isTrue);
        expect(await links(), [
          [null, 0, false, true],
        ]);
        expect(await history(anna, id), told);

        // An edit without the field leaves it, as that of v1.0.0.
        expect((await edit(result, {'amount': eur(amount)})).status, 200);
        expect(await anna.spent(), 0);
        expect(await isMarked(result), isTrue);

        await mark(result, isOther: false);
        expect(await anna.spent(), spent * 6 ~/ 5);
        expect(await isMarked(result), isFalse);
        expect(await links(), isEmpty);
        expect(await history(anna, id), hasLength(told.length + 1));
      });
    }

    test('the other one says to have paid it: the own part counts', () async {
      final result = await anna.expense(pair, 10000, marked);
      expect(await isMarked(result), isTrue);

      await boris.send('editSharedExpense', {
        'expenseId': result['expenseId'],
        'payer': 'me',
      });

      expect(await anna.spent(), 5000);
      expect(await isMarked(result), isFalse);
      expect(await balance(), -5000);
    });

    test('is refused where the money is known or is that of the other '
        'one', () async {
      final bought = await boris.expense(pair, 10000);
      final own = await anna.expense(pair, 10000);
      final linked = await anna.expense(pair, 500, {'accountId': anna.account});
      final given = await anna.settlement(pair, 500, {
        'accountId': anna.account,
      });
      final id = await anna.transaction(-500);
      final before = await server.dump();

      for (final (what, send) in [
        for (final own in [
          {'accountId': anna.account},
          {'transactionId': id},
        ]) ...[
          (
            'an expense with $own',
            () => anna.command(
              'recordSharedExpense',
              anna.expenseOf(pair, 500, {...own, ...marked}),
            ),
          ),
          (
            'a settlement with $own',
            () => anna.command(
              'recordSettlement',
              {
                ...anna.expenseOf(pair, 500, {...own, ...marked}),
              }..remove('shares'),
            ),
          ),
        ],
        (
          'a new expense of the other one',
          () => anna.command(
            'recordSharedExpense',
            anna.expenseOf(pair, 500, {'payer': 'partner', ...marked}),
          ),
        ),
        ('one of the other one', () => edit(bought, marked)),
        (
          'one that is of the other one now',
          () => edit(own, {'payer': 'partner', ...marked}),
        ),
        ('an expense with a transaction', () => edit(linked, marked)),
        ('a settlement with a transaction', () => edit(given, marked)),
      ]) {
        expect(
          await send(),
          isError(422, 'invalidPayload', {'field': 'payload.isOtherCurrency'}),
          reason: what,
        );
        expect(await server.dump(), before, reason: what);
      }

      for (final result in [bought, linked, given]) {
        await mark(result, isOther: false);
      }
      await edit(bought, {'payer': 'me', ...marked});
      expect(await isMarked(bought), isTrue);
    });

    for (final isTakenOff in [true, false]) {
      test(
        'a transaction takes ${isTakenOff ? 'no mark' : 'the mark'} off, and '
        'the record does not follow it',
        () async {
          final result = await anna.expense(pair, 10000, marked);
          expect(await isMarked(result), isTrue);
          if (isTakenOff) await mark(result, isOther: false);
          final id = await anna.transaction(-9000);

          await anna.assign(id, _shared(result['expenseId']));
          expect(await isMarked(result), isFalse);
          expect(await isAuthor(id), isFalse);
          expect(await links(), [
            [id, 9000, false, false],
          ]);
          final told = await history(boris, result['expenseId']);

          await anna.send('editTransaction', {
            'transactionId': id,
            'amount': eur(-8000),
            'date': '2026-12-22',
          });
          expect(await expenseOf(boris, result['expenseId']), {
            ...await expenseOf(boris, result['expenseId']),
            'amount': 10000,
            'date': Member.today,
            'deleted': false,
          });
          expect(await history(boris, result['expenseId']), told);

          await anna.send('deleteTransaction', {'transactionId': id});
          expect(await isMarked(result), isFalse);
          expect(await anna.spent(), -5000);
          expect(await balance(), 5000);
        },
      );
    }

    for (final changes in [const <String, Object?>{}, marked]) {
      test('a transaction of an archived account is refused for a record '
          '${changes.isEmpty ? 'without' : 'with'} the mark', () async {
        final id = await archived(10000);
        final result = await anna.expense(pair, 10000, changes);
        final before = await server.dump();

        expect(
          await anna.command('assign', {
            'transactionId': id,
            'assignment': _shared(result['expenseId']),
          }),
          isError(422, 'invalidPayload', {'field': 'payload.transactionId'}),
        );
        expect(await server.dump(), before);
      });
    }

    test('a record that was of a transaction stays that of it', () async {
      final first = await anna.notified(-20000);
      final result = await anna.expense(pair, 20000, {
        'accountId': anna.account,
      });
      final later = result['transactionId'];
      await anna.assign(first, _outside);
      final item = (await anna.rowsOf('review_items')).singleWhere(
        (item) => item['kind'] == 'duplicate' && item['status'] == 'waiting',
      );
      // The server of v1.0.0 links one and leaves the mark.
      Future<void> leaveMark() => server.rows(
        'UPDATE shared_links SET is_other_currency = true '
        'WHERE transaction_id IS NOT NULL',
      );
      await leaveMark();
      expect(await isMarked(result), isFalse);

      await anna.send('resolveDuplicate', {
        'reviewItemId': item['id'],
        'decision': 'merge',
      });
      expect(await isMarked(result), isFalse);
      expect(await anna.spent(), -10000);

      for (final isOther in [true, false, true]) {
        await mark(result, isOther: isOther);
        expect(await isMarked(result), isOther);
        expect(await anna.spent(), isOther ? 0 : -10000);
        expect(await links(), [
          [null, 20000, true, isOther],
        ]);
      }

      await anna.send('unmerge', {'transactionId': later});
      expect(await isMarked(result), isFalse);
      expect(await isAuthor(later), isTrue);
      expect(await anna.spent(), 10000);
    });
  });

  test('S-27c: AC-68: after the deletion of an account the other one reads the '
      'ledger by a deleted account', () async {
    final expense = await anna.expense(pair, 10000, {
      'accountId': anna.account,
      'whatFor': 'Groceries',
    });
    await boris.settlement(pair, 1000, {'accountId': boris.account});
    final before = await boris.sync();

    expect((await server.deleteMe(anna.token, Member.password)).status, 204);

    expect((await server.login('anna', Member.password)).status, 401);
    expect(
      await server.dump(),
      isNot(anyOf(contains('anna'), contains(anna.account))),
    );
    // Nothing but the pair is new.
    final [change] = (await boris.sync(before.rev)).changes;
    expect(change.row, containsPair('partner', null));
    expect(change.row, containsPair('status', 'broken'));
    expect(
      await expenseOf(boris, expense['expenseId']),
      containsPair('what_for', 'Groceries'),
    );
    expect(
      (await history(boris, expense['expenseId'])).single['isOwn'],
      isFalse,
    );
    expect(await boris.balance(pair), -4000);
    expect(await boris.spent(), 5000);
    expect(
      await boris.command('deleteSharedExpense', {
        'expenseId': expense['expenseId'],
      }),
      isError(422, 'pairBroken', isEmpty),
    );

    // Nobody is left for the ledger.
    expect((await server.deleteMe(boris.token, Member.password)).status, 204);
    for (final table in [
      'pairs',
      'shared_expenses',
      'settlements',
      'shared_history',
      'shared_links',
    ]) {
      expect(await server.rows('SELECT 1 FROM $table'), isEmpty, reason: table);
    }
  });

  group('the own part is counted once', () {
    test('of what the user has paid', () async {
      final canSpend = await anna.canSpend();

      await anna.expense(pair, 6000, {'accountId': anna.account});

      expect(await anna.spent(), 3000);
      expect(await boris.spent(), 3000);
      // It is what is on the accounts: nobody owes money in it.
      expect(await anna.canSpend(), canSpend - 6000);
      expect(await boris.canSpend(), canSpend);
      expect(await balance(), 3000);
    });

    test('of a transaction that was in the review', () async {
      final id = await anna.transaction(-20000, intent: 'review');
      expect(await anna.spent(), 20000);

      final result = await anna.expense(pair, 20000, {
        'transactionId': id,
        'expectStatus': 'waiting',
      });

      expect(result['transactionId'], id);
      expect(await anna.assignmentOf(id), _shared(result['expenseId']));
      expect(await anna.isWaiting(id), isFalse);
      expect(await anna.spent(), 10000);
      expect(
        await anna.command(
          'recordSharedExpense',
          anna.expenseOf(pair, 20000, {
            'transactionId': id,
            'expectStatus': 'waiting',
          }),
        ),
        isError(422, 'alreadyReviewed'),
      );
    });

    test('and a settlement is neither spent nor an income', () async {
      await anna.expense(pair, 6000, {'accountId': anna.account});
      await boris.settlement(pair, 3000, {'accountId': boris.account});
      expect(await balance(), 0);
      expect(await boris.spent(), 3000);

      final settlement = (await anna.rowsOf('settlements')).single;
      expect(settlement, containsPair('payer', 'partner'));
      final inflow = await anna.transaction(3000, intent: 'review');
      // Until it is said what it was, the money of the other one is in the
      // balance twice.
      expect(await anna.spent(), 3000);
      await anna.assign(inflow, _settled(settlement['id']));

      expect(await anna.spent(), 3000);
      expect(await balance(), 0);
      expect(await anna.isWaiting(inflow), isFalse);
      expect(await boris.rowsOf('settlements'), hasLength(1));
    });

    test('a settlement above the debt turns it round', () async {
      await boris.expense(pair, 6000);
      await anna.settlement(pair, 5000, {'accountId': anna.account});

      expect(await balance(), 2000);
      expect(await anna.spent(), 3000);
    });

    test('a closed period and its numbers stay as they are', () async {
      final small = await anna.expense(pair, 6000, {'accountId': anna.account});
      final large = await anna.expense(pair, 20000, {
        'accountId': anna.account,
      });
      for (final date in ['2027-01-15', '2027-02-15']) {
        server.clock.advance(
          DateTime.parse('${date}T12:00:00Z').difference(server.clock.now()),
        );
        await anna.send('confirmPayout', {
          'expectedDate': date,
          'actualDate': date,
          'amount': eur(200000),
          'closingMarks': <Object?>[],
        });
      }
      server.clock.advance(const Duration(days: 3));
      // What is stored of the periods, and the feed without what is told of the
      // ledger, of the review and of the past.
      Future<Object> stored() async {
        final feed = (await anna.feed(on: '2027-02-18')).toJson()
          ..remove('rev')
          ..remove('shared');
        final hints = feed.remove('hints')! as Json;
        (feed['current']! as Json).remove('reviewCount');

        return [
          feed,
          hints['line'],
          for (final table in ['periods', 'payouts', 'reserve_entries'])
            await server.rows('SELECT to_jsonb(t) FROM $table t ORDER BY id'),
        ];
      }

      Future<int> hint() async =>
          (await anna.feed(on: '2027-02-18')).hints.everyday.amount!.minor;
      final before = await stored();
      expect(await hint(), 0);

      // Bought in the closed period, told now.
      final late = (await boris.expense(pair, 8000, {
        'date': '2027-01-20',
      }))['expenseId'];
      expect(await stored(), before);
      // The average of the closed periods is that of the moment.
      expect(await hint(), 4000);
      await boris.send('editSharedExpense', {
        'expenseId': late,
        'amount': eur(9000),
      });
      expect(await stored(), before);
      expect(await hint(), 4500);

      // In the open one it counts, and moved back it does not.
      for (final (date, spent) in [('2027-02-16', 4500), ('2027-02-14', 0)]) {
        await boris.send('editSharedExpense', {
          'expenseId': late,
          'date': date,
        });
        final now = (await anna.feed(on: '2027-02-18')).current;
        expect(now.everydaySpent!.minor, spent);
      }
      await boris.send('deleteSharedExpense', {'expenseId': late});
      expect(await stored(), before);

      // Those of the user.
      for (final result in [small, large]) {
        await boris.send('editSharedExpense', {
          'expenseId': result['expenseId'],
          'amount': eur(9000),
        });
        expect(await stored(), before);
        await boris.send('deleteSharedExpense', {
          'expenseId': result['expenseId'],
        });
        expect(await stored(), before);
      }
      expect(await anna.isWaiting(large['transactionId']! as String), isTrue);
    });

    test('on a savings account it is nothing of the everyday money', () async {
      final box = await anna.addAccount(type: 'savings');
      await anna.expense(pair, 6000, {'accountId': box});

      expect(await anna.spent(), 0);
      expect(await balance(), 3000);
    });
  });

  group('a deleted record', () {
    for (final (who, by) in [
      ('by the user', () => anna),
      ('by the other one', () => boris),
    ]) {
      for (final (amount, isLarge) in [(6000, false), (20000, true)]) {
        test('$who gives its transaction of $amount back', () async {
          final result = await anna.expense(pair, amount, {
            'accountId': anna.account,
          });
          final id = result['transactionId']! as String;
          expect(await anna.spent(), amount ~/ 2);

          await by().send('deleteSharedExpense', {
            'expenseId': result['expenseId'],
          });

          expect(await anna.spent(), amount);
          expect(await anna.assignmentOf(id), isNull);
          expect(await anna.isWaiting(id), isLarge);
          expect(
            await expenseOf(boris, result['expenseId']),
            containsPair('deleted', true),
          );
          expect((await history(boris, result['expenseId'])).last, {
            'isOwn': by() == boris,
            'was': {'deleted': false},
            'became': {'deleted': true},
          });
          expect(await anna.balance(pair), isNull);

          // Another device was first.
          await by().send('deleteSharedExpense', {
            'expenseId': result['expenseId'],
          });
          expect(await history(boris, result['expenseId']), hasLength(2));
          // It cannot be edited any more.
          expect(
            await anna.command('editSharedExpense', {
              'expenseId': result['expenseId'],
              'amount': eur(1),
            }),
            isError(422, 'notFound'),
          );
        });
      }
    }

    test('of an unknown expense leaves only what is unknown now', () async {
      server.clock.advance(const Duration(minutes: 10));
      await anna.send('recordBalance', {
        'accountId': anna.account,
        'amount': eur(70000),
        'kind': 'available',
        'at': server.clock.now().toIso8601String(),
      });
      final unknown =
          (await anna.rowsOf('transactions')).single['id']! as String;
      final result = await anna.expense(pair, 30000, {
        'transactionId': unknown,
      });
      // Before the balance, but entered after it.
      await anna.send('recordTransaction', {
        'accountId': anna.account,
        'amount': eur(-10000),
        'occurredAt': server.clock
            .now()
            .subtract(const Duration(minutes: 5))
            .toIso8601String(),
        'intent': 'everyday',
      });
      // What was said about the ledger stays, so 100 came from somewhere.
      expect((await anna.feed()).current.reviewCount, 1);
      expect(await anna.spent(), 25000 - 10000);

      await boris.send('deleteSharedExpense', {
        'expenseId': result['expenseId'],
      });

      expect((await anna.rowOf('transactions', unknown))['remaining'], -20000);
      expect(await anna.isWaiting(unknown), isTrue);
      expect((await anna.feed()).current.reviewCount, 1);
      expect(await anna.spent(), 30000);
    });

    test('wakes the other one, who waits with a sync', () async {
      final result = await anna.expense(pair, 20000, {
        'accountId': anna.account,
      });
      final since = (await anna.sync()).rev;
      final waiting = server.sync(
        anna.token,
        since: since,
        wait: 20,
        feedFor: Member.today,
      );

      await boris.send('deleteSharedExpense', {
        'expenseId': result['expenseId'],
      });

      final batch = SyncBatch.fromJson((await waiting).json);
      expect(
        [for (final change in batch.changes) change.entity],
        containsAll([
          'shared_expenses',
          'shared_history',
          'transactions',
          'review_items',
        ]),
      );
    });

    test('leaves its transaction in the review at once', () async {
      final result = await anna.expense(pair, 20000, {
        'accountId': anna.account,
      });
      await anna.send('deleteSharedExpense', {
        'expenseId': result['expenseId'],
      });
      final id = result['transactionId']! as String;

      // Sent before any sync.
      await anna.send('assign', {
        'transactionId': id,
        'assignment': _outside,
        'expectStatus': 'waiting',
      });
      expect(await anna.assignmentOf(id), _outside);
    });

    test('a deleted settlement waits as an income or an expense', () async {
      await anna.expense(pair, 60000);
      final result = await boris.settlement(pair, 30000, {
        'accountId': boris.account,
      });
      final id = result['transactionId']! as String;
      final inflow = await anna.transaction(30000);
      await anna.assign(inflow, _settled(result['settlementId']));

      await anna.send('deleteSettlement', {
        'settlementId': result['settlementId'],
      });

      expect(await balance(), 30000);
      for (final (member, t) in [(anna, inflow), (boris, id)]) {
        expect(await member.assignmentOf(t), isNull, reason: member.login);
        expect(await member.isWaiting(t), isTrue, reason: member.login);
      }
    });

    test('that was paid the other way round has no transaction', () async {
      final result = await anna.expense(pair, 6000, {
        'accountId': anna.account,
      });
      await boris.send('editSharedExpense', {
        'expenseId': result['expenseId'],
        'payer': 'me',
      });

      expect(
        await anna.assignmentOf(result['transactionId']! as String),
        isNull,
      );
      // The own part of what the other one has paid, and the 60.
      expect(await anna.spent(), 9000);
      expect(await balance(), -3000);
    });
  });

  group('a transaction of a record', () {
    late String transaction;
    late Object? record;

    Future<void> buy([int amount = 20000, Json changes = const {}]) async {
      final result = await anna.expense(pair, amount, {
        'accountId': anna.account,
        ...changes,
      });
      transaction = result['transactionId']! as String;
      record = result['expenseId'];
    }

    Future<bool> isDeleted() async =>
        (await expenseOf(boris, record))['deleted']! as bool;

    test('corrected, takes its record along', () async {
      await buy();
      await anna.send('editTransaction', {
        'transactionId': transaction,
        'amount': eur(-8000),
        'date': '2026-12-22',
      });

      expect(await expenseOf(boris, record), {
        ...await expenseOf(boris, record),
        'amount': 8000,
        'date': '2026-12-22',
      });
      expect((await history(boris, record)).last['became'], {
        'amount': eur(8000),
        'date': '2026-12-22',
      });
      expect(await balance(), 4000);

      // The record does not change the transaction, and what the other one said
      // stays when only the date is another one.
      await boris.send('editSharedExpense', {
        'expenseId': record,
        'amount': eur(10000),
      });
      await anna.send('editTransaction', {
        'transactionId': transaction,
        'date': '2026-12-23',
      });
      expect((await anna.rowOf('transactions', transaction))['amount'], -8000);
      expect((await expenseOf(boris, record))['amount'], 10000);
      expect((await expenseOf(boris, record))['date'], '2026-12-23');
    });

    test('corrected, changes only the part of the payer', () async {
      await buy(20000, {
        'shares': {'type': 'amounts', 'own': eur(15000), 'partner': eur(5000)},
      });
      await anna.send('editTransaction', {
        'transactionId': transaction,
        'amount': eur(-21000),
      });
      expect(await balance(), 5000);
      expect((await expenseOf(anna, record))['shares'], {
        'type': 'amounts',
        'own': eur(16000),
        'partner': eur(5000),
      });

      expect(
        await anna.command('editTransaction', {
          'transactionId': transaction,
          'amount': eur(-4000),
        }),
        isError(422, 'sharesMismatch', isEmpty),
      );
      expect((await expenseOf(boris, record))['amount'], 21000);
    });

    test('deleted, takes its record along', () async {
      await buy();
      await anna.send('deleteTransaction', {'transactionId': transaction});

      expect(await isDeleted(), isTrue);
      expect(await anna.spent(), 0);
    });

    test(
      'back to the review, or for something else, leaves the ledger',
      () async {
        await buy();
        await anna.send('unassign', {
          'transactionId': transaction,
          'assignment': _shared(record),
        });
        expect(await isDeleted(), isTrue);
        expect(await anna.isWaiting(transaction), isTrue);

        final again = await anna.expense(pair, 20000, {
          'transactionId': transaction,
        });
        record = again['expenseId'];
        expect(await balance(), 10000);
        await anna.assign(transaction, _outside);
        expect(await isDeleted(), isTrue);
        expect(await anna.spent(), 0);
      },
    );

    test('of a record that the other one has made only leaves it', () async {
      final settlement = (await boris.settlement(pair, 5000))['settlementId'];
      // With a fee of the bank.
      final inflow = await anna.transaction(4900);
      await anna.assign(inflow, _settled(settlement));
      final second = await anna.transaction(5000);
      expect(
        await anna.command('assign', {
          'transactionId': second,
          'assignment': _settled(settlement),
        }),
        isError(422, 'invalidPayload', {'field': 'payload.assignment'}),
      );

      await anna.send('editTransaction', {
        'transactionId': inflow,
        'amount': eur(4800),
      });
      expect((await boris.rowOf('settlements', settlement))['amount'], 5000);
      await anna.assign(inflow, _income);

      expect(await boris.rowOf('settlements', settlement), {
        ...await boris.rowOf('settlements', settlement),
        'amount': 5000,
        'deleted': false,
      });
      expect(await balance(), -5000);
      await anna.assign(second, _settled(settlement));
    });

    test('of the user, linked again after the other one took it, only leaves '
        'it', () async {
      await buy();
      expect(await isAuthor(transaction), isTrue);

      for (final payer in ['me', 'partner']) {
        await boris.send('editSharedExpense', {
          'expenseId': record,
          'payer': payer,
        });
        expect(await isAuthor(transaction), isNull);
      }
      await anna.assign(transaction, _shared(record));
      expect(await isAuthor(transaction), isFalse);

      await anna.send('editTransaction', {
        'transactionId': transaction,
        'amount': eur(-9000),
      });
      expect((await expenseOf(boris, record))['amount'], 20000);
      expect(await isAuthor(transaction), isFalse);
      await anna.assign(transaction, _outside);
      expect(await isAuthor(transaction), isNull);
      expect(await isDeleted(), isFalse);
      expect(await balance(), 10000);
    });

    test('of the other one is not needed to refuse an own one', () async {
      final record = (await anna.settlement(pair, 20000, {
        'accountId': anna.account,
      }))['settlementId'];
      final cash = await boris.addAccount();
      server.clock.advance(const Duration(seconds: 1));
      final old = (await boris.send('recordTransaction', {
        'accountId': cash,
        'amount': eur(20000),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
      }))['transactionId'];
      await boris.send('archiveAccount', {
        'accountId': cash,
        'balanceConfirmed': true,
      });
      final inflow = await boris.transaction(20000);
      Future<Reply> assign(Object? id) => boris.command('assign', {
        'transactionId': id,
        'assignment': _settled(record),
      });

      expect(
        await assign(old),
        isError(422, 'invalidPayload', {'field': 'payload.transactionId'}),
      );

      await boris.turn(isOn: false);
      expect(
        await assign(inflow),
        isError(422, 'moduleDisabled', {'module': 'sharedExpenses'}),
      );

      await boris.turn(isOn: true);
      await anna.send('breakPair', {'pairId': pair});
      expect(await assign(inflow), isError(422, 'pairBroken', isEmpty));
    });

    test('in the ledger of a broken pair stays there', () async {
      await buy();
      await boris.send('breakPair', {'pairId': pair});
      final broken = isError(422, 'pairBroken', isEmpty);

      expect(
        await anna.command('unassign', {
          'transactionId': transaction,
          'assignment': _shared(record),
        }),
        broken,
      );
      expect(
        await anna.command('assign', {
          'transactionId': transaction,
          'assignment': _outside,
        }),
        broken,
      );

      // What the bank says can be corrected, but not the ledger.
      await anna.send('editTransaction', {
        'transactionId': transaction,
        'amount': eur(-21000),
      });
      expect(await anna.spent(), 11000);
      await anna.send('deleteTransaction', {'transactionId': transaction});
      expect(await anna.spent(), 0);
      expect(await expenseOf(boris, record), containsPair('amount', 20000));
      expect(await isDeleted(), isFalse);
      expect(await balance(), 10000);
    });

    test(
      'that is gone leaves the ledger of a broken pair to no other',
      () async {
        await buy();
        await boris.send('breakPair', {'pairId': pair});
        await anna.send('deleteTransaction', {'transactionId': transaction});
        final other = await anna.transaction(-7000);

        expect(
          await anna.command('assign', {
            'transactionId': other,
            'assignment': _shared(record),
          }),
          isError(422, 'pairBroken', isEmpty),
        );
        expect(await anna.spent(), 7000);
      },
    );

    test('of a broken pair corrected to less than the part of the other '
        'one, is not spent', () async {
      await buy();
      await boris.send('breakPair', {'pairId': pair});
      await anna.send('editTransaction', {
        'transactionId': transaction,
        'amount': eur(-5000),
      });

      expect(await anna.spent(), 0);
      expect(await balance(), 10000);
    });

    test(
      'is not spent when the other one says that it was much more',
      () async {
        await buy(20000, {
          'shares': {
            'type': 'amounts',
            'own': eur(5000),
            'partner': eur(15000),
          },
        });
        expect(await anna.spent(), 5000);

        await boris.send('editSharedExpense', {
          'expenseId': record,
          'amount': eur(50000),
          'shares': {
            'type': 'amounts',
            'own': eur(45000),
            'partner': eur(5000),
          },
        });

        expect(await anna.spent(), 0);
        expect(await balance(), 45000);
      },
    );

    test('of a broken pair was deleted by the other one just before', () async {
      await buy();
      await boris.send('deleteSharedExpense', {'expenseId': record});
      await boris.send('breakPair', {'pairId': pair});

      expect(await anna.spent(), 20000);
      expect(await anna.isWaiting(transaction), isTrue);
    });

    test('on an archived account keeps its record until the other one deletes '
        'it', () async {
      final cash = await anna.addAccount();
      await buy(20000, {'accountId': cash});
      await anna.send('archiveAccount', {
        'accountId': cash,
        'balanceConfirmed': true,
      });
      expect(await balance(), 10000);
      expect(await anna.spent(), 10000);

      await boris.send('deleteSharedExpense', {'expenseId': record});

      expect(await anna.assignmentOf(transaction), isNull);
      expect(await anna.spent(), 20000);
    });
  });

  group('a purchase that may be known already', () {
    late String first;
    late Json result;

    /// Entered for the ledger while the same amount is there by hand.
    Future<void> enter() async {
      first = await anna.notified(-20000);
      server.clock.advance(const Duration(seconds: 1));
      result = await anna.expense(pair, 20000, {'accountId': anna.account});
    }

    Future<String> item() async =>
        (await anna.rowsOf('review_items')).singleWhere(
              (item) =>
                  item['kind'] == 'duplicate' && item['status'] == 'waiting',
            )['id']!
            as String;

    Future<void> resolve(String decision) async => anna.send(
      'resolveDuplicate',
      {'reviewItemId': await item(), 'decision': decision},
    );

    test('counts once with its part, before and after it is one', () async {
      await enter();
      expect(await balance(), 10000);
      expect(await anna.spent(), 10000);

      await resolve('merge');

      expect(await anna.assignmentOf(first), _shared(result['expenseId']));
      expect(await balance(), 10000);
      expect(await anna.spent(), 10000);

      // The first one is that of the record now.
      await anna.send('editTransaction', {
        'transactionId': first,
        'amount': eur(-22000),
      });
      expect(await balance(), 11000);
      await anna.send('editTransaction', {
        'transactionId': first,
        'amount': eur(-20000),
      });

      await anna.send('unmerge', {'transactionId': result['transactionId']});
      expect(
        await anna.assignmentOf(result['transactionId']! as String),
        _shared(result['expenseId']),
      );
      expect(await anna.assignmentOf(first), isNull);
      expect(await balance(), 10000);
      expect(await anna.spent(), 30000);
    });

    for (final isSaid in [false, true]) {
      test('says of which one its record was made, the first one is for '
          '${isSaid ? 'something' : 'nothing'}', () async {
        await enter();
        final later = result['transactionId'];
        if (isSaid) await anna.assign(first, _outside);
        expect(await isAuthor(later), isTrue);
        expect(await isAuthor(first), isNull);

        await resolve('merge');
        expect(await isAuthor(later), isNull);
        expect(await isAuthor(first), isSaid ? isNull : isTrue);

        await anna.send('unmerge', {'transactionId': later});
        expect(await isAuthor(later), isTrue);
        expect(await isAuthor(first), isNull);
      });
    }

    test(
      'has no record when the other one deletes it while it waits',
      () async {
        await enter();
        final later = result['transactionId'];
        expect(await isAuthor(later), isTrue);

        await boris.send('deleteSharedExpense', {
          'expenseId': result['expenseId'],
        });
        expect(await isAuthor(later), isNull);
      },
    );

    test('is another one', () async {
      await enter();
      await resolve('different');

      expect(await balance(), 10000);
      expect(await anna.spent(), 30000);
    });

    test('stays in the ledger when the first one is for something', () async {
      await enter();
      await anna.assign(first, _outside);
      await resolve('merge');

      expect(await anna.assignmentOf(first), _outside);
      expect(await balance(), 10000);

      await anna.send('unmerge', {'transactionId': result['transactionId']});
      expect(
        await anna.assignmentOf(result['transactionId']! as String),
        _shared(result['expenseId']),
      );
      expect(await balance(), 10000);
      expect(await anna.spent(), 10000);
    });

    for (final (how, change) in [
      ('is broken', () => boris.send('breakPair', {'pairId': pair})),
      ('is hidden', () => anna.turn(isOn: false)),
    ]) {
      test('is merged and taken apart also when the ledger $how', () async {
        await enter();
        await change();
        final later = result['transactionId']! as String;

        await resolve('merge');
        expect(await anna.assignmentOf(first), _shared(result['expenseId']));
        expect(await anna.spent(), 10000);

        await anna.send('unmerge', {'transactionId': later});
        expect(await anna.assignmentOf(first), isNull);
        expect(await anna.assignmentOf(later), _shared(result['expenseId']));
        expect(await anna.spent(), 30000);
      });
    }

    test('is no settlement that is there', () async {
      await enter();
      final settlement = (await anna.settlement(pair, 20000))['settlementId'];
      await anna.assign(first, _settled(settlement));
      await resolve('merge');

      expect(await anna.assignmentOf(first), _settled(settlement));
      expect(
        await expenseOf(boris, result['expenseId']),
        containsPair('deleted', false),
      );
      expect(await balance(), 30000);
    });

    test('is in the ledger of each of two joint payers', () async {
      final clara = Member(server, 'clara');
      await clara.start();
      final other = await link(anna, clara);
      await enter();
      final expense = (await anna.expense(other, 20000, {
        'transactionId': first,
      }))['expenseId'];
      await resolve('merge');

      expect(await anna.assignmentOf(first), _shared(expense));
      expect(await balance(), 10000);
      expect(await clara.balance(other), -10000);
    });

    test('is not in the ledger twice when both say so', () async {
      await enter();
      await anna.expense(pair, 20000, {'transactionId': first});
      expect(await balance(), 20000);
      await resolve('merge');

      expect(await balance(), 10000);
      expect(await anna.spent(), 10000);

      await anna.send('unmerge', {'transactionId': result['transactionId']});
      // Its record stays deleted, so the user is asked.
      expect(await anna.isWaiting(result['transactionId']! as String), isTrue);
      expect(await balance(), 10000);
      expect(await anna.spent(), 30000);
    });

    test('does not become an inflow', () async {
      await enter();
      final owed = await balance();
      await item();
      final before = await server.dump();

      expect(
        await anna.command('editTransaction', {
          'transactionId': result['transactionId'],
          'amount': eur(20000),
        }),
        isError(422, 'invalidPayload', {'field': 'payload.amount'}),
      );
      expect(await server.dump(), before);
      expect(await isAuthor(result['transactionId']), isTrue);
      expect(await balance(), owed);
    });

    group('and is moved to an account', () {
      late String purse;

      setUp(() async {
        await anna.send('updateSettings', {
          'secondCurrency': 'CZK',
          'module': {'name': 'secondCurrency', 'isOn': true},
        });
        purse = await anna.addAccount(role: 'second');
      });

      Json moved(String account, Json amount) => {
        'transactionId': result['transactionId'],
        'accountId': account,
        'amount': amount,
      };

      for (final (name, type, idOf, purposeOf) in [
        ('a purchase', 'shared_expenses', 'expenseId', _shared),
        ('a settlement', 'settlements', 'settlementId', _settled),
      ]) {
        test('$name stays in the currency of the ledger', () async {
          final first = await anna.notified(-20000);
          final changes = {'accountId': anna.account};
          result = type == 'settlements'
              ? await anna.settlement(pair, 20000, changes)
              : await anna.expense(pair, 20000, changes);
          final later = result['transactionId']! as String;
          final id = result[idOf];
          final owed = await balance();
          await item();
          final before = await server.dump();

          expect(
            await anna.command('editTransaction', moved(purse, czk(-20000))),
            isError(422, 'invalidPayload', {'field': 'payload.accountId'}),
          );
          expect(await server.dump(), before);

          final other = await anna.addAccount();
          await anna.send('editTransaction', moved(other, eur(-20000)));
          expect(await anna.assignmentOf(later), purposeOf(id));
          expect(await anna.assignmentOf(first), isNull);
          expect(await boris.rowOf(type, id), containsPair('deleted', false));
          expect(await balance(), owed);
        });
      }

      for (final (name, type, changes) in [
        (
          'has deleted its record',
          'deleteSharedExpense',
          const <String, Object?>{},
        ),
        ('has paid', 'editSharedExpense', {'payer': 'me'}),
      ]) {
        test('goes to any one when the other one $name', () async {
          await enter();
          await boris.send(type, {
            'expenseId': result['expenseId'],
            ...changes,
          });
          await anna.send('editTransaction', moved(purse, czk(-20000)));

          expect(
            await anna.rowOf('transactions', result['transactionId']),
            containsPair('account_id', purse),
          );
        });
      }
    });

    test('was deleted from the ledger while it waited', () async {
      await enter();
      await boris.send('deleteSharedExpense', {
        'expenseId': result['expenseId'],
      });
      expect(await anna.spent(), 20000);
      await resolve('different');

      expect(await anna.isWaiting(result['transactionId']! as String), isTrue);
      expect(await anna.spent(), 40000);
    });
  });

  test('a hold that is cancelled was not shared', () async {
    final hold = await anna.notified(-20000, isHold: true);
    await anna.expense(pair, 20000, {'transactionId': hold});
    expect(await balance(), 10000);

    await anna.send('resolveHold', {
      'transactionId': hold,
      'decision': 'cancelled',
    });

    expect(await boris.balance(pair), isNull);
    expect(await anna.spent(), 0);
  });

  test('what cannot be in the ledger writes nothing', () async {
    final expense = (await anna.expense(pair, 10000))['expenseId'];
    final settlement = (await anna.settlement(pair, 1000))['settlementId'];
    final bought = (await boris.expense(pair, 1000))['expenseId'];
    await anna.send('updateSettings', {
      'secondCurrency': 'CZK',
      'module': {'name': 'secondCurrency', 'isOn': true},
    });
    final purse = await anna.addAccount(role: 'second');
    final cash = await anna.addAccount();
    final old = (await anna.send('recordTransaction', {
      'accountId': cash,
      'amount': eur(-500),
      'occurredAt': '2026-12-23T12:00:00Z',
      'intent': 'everyday',
    }))['transactionId'];
    await anna.send('archiveAccount', {
      'accountId': cash,
      'balanceConfirmed': true,
    });
    final inflow = await anna.transaction(500);
    final outflow = await anna.transaction(-500);
    final before = await server.dump();
    Matcher invalid(String field) =>
        isError(422, 'invalidPayload', {'field': 'payload.$field'});
    final notFound = isError(422, 'notFound');

    for (final (type, payload, refusal) in [
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 1, {
          'amount': {'minor': 1, 'currency': 'CZK'},
        }),
        invalid('amount'),
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 1, {'date': '2026-12-26'}),
        isError(422, 'futureDate'),
      ),
      ('recordSharedExpense', anna.expenseOf(_nobody, 1), notFound),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 1, {'transactionId': _nobody}),
        notFound,
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 1, {'accountId': purse}),
        invalid('accountId'),
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 1, {'accountId': cash}),
        notFound,
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 500, {'transactionId': inflow}),
        invalid('payer'),
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 499, {'transactionId': outflow}),
        invalid('amount'),
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 500, {
          'transactionId': outflow,
          'date': '2026-12-23',
        }),
        invalid('date'),
      ),
      (
        'recordSharedExpense',
        anna.expenseOf(pair, 500, {'transactionId': old, 'date': '2026-12-23'}),
        invalid('transactionId'),
      ),
      // Together with the rest it is above the limit of an amount.
      (
        'recordSharedExpense',
        anna.expenseOf(pair, maxAmountMinor),
        invalid('amount'),
      ),
      (
        'editSettlement',
        {'settlementId': settlement, 'amount': eur(maxAmountMinor)},
        invalid('amount'),
      ),
      ('editSharedExpense', {'expenseId': settlement}, notFound),
      ('deleteSettlement', {'settlementId': expense}, notFound),
      (
        'editSettlement',
        {'settlementId': settlement, 'date': '2026-12-26'},
        isError(422, 'futureDate'),
      ),
      (
        'assign',
        {'transactionId': outflow, 'assignment': _settled(expense)},
        notFound,
      ),
      (
        'assign',
        {'transactionId': inflow, 'assignment': _shared(expense)},
        invalid('assignment'),
      ),
      (
        'assign',
        {'transactionId': inflow, 'assignment': _shared(bought)},
        invalid('assignment'),
      ),
      (
        'recordTransaction',
        {
          'accountId': anna.account,
          'amount': eur(-1),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': 'review',
          'assignment': _shared(expense),
        },
        invalid('assignment'),
      ),
    ]) {
      expect(
        await anna.command(type, payload),
        refusal,
        reason: '$type $payload',
      );
      expect(await server.dump(), before, reason: '$type $payload');
    }
  });

  test('both write at once: all of it is there, and each has every '
      'change', () async {
    final result = await anna.expense(pair, 10000, {'accountId': anna.account});
    final since = {
      for (final member in [anna, boris]) member: (await member.sync()).rev,
    };

    final replies = await Future.wait([
      for (var i = 0; i < 5; i++) ...[
        anna.command('recordSharedExpense', anna.expenseOf(pair, 200)),
        boris.command('recordSharedExpense', boris.expenseOf(pair, 100)),
        anna.command('editTransaction', {
          'transactionId': result['transactionId'],
          'amount': eur(-10000 - 100 * i),
        }),
        boris.command('editSharedExpense', {
          'expenseId': result['expenseId'],
          'whatFor': 'Try $i',
        }),
      ],
    ]);

    expect([for (final reply in replies) reply.status], everyElement(200));
    final record = await expenseOf(anna, result['expenseId']);
    expect(record['what_for'], startsWith('Try'));
    expect(record['amount'], greaterThanOrEqualTo(10000));
    expect(await balance(), (record['amount']! as int) ~/ 2 + 5 * 100 - 5 * 50);

    for (final member in [anna, boris]) {
      expect(
        [
          for (final change in (await member.sync(since[member]!)).changes)
            if (change.entity == 'shared_expenses') change.id,
        ],
        hasLength(11),
        reason: member.login,
      );
    }
  });

  group('waits for the other one, whose ledger it can change:', () {
    const lock =
        'SELECT pg_advisory_xact_lock(hashtextextended(id::text, 0)) '
        "FROM users WHERE login = 'boris'";
    late Object? own;

    setUp(() async {
      final result = await anna.expense(pair, 10000, {
        'accountId': anna.account,
      });
      own = result['transactionId'];
    });

    test('and keeps what that one has said', () async {
      final reply = await server.overtake(
        () => anna.command('editTransaction', {
          'transactionId': own,
          'amount': eur(-12000),
        }),
        ["UPDATE shared_expenses SET what_for = 'Dinner'"],
        hold: lock,
      );

      expect(reply.status, 200);
      final [record] = await boris.rowsOf('shared_expenses');
      expect(record['amount'], 12000);
      expect(record['what_for'], 'Dinner');
    });

    for (final (type, payload) in <(String, Json Function())>[
      ('deleteTransaction', () => {'transactionId': own}),
      ('assign', () => {'transactionId': own, 'assignment': _outside}),
      ('unassign', () => {'transactionId': own, 'assignment': _outside}),
      ('resolveHold', () => {'transactionId': own, 'decision': 'cancelled'}),
      ('unmerge', () => {'transactionId': own}),
      ('resolveDuplicate', () => {'reviewItemId': own, 'decision': 'merge'}),
      (
        'recordDebt',
        () => {
          'counterpartyId': _nobody,
          'kind': 'lent',
          'amount': eur(10000),
          'date': Member.today,
          'transactionId': own,
        },
      ),
      (
        'recordExchange',
        () => {
          'from': {
            'accountId': anna.account,
            'amount': eur(10000),
            'transactionId': own,
          },
          'to': {
            'accountId': _nobody,
            'amount': {'minor': 1, 'currency': 'CZK'},
          },
          'date': Member.today,
        },
      ),
    ]) {
      test(type, () async {
        final reply = await server.overtake(
          () => anna.command(type, payload()),
          const [],
          hold: lock,
        );

        // Also one that is refused then has waited.
        expect(reply.status, isIn([200, 422]));
      });
    }
  });

  test('the commands that do not wait for the other one change nothing of the '
      'ledger', () async {
    // Every kind of a record: with a purchase, with a hold, with one that may be
    // known already, with an unknown expense, and with an inflow.
    final purchase = await anna.notified(-20000);
    await anna.expense(pair, 20000, {'transactionId': purchase});
    final hold = await anna.notified(-15000, isHold: true);
    await anna.expense(pair, 15000, {'transactionId': hold});
    await anna.notified(-12000);
    await anna.expense(pair, 12000, {'accountId': anna.account});
    final settlement = (await boris.settlement(pair, 18000))['settlementId'];
    final inflow = await anna.transaction(18000);
    await anna.assign(inflow, _settled(settlement));
    server.clock.advance(const Duration(minutes: 10));
    String now([int minutes = 0]) => server.clock
        .now()
        .subtract(Duration(minutes: minutes))
        .toIso8601String();
    Json balanceOf(int amount) => {
      'accountId': anna.account,
      'amount': eur(amount),
      'kind': 'available',
      'at': now(),
    };
    await anna.send('recordBalance', balanceOf(20000));
    final unknown = (await anna.rowsOf('transactions'))
        .singleWhere((row) => row['kind'] == 'discrepancy');
    await anna.expense(pair, (unknown['amount']! as int).abs(), {
      'transactionId': unknown['id'],
    });
    final items = await anna.rowsOf('review_items');
    final box = await anna.addAccount(type: 'savings');
    final empty = await anna.addAccount(balance: 0);
    final template = server.random.uuid();
    await server.rows("""
      INSERT INTO templates (user_id, id, kind, body, version)
      SELECT id, '$template', 'statement', '{}', 1 FROM users
      WHERE login = 'anna'
    """);
    await anna.send('updateSettings', {
      'module': {'name': 'debts', 'isOn': true},
    });
    final person = (await anna.send('saveCounterparty', {
      'name': 'Robin',
    }))['counterpartyId'];
    final debt = (await anna.send('recordDebt', {
      'counterpartyId': person,
      'kind': 'lent',
      'amount': eur(100),
      'date': Member.today,
    }))['recordId'];

    final rent = (await anna.send('addPlanItem', {
      'kind': 'mandatoryPayment',
      'data': {
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': eur(20000),
        'frequency': {'type': 'everyPeriod', 'day': 28},
        'accountId': anna.account,
      },
      'effectiveFrom': Member.today,
    }))['itemId'];

    Json recorded(String accountId, int amount) => {
      'accountId': accountId,
      'amount': eur(amount),
      'occurredAt': now(5),
      'intent': 'everyday',
    };
    Json line(int number, int amount) => {
      'lineNo': number,
      'amount': eur(amount),
      'occurredOn': Member.today,
      'externalId': 'bank-$number',
      'statementLine': 'Shop $number',
    };
    Future<Object> ledger() async => [
      for (final table in [
        'shared_expenses',
        'settlements',
        'shared_history',
        'shared_links',
      ])
        await server.rows('SELECT to_jsonb(t) FROM $table t ORDER BY 1'),
    ];
    final before = await ledger();
    expect(
      [for (final row in await boris.rowsOf('shared_expenses')) row['deleted']],
      [false, false, false, false],
    );

    for (final (type, payload, status) in [
      // The other sides of transfers, and one more late expense.
      ('recordTransaction', recorded(box, 20000), 200),
      ('recordTransaction', recorded(box, -18000), 200),
      ('recordTransaction', recorded(anna.account, -11000), 200),
      ('recordBalance', balanceOf(5000), 200),
      (
        'recordNotification',
        {
          'sourceRef': server.random.uuid(),
          'notificationKey': 'a' * 64,
          'package': 'com.example.bank',
          'postedAt': now(),
          'parsed': {
            'amount': eur(-15000),
            'isHold': false,
            'balanceKind': 'available',
          },
        },
        200,
      ),
      (
        'importStatement',
        {
          'accountId': anna.account,
          'fileName': 'statement.csv',
          'fileHash': 'b' * 64,
          'period': {'from': '2026-12-01', 'to': '2026-12-31'},
          'lines': [
            for (final (i, amount) in [
              -20000,
              -15500,
              -12000,
              18000,
              -7,
            ].indexed)
              line(i + 1, amount),
          ],
          'balance': {'amount': eur(1000), 'date': Member.today},
          'templateId': template,
          'signatureInvalidAccepted': false,
        },
        200,
      ),
      // Only what is not in the ledger still waits.
      for (final item in items)
        (
          'markEveryday',
          {'reviewItemId': item['id']},
          item['kind'] == 'large' && item['status'] == 'waiting' ? 200 : 422,
        ),
      ('cancelWithdrawal', {'transactionId': purchase}, 422),
      (
        'answerDelayedPayout',
        {'transactionId': inflow, 'isPayout': false},
        422,
      ),
      (
        'markPayment',
        {
          'itemId': rent,
          'occurrence': '2026-12-28',
          'mark': 'paid',
          'transactionId': purchase,
        },
        422,
      ),
      (
        'confirmPayout',
        {
          'expectedDate': '2027-01-15',
          'actualDate': Member.today,
          'amount': eur(18000),
          'transactionId': inflow,
          'closingMarks': <Object?>[],
        },
        422,
      ),
      (
        'editDebtRecord',
        {
          'recordId': debt,
          'counterpartyId': person,
          'kind': 'lent',
          'amount': eur(200),
          'date': Member.today,
        },
        200,
      ),
      ('deleteDebtRecord', {'recordId': debt}, 200),
      ('deleteAccount', {'accountId': empty}, 200),
    ]) {
      final reply = await anna.command(type, payload);
      expect(reply.status, status, reason: '$type ${reply.json}');
      expect(await ledger(), before, reason: type);
    }
  });

  test('one deletes what the other one edits: it is deleted', () async {
    final id = (await anna.expense(pair, 10000))['expenseId'];

    await Future.wait([
      anna.command('editSharedExpense', {'expenseId': id, 'amount': eur(500)}),
      boris.command('deleteSharedExpense', {'expenseId': id}),
    ]);

    expect((await expenseOf(anna, id))['deleted'], isTrue);
    expect(await boris.balance(pair), isNull);
  });

  test('the export has the ledger, as the user sees it', () async {
    await anna.expense(pair, 10000, {
      'accountId': anna.account,
      'whatFor': 'Groceries',
    });
    await boris.settlement(pair, 1000);

    for (final member in [anna, boris]) {
      final reply = await server.request(
        'GET',
        '/v1/export',
        token: member.token,
      );

      for (final (name, entity) in [
        ('sharedExpenses', 'shared_expenses'),
        ('settlements', 'settlements'),
        ('sharedHistory', 'shared_history'),
      ]) {
        final rows = await member.rowsOf(entity);
        expect(rows, isNotEmpty);
        expect(reply.json![name], rows, reason: name);
      }
    }
  });
}
