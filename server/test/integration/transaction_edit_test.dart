import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _otherId = '5a4b3c2d-1e0f-4a9b-8c7d-6e5f4a3b2c1d';

/// Amounts in the tests are in cents: 20000 is 200.00.
Map<String, Object?> _money(int minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

void main() {
  late AuthHarness server;
  late String token;

  /// Both everyday, with 1000.00 and 500.00 since 2026-12-24 00:00 UTC.
  late String card;
  late String cash;

  Future<Object?> send(
    String type,
    Map<String, Object?> payload, {
    String? by,
  }) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> createAccount(
    String name,
    int balance, {
    String role = 'primary',
    String currency = 'EUR',
    String? by,
  }) async {
    final result = await send('createAccount', {
      'name': name,
      'type': 'everyday',
      'currencyRole': role,
      'balance': _money(balance, currency),
    }, by: by);

    return (result! as Map)['accountId'] as String;
  }

  // It is 18:00 UTC, 19:00 for the user.
  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
    await send('updateSettings', {
      'thresholds': {'primary': _money(20000)},
    });
    card = await createAccount('Card', 100000);
    cash = await createAccount('Cash', 50000);
    await send('updateSettings', {'setupStep': 'done'});
    server.clock.advance(const Duration(hours: 18));
    // Moves last_seen_at, so that a refused command changes no row at all.
    await server.sync(token);
  });

  /// An expense entered by hand; returns its id.
  Future<String> spend(
    int amount, {
    String at = '2026-12-24T10:00:30Z',
    String intent = 'everyday',
    String? account,
  }) async {
    await send('recordTransaction', {
      'accountId': account ?? card,
      'amount': _money(-amount),
      'occurredAt': at,
      'intent': intent,
    });
    final rows = await server.rows(
      'SELECT id::text FROM transactions ORDER BY rev DESC LIMIT 1',
    );

    return rows.single.single! as String;
  }

  Future<void> enterBalance(int amount, {String at = '2026-12-24T12:00:00Z'}) =>
      send('recordBalance', {
        'accountId': card,
        'amount': _money(amount),
        'kind': 'available',
        'at': at,
      });

  Future<void> edit(String id, Map<String, Object?> changes) =>
      send('editTransaction', {'transactionId': id, ...changes});

  Future<void> delete(String id) =>
      send('deleteTransaction', {'transactionId': id});

  /// The balances of the card and the cash, "can spend" and what waits.
  Future<List<int>> numbers() async {
    final reply = await server.sync(token, feedFor: '2026-12-24');
    final feed = SyncBatch.fromJson(reply.json).feed!;
    int of(String id) => feed.current.balances
        .singleWhere((balance) => balance.accountId == id)
        .available
        .minor;

    return [
      of(card),
      of(cash),
      feed.canSpend.untilPayout.minor,
      feed.current.reviewCount,
    ];
  }

  Future<List<Object?>> row(String id) async => (await server.rows('''
    SELECT amount, account_id::text, occurred_at, occurred_on::text, kind,
      deleted_at IS NOT NULL
    FROM transactions WHERE id = '$id'
  ''')).single;

  Future<List<List<Object?>>> history() => server.rows(
    'SELECT field, was, became FROM transaction_history ORDER BY rev',
  );

  Future<void> expectRefused(
    String type,
    Map<String, Object?> payload,
    String code, {
    String? by,
    Object params = anything,
  }) async {
    final before = await server.dump();
    final reply = await server.command(by ?? token, type, payload);

    expect(reply, isError(422, code, params), reason: '$payload');
    expect(await server.dump(), before, reason: '$payload');
  }

  group('a corrected transaction', () {
    test('changes the balance and "can spend" by the difference', () async {
      final id = await spend(5000);
      expect(await numbers(), [95000, 50000, 145000, 0]);

      await edit(id, {'amount': _money(-3000)});

      expect(await numbers(), [97000, 50000, 147000, 0]);
      expect(await history(), [
        ['amount', _money(-5000), _money(-3000)],
      ]);
    });

    test('moves to another account', () async {
      final id = await spend(5000);

      await edit(id, {'accountId': cash});

      expect(await numbers(), [100000, 45000, 145000, 0]);
      expect(await history(), [
        ['accountId', card, cash],
      ]);
    });

    test('keeps the time of the clock on another date', () async {
      final id = await spend(5000);

      // The 10th of October has summer time: 11:00:30 there is 09:00:30 UTC.
      await edit(id, {'date': '2026-10-10'});

      final [_, _, at, on, _, _] = await row(id);
      expect((at, on), (DateTime.utc(2026, 10, 10, 9, 0, 30), '2026-10-10'));
      expect(await history(), [
        ['occurredAt', '2026-12-24T10:00:30.000Z', '2026-10-10T09:00:30.000Z'],
      ]);
    });

    test('gets a date in the time zone of the user', () async {
      final id = await spend(5000);

      await edit(id, {'date': '2026-12-23', 'time': '00:30'});

      final [_, _, at, on, _, _] = await row(id);
      expect((at, on), (DateTime.utc(2026, 12, 22, 23, 30), '2026-12-23'));
    });

    test('gets a time that the clocks skip or have twice', () async {
      final id = await spend(5000);

      for (final (date, at) in [
        ('2026-03-29', DateTime.utc(2026, 3, 29, 1, 30)),
        ('2026-10-25', DateTime.utc(2026, 10, 25, 0, 30)),
      ]) {
        await edit(id, {'date': date, 'time': '02:30'});
        expect((await row(id))[2], at, reason: date);
      }
    });

    test('is not later than now', () async {
      final id = await spend(5000);

      // The clock of the phone can be ahead. It is 19:00.
      await edit(id, {'time': '23:00'});

      expect((await row(id))[2], server.clock.now());
      expect(await numbers(), [95000, 50000, 145000, 0]);
    });

    test('leaves a balance that already has it', () async {
      final id = await spend(5000);
      await enterBalance(95000);

      await edit(id, {'amount': _money(-3000)});
      expect(await numbers(), [95000, 50000, 145000, 0]);
      expect(await history(), hasLength(1));

      // To the cash it comes in new, the card still keeps its balance.
      await edit(id, {'accountId': cash, 'time': '18:00'});
      expect(await numbers(), [95000, 47000, 142000, 0]);
    });

    test('changes the balance when its time crosses that of it', () async {
      final id = await spend(5000, at: '2026-12-24T13:00:00Z');
      await enterBalance(100000);
      expect(await numbers(), [95000, 50000, 145000, 0]);

      // 11:00 UTC, before the balance of 12:00.
      await edit(id, {'time': '12:00'});
      expect(await numbers(), [100000, 50000, 150000, 0]);

      await edit(id, {'time': '14:00'});
      expect(await numbers(), [95000, 50000, 145000, 0]);
    });

    test('goes over the start of the period', () async {
      final id = await spend(5000);

      await edit(id, {'date': '2026-11-30'});

      // The first balance is of today, so it had it already.
      expect(await numbers(), [100000, 50000, 150000, 0]);
    });

    test('waits for the review as before, whatever the amount', () async {
      final large = await spend(30000, intent: 'review');
      final everyday = await spend(1000);

      await edit(large, {'amount': _money(-100)});
      await edit(everyday, {'amount': _money(-40000)});

      expect((await row(large))[4], 'large');
      expect((await row(everyday))[4], 'everyday');
      expect(await numbers(), [59900, 50000, 109900, 1]);
    });

    test('writes only what has changed', () async {
      final id = await spend(5000);
      final since = (await server.sync(token)).json!['rev']! as int;

      await edit(id, {
        'amount': _money(-5000),
        'accountId': card,
        'date': '2026-12-24',
      });
      expect(await history(), isEmpty);
      expect(
        (await server.sync(token, since: since)).json!['changes'],
        isEmpty,
      );

      await edit(id, {'amount': _money(-4000), 'time': '09:00'});
      expect(
        [for (final [field, _, _] in await history()) field],
        ['amount', 'occurredAt'],
      );
      final changes = SyncBatch.fromJson(
        (await server.sync(token, since: since)).json,
      ).changes;
      expect(
        [for (final change in changes) change.entity],
        ['transactions', 'transaction_history', 'transaction_history'],
      );
    });

    test('is that of the last of two devices, field by field', () async {
      final id = await spend(5000);
      final other = await server.token('anna', _password, deviceId: deviceB);

      await Future.wait([
        edit(id, {'amount': _money(-3000)}),
        send('editTransaction', {
          'transactionId': id,
          'accountId': cash,
        }, by: other),
      ]);

      expect((await row(id)).take(2), [-3000, cash]);
      expect(await numbers(), [100000, 47000, 147000, 0]);
    });

    test('is corrected once by a repeated command', () async {
      final id = await spend(5000);
      final payload = {'transactionId': id, 'amount': _money(-3000)};

      for (var i = 0; i < 2; i++) {
        final reply = await server.command(
          token,
          'editTransaction',
          payload,
          id: _otherId,
        );
        expect(reply.status, 200);
      }

      expect(await history(), hasLength(1));
    });

    test('of the second currency stays in it', () async {
      await send('updateSettings', {
        'modules': ['secondCurrency'],
        'secondCurrency': 'USD',
      });
      final dollars = await createAccount(
        'Dollars',
        10000,
        role: 'second',
        currency: 'USD',
      );
      final id = await spend(5000);

      await expectRefused(
        'editTransaction',
        {'transactionId': id, 'accountId': dollars},
        'invalidPayload',
        params: {'field': 'payload.amount'},
      );

      await edit(id, {'accountId': dollars, 'amount': _money(-900, 'USD')});
      expect((await row(id)).take(2), [-900, dollars]);
      expect(await history(), [
        ['amount', _money(-5000), _money(-900, 'USD')],
        ['accountId', card, dollars],
      ]);
      await edit(id, {'time': '08:00'});
      expect(await history(), hasLength(3));
    });
  });

  group('a deleted transaction', () {
    test('gives its amount back', () async {
      final id = await spend(5000);

      await delete(id);

      expect(await numbers(), [100000, 50000, 150000, 0]);
      expect((await row(id)).last, isTrue);
      expect(await history(), [
        ['deleted', false, true],
      ]);
    });

    test('leaves a balance that already has it', () async {
      final id = await spend(5000);
      await enterBalance(95000);

      await delete(id);

      expect(await numbers(), [95000, 50000, 145000, 0]);
    });

    test('takes its review item out of the queue', () async {
      final id = await spend(30000, intent: 'review');
      await spend(40000, intent: 'review');
      expect((await numbers()).last, 2);
      final since = (await server.sync(token)).json!['rev']! as int;

      await delete(id);

      expect(await numbers(), [60000, 50000, 110000, 1]);
      expect(
        await server.rows('''
        SELECT r.status, t.amount FROM review_items r
        JOIN transactions t ON t.id = r.transaction_id ORDER BY t.amount
      '''),
        [
          ['waiting', -40000],
          ['resolved', -30000],
        ],
      );
      final changes = SyncBatch.fromJson(
        (await server.sync(token, since: since)).json,
      ).changes;
      expect(
        [for (final change in changes) change.entity],
        ['transactions', 'transaction_history', 'review_items'],
      );
    });

    test('is gone for every other command', () async {
      final id = await spend(5000);
      await delete(id);

      await expectRefused('deleteTransaction', {
        'transactionId': id,
      }, 'notFound');
      await expectRefused('editTransaction', {
        'transactionId': id,
        'amount': _money(-1),
      }, 'notFound');
    });

    test('of an archived account is deleted too', () async {
      final id = await spend(5000);
      await server.rows("UPDATE accounts SET status = 'archived'");

      await delete(id);

      expect((await row(id)).last, isTrue);
    });
  });

  group('is refused and changes nothing:', () {
    test('a wrong value', () async {
      final id = await spend(5000);
      await server.rows(
        "UPDATE accounts SET status = 'archived' WHERE id = '$cash'",
      );

      for (final (changes, code) in [
        ({'amount': _money(0)}, 'zeroAmount'),
        ({'amount': _money(-1, 'USD')}, 'invalidPayload'),
        ({'date': '2026-12-25'}, 'futureDate'),
        ({'accountId': cash}, 'notFound'),
        ({'accountId': _unknownId}, 'notFound'),
      ]) {
        await expectRefused('editTransaction', {
          'transactionId': id,
          ...changes,
        }, code);
      }
    });

    test('a transaction of another user or an unknown one', () async {
      final id = await spend(5000);
      await server.createUser('boris', _password);
      final boris = await server.token('boris', _password, deviceId: deviceB);
      await send('updateSettings', {
        'primaryCurrency': 'EUR',
        'timeZone': 'Europe/Berlin',
      }, by: boris);

      for (final type in ['editTransaction', 'deleteTransaction']) {
        await expectRefused(type, {'transactionId': id}, 'notFound', by: boris);
        await expectRefused(type, {'transactionId': _unknownId}, 'notFound');
      }

      // Nor does an own one go to the account of another user.
      final theirs = await createAccount('Card', 0, by: boris);
      await expectRefused('editTransaction', {
        'transactionId': id,
        'accountId': theirs,
      }, 'notFound');
    });

    test('a transaction that has another way to be corrected', () async {
      final id = await spend(5000);
      final other = await spend(100);

      for (final change in [
        "source = 'notification'",
        "status = 'hold'",
        "kind = 'discrepancy'",
        "merged_into = '$other'",
        '''assignment = '{"type": "peopleUnexpected"}' ''',
      ]) {
        await server.rows("UPDATE transactions SET $change WHERE id = '$id'");

        for (final type in ['editTransaction', 'deleteTransaction']) {
          await expectRefused(
            type,
            {'transactionId': id},
            'invalidPayload',
            params: {'field': 'payload.transactionId'},
          );
        }

        await server.rows('''
          UPDATE transactions SET source = 'manual', status = 'posted',
            kind = 'everyday', merged_into = NULL, assignment = NULL
          WHERE id = '$id'
        ''');
      }

      // Another one is merged into it.
      await server.rows(
        "UPDATE transactions SET merged_into = '$id' WHERE id = '$other'",
      );
      await expectRefused('deleteTransaction', {
        'transactionId': id,
      }, 'invalidPayload');
    });
  });

  group('AC-180: a deleted transfer', () {
    late String debit;
    late String credit;

    Future<Reply> deleteBoth(String id, String other, {String? command}) =>
        server.command(token, 'deleteTransaction', {
          'transactionId': id,
          'otherSideId': other,
        }, id: command);

    Future<List<Object?>> transferOf(String id) async => (await server.rows(
      "SELECT transfer_id FROM transactions WHERE id = '$id'",
    )).single;

    setUp(() async {
      debit = await spend(10000);
      credit = await spend(-10000, account: cash, at: '2026-12-24T11:00:00Z');
      expect(await numbers(), [90000, 60000, 150000, 0]);
      expect(await transferOf(debit), [isNotNull]);
      await server.sync(token);
    });

    for (final (name, isDebit) in [('debit', true), ('credit', false)]) {
      test('takes both sides with it, asked for the $name', () async {
        final (id, other) = isDebit ? (debit, credit) : (credit, debit);
        final reply = await deleteBoth(id, other);

        expect(reply.status, 200, reason: '${reply.json}');
        expect(await numbers(), [100000, 50000, 150000, 0]);
        expect((await row(debit)).last, isTrue);
        expect((await row(credit)).last, isTrue);
        expect(
          await server.rows(
            'SELECT transaction_id::text, was, became '
            "FROM transaction_history WHERE field = 'deleted'",
          ),
          unorderedEquals([
            [debit, false, true],
            [credit, false, true],
          ]),
        );
      });
    }

    test('needs the side that the user has seen', () async {
      final third = await spend(1);

      for (final other in [null, third, debit, _unknownId]) {
        await expectRefused(
          'deleteTransaction',
          {'transactionId': debit, 'otherSideId': ?other},
          'invalidPayload',
          params: {'field': 'payload.otherSideId'},
        );
      }

      // One on its own has no other side.
      await expectRefused(
        'deleteTransaction',
        {'transactionId': third, 'otherSideId': debit},
        'invalidPayload',
        params: {'field': 'payload.otherSideId'},
      );
    });

    test('is deleted once, by a repeat and by two devices', () async {
      const command = '6c1d0e9f-2b3a-4c4d-8e5f-0a1b2c3d4e5f';
      final replies = await Future.wait([
        deleteBoth(debit, credit, command: command),
        deleteBoth(debit, credit, command: command),
        deleteBoth(credit, debit),
      ]);

      expect([for (final reply in replies) reply.status]..sort(), [
        200,
        anyOf(200, 422),
        422,
      ]);
      expect(await numbers(), [100000, 50000, 150000, 0]);
      expect(
        await server.rows(
          "SELECT 1 FROM transaction_history WHERE field = 'deleted'",
        ),
        hasLength(2),
      );
      await expectRefused('deleteTransaction', {
        'transactionId': credit,
        'otherSideId': debit,
      }, 'notFound');
    });

    test('leaves the balance that already has a side', () async {
      await enterBalance(90000);

      await deleteBoth(debit, credit);

      expect(await numbers(), [90000, 50000, 140000, 0]);
    });

    test('stays when a side is not deleted by hand', () async {
      for (final change in [
        "source = 'notification'",
        "status = 'hold'",
        "kind = 'discrepancy'",
      ]) {
        await server.rows(
          "UPDATE transactions SET $change WHERE id = '$credit'",
        );

        for (final (id, other) in [(debit, credit), (credit, debit)]) {
          await expectRefused(
            'deleteTransaction',
            {'transactionId': id, 'otherSideId': other},
            'invalidPayload',
            params: {'field': 'payload.transactionId'},
          );
        }

        await server.rows('''
          UPDATE transactions SET source = 'manual', status = 'posted',
            kind = 'everyday' WHERE id = '$credit'
        ''');
      }
    });

    test('entered again as it was stays two transactions', () async {
      await deleteBoth(debit, credit);

      // Whatever comes first, at any time of the day.
      final inflow = await spend(-10000, account: cash);
      final expense = await spend(10000, at: '2026-12-24T09:00:00Z');

      expect(await transferOf(inflow), [null]);
      expect(await transferOf(expense), [null]);
      expect(await numbers(), [90000, 60000, 150000, 0]);
    });

    test('entered again with another day, account or amount is one', () async {
      final savings = await createAccount('Box', 0);
      await deleteBoth(debit, credit);

      // Its day was wrong.
      await spend(10000, at: '2026-12-23T10:00:00Z');
      final onTime = await spend(-10000, account: cash);
      expect(await transferOf(onTime), [isNotNull]);

      // The one with the wrong day can also come last.
      await deleteBoth(
        (await server.rows('''
          SELECT o.id::text FROM transactions t JOIN transactions o
            ON o.transfer_id = t.transfer_id AND o.id <> t.id
          WHERE t.id = '$onTime'
        ''')).single.single!
            as String,
        onTime,
      );
      await spend(-10000, account: cash);
      final last = await spend(10000, at: '2026-12-22T10:00:00Z');
      expect(await transferOf(last), [isNotNull]);

      // Its account was.
      await spend(10000);
      final elsewhere = await spend(-10000, account: savings);
      expect(await transferOf(elsewhere), [isNotNull]);

      // Its amount was.
      await spend(9000);
      final less = await spend(-9000, account: cash);
      expect(await transferOf(less), [isNotNull]);
    });
  });

  test(
    'a reviewed one is corrected while it is everyday or "other large"',
    () async {
      for (final type in ['everyday', 'largeOther']) {
        final id = await spend(30000, intent: 'review');
        await server.rows(
          "UPDATE transactions SET assignment = '{\"type\": \"$type\"}' "
          "WHERE id = '$id'",
        );
        await server.rows("UPDATE review_items SET status = 'reviewed'");

        await edit(id, {'amount': _money(-25000)});
        expect((await row(id)).first, -25000);
        await delete(id);
        expect((await row(id)).last, isTrue);
      }

      expect(await numbers(), [100000, 50000, 150000, 0]);
    },
  );

  test('AC-180: "other income" is edited and deleted as it is', () async {
    final id = await spend(-30000, intent: 'review');
    await server.rows(
      "UPDATE transactions SET assignment = '{\"type\": \"otherIncome\"}' "
      "WHERE id = '$id'",
    );
    await server.rows("UPDATE review_items SET status = 'reviewed'");
    final before = await numbers();

    await edit(id, {'amount': _money(25000)});
    final after = await numbers();
    expect((await row(id)).first, 25000);
    expect(
      [for (final (index, value) in after.indexed) value - before[index]],
      [-5000, 0, -5000, 0],
    );
    expect(
      await server.rows(
        "SELECT assignment->>'type' FROM transactions WHERE id = '$id'",
      ),
      [
        ['otherIncome'],
      ],
    );

    await delete(id);
    expect((await row(id)).last, isTrue);
    expect(await numbers(), [100000, 50000, 150000, 0]);
  });
}
