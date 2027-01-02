import 'dart:convert';

import 'package:test/test.dart';

import '../support/auth_harness.dart';
import '../support/member.dart';

/// Everything that [member] can read of the server.
Future<String> _readBy(Member member) async => jsonEncode([
  for (final path in [
    '/v1/sync?since=0&wait=0&feedFor=2026-12-24',
    '/v1/export',
  ])
    (await member.server.request('GET', path, token: member.token)).json,
]);

/// The rows with the data of [login] and nobody else's: without its number of
/// changes, which grows with the common ledger.
Future<String> _own(AuthHarness server, String login) async {
  final tables = await server.rows(
    'SELECT table_name::text FROM information_schema.columns '
    "WHERE table_schema = 'public' AND column_name = 'user_id' "
    "AND table_name NOT IN ('change_log', 'applied_commands') ORDER BY 1",
  );

  return [
    for (final [table] in tables)
      ...await server.rows(
        'SELECT t::text FROM $table t JOIN users u ON u.id = t.user_id '
        "WHERE u.login = '$login' ORDER BY 1",
      ),
  ].join('\n');
}

void main() {
  test('S-23d: AC-65: a ledger is seen by its two members only', () async {
    final (server, [anna, boris, clara]) = await startMembers([
      'anna',
      'boris',
      'clara',
    ]);
    final common = await link(anna, boris);
    final other = await link(anna, clara);
    final [expense, settlement] = [
      (await anna.expense(common, 77700, {'whatFor': 'Secret'}))['expenseId'],
      (await boris.settlement(common, 66600))['settlementId'],
    ];
    await anna.expense(other, 10000);
    final before = (await clara.sync()).rev;

    await boris.send('editSharedExpense', {
      'expenseId': expense,
      'amount': eur(88800),
    });

    expect(await anna.balance(other), 5000);
    expect(await clara.balance(other), -5000);
    // Not even that something has changed.
    expect((await clara.sync()).rev, before);
    final seen = await _readBy(clara);
    for (final secret in [
      'is_record_author',
      common,
      'boris',
      'Secret',
      '77700',
      '66600',
      '88800',
      '$expense',
      '$settlement',
    ]) {
      expect(seen, isNot(contains(secret)), reason: secret);
    }

    // The ids are known from somewhere: still nothing.
    final dump = await server.dump();
    final inflow = {'type': 'settlement', 'settlementId': settlement};
    for (final (type, payload) in [
      ('recordSharedExpense', clara.expenseOf(common, 1)),
      ('recordSettlement', {...clara.expenseOf(common, 1)}..remove('shares')),
      ('editSharedExpense', {'expenseId': expense, 'amount': eur(1)}),
      ('deleteSharedExpense', {'expenseId': expense}),
      ('editSettlement', {'settlementId': settlement, 'amount': eur(1)}),
      ('deleteSettlement', {'settlementId': settlement}),
      (
        'editSharedExpense',
        {'expenseId': 'ffffffff-ffff-4fff-8fff-ffffffffffff'},
      ),
    ]) {
      expect(
        await clara.command(type, payload),
        isError(422, 'notFound', isEmpty),
        reason: type,
      );
    }
    expect(await server.dump(), dump);

    final id = await clara.transaction(66600);
    expect(
      await clara.command('assign', {
        'transactionId': id,
        'assignment': inflow,
      }),
      isError(422, 'notFound', isEmpty),
    );
  });

  test('test_partner_replica_has_no_member_transaction_ids', () async {
    final (server, [anna, boris]) = await startMembers(['anna', 'boris']);
    final pair = await link(anna, boris);
    final secrets = <String>{anna.account, 'Card of anna', 'Bakery'};
    Future<void> expectNothing(String after, [Object? answer]) async {
      final seen = '${await _readBy(boris)} ${jsonEncode(answer)}';

      for (final secret in secrets) {
        expect(seen, isNot(contains(secret)), reason: '$after: $secret');
      }
      expect(seen, isNot(contains('transactionId')), reason: after);
      // Boris has no transaction, and nothing says that Anna has one.
      expect(seen, isNot(contains('is_record_author')), reason: after);
    }

    final large = await anna.notified(-77700);
    await server.rows(
      "UPDATE transactions SET merchant = 'Bakery' WHERE id = '$large'",
    );
    secrets.add(large);
    final bought = await anna.expense(pair, 77700, {'transactionId': large});
    await expectNothing('a purchase that was there');

    final entered = await anna.expense(pair, 33300, {
      'accountId': anna.account,
    });
    secrets.add(entered['transactionId']! as String);
    final paid = await anna.settlement(pair, 22200, {
      'accountId': anna.account,
    });
    secrets.add(paid['transactionId']! as String);
    await expectNothing('new ones');
    expect(await _readBy(anna), contains('"is_record_author":true'));

    final given = (await boris.settlement(pair, 11100))['settlementId'];
    final inflow = await anna.transaction(11000);
    secrets.add(inflow);
    await anna.assign(inflow, {'type': 'settlement', 'settlementId': given});
    await expectNothing('one of the other one');

    await anna.send('editTransaction', {
      'transactionId': large,
      'amount': eur(-70000),
    });
    await anna.send('deleteTransaction', {
      'transactionId': entered['transactionId'],
    });
    await expectNothing('after they were changed');

    for (final (type, payload) in [
      ('editSharedExpense', {'expenseId': bought['expenseId'], 'whatFor': 'x'}),
      ('deleteSharedExpense', {'expenseId': bought['expenseId']}),
      ('deleteSettlement', {'settlementId': paid['settlementId']}),
      ('deleteSettlement', {'settlementId': given}),
      ('editSettlement', {'settlementId': given, 'amount': eur(1)}),
      ('breakPair', {'pairId': pair}),
    ]) {
      await expectNothing(type, (await boris.command(type, payload)).json);
    }

    expect((await server.deleteMe(anna.token, Member.password)).status, 204);
    await expectNothing('after the deletion of the account');
  });

  test('test_partner_edit_does_not_write_member_transactions', () async {
    final (server, [anna, boris]) = await startMembers(['anna', 'boris']);
    final pair = await link(anna, boris);
    final large = await anna.expense(pair, 77700, {'accountId': anna.account});
    final small = await anna.expense(pair, 3000, {'accountId': anna.account});
    final settled = await anna.settlement(pair, 500, {
      'accountId': anna.account,
    });
    final before = await _own(server, 'anna');
    expect(before, contains(large['transactionId']));

    for (final (type, payload) in [
      (
        'editSharedExpense',
        {
          'expenseId': large['expenseId'],
          'amount': eur(100),
          'date': '2026-12-01',
          'payer': 'me',
          'whatFor': 'Mine',
        },
      ),
      ('deleteSharedExpense', {'expenseId': small['expenseId']}),
      (
        'editSettlement',
        {'settlementId': settled['settlementId'], 'payer': 'me'},
      ),
      ('deleteSettlement', {'settlementId': settled['settlementId']}),
      ('breakPair', {'pairId': pair}),
    ]) {
      await boris.send(type, payload);

      expect(await _own(server, 'anna'), before, reason: type);
    }

    // The own transactions change with the next sync of their user, and nothing
    // of that reaches the other one.
    final rev = (await boris.sync()).rev;
    await anna.sync();
    expect(await _own(server, 'anna'), isNot(before));
    expect((await boris.sync()).rev, rev);
    expect(
      {
        for (final row in await anna.rowsOf('transactions'))
          row['amount']: row['assignment'],
      },
      {-77700: null, -3000: null, -500: null},
    );
  });

  test('test_partner_cannot_tell_the_mark_of_another_currency', () async {
    // The ids and the times are the same on both servers.
    Future<List<String>> seen({required bool isMarked}) async {
      final (server, [anna, boris]) = await startMembers(['anna', 'boris']);
      final pair = await link(anna, boris);
      final steps = <String>[];
      Future<void> look() async => steps.add(
        [
          await _readBy(boris),
          ...await server.rows(
            'SELECT c::text FROM change_log c JOIN users u ON u.id = c.user_id '
            "WHERE u.login = 'boris' ORDER BY c.rev",
          ),
          ...await server.rows(
            'SELECT h::text FROM shared_history h ORDER BY 1',
          ),
        ].join('\n'),
      );
      final mark = {if (isMarked) 'isOtherCurrency': true};

      final bought = await anna.expense(pair, 10000, mark);
      await look();
      final paid = await anna.settlement(pair, 5000, mark);
      await look();
      final given = await boris.settlement(pair, 1000);
      await look();

      final settled = {'settlementId': given['settlementId']};
      await anna.send('editSettlement', {...settled, ...mark});
      await look();
      await anna.send('editSettlement', {
        ...settled,
        if (isMarked) 'isOtherCurrency': false,
      });
      await look();
      // Nothing of the ledger has changed.
      expect(steps.sublist(3), everyElement(steps[2]));

      await anna.send('editSharedExpense', {
        'expenseId': bought['expenseId'],
        'amount': eur(9000),
        ...mark,
      });
      await look();
      if (isMarked) {
        expect(await _readBy(anna), contains('"is_other_currency":true'));
      }
      await anna.assign(await anna.transaction(-5000), {
        'type': 'settlement',
        'settlementId': paid['settlementId'],
      });
      await look();
      await boris.send('editSharedExpense', {
        'expenseId': bought['expenseId'],
        'payer': 'me',
      });
      await look();

      return steps;
    }

    final without = await seen(isMarked: false);

    expect(await seen(isMarked: true), without);
    expect(without.last, contains('"is_other_currency":false'));
    expect(without.last, isNot(contains('"is_other_currency":true')));
  });
}
