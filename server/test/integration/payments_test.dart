import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';

typedef Json = Map<String, Object?>;

Json _money(int euros) => {'minor': euros * 100, 'currency': 'EUR'};

/// The open period is from December 1 to the payout of the 28th. Today is the
/// 24th, 1000 is on the card.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String rent;

  Future<Object?> result(String type, Json payload, {String? id}) async {
    final reply = await server.command(token, type, payload, id: id);
    expect(reply.status, 200, reason: '${reply.json}');

    return reply.json!['result'];
  }

  Json payment(int dayOfMonth) => {
    'type': 'mandatoryPayment',
    'name': 'Rent',
    'amount': _money(300),
    'frequency': {'type': 'everyPeriod', 'day': dayOfMonth},
    'accountId': card,
  };

  Future<String> add(Json data) async {
    final added = await result('addPlanItem', {
      'kind': data['type'],
      'data': data,
      'effectiveFrom': '2026-12-01',
    });

    return (added! as Json)['itemId']! as String;
  }

  Future<void> moveRent(int dayOfMonth) => result('revisePlanItem', {
    'itemId': rent,
    'data': payment(dayOfMonth),
    'effectiveFrom': '2026-12-02',
    'reason': 'Moved',
  });

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await result('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    });
    final account = await result('createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(1000),
    });
    card = (account! as Json)['accountId']! as String;
    await result('updateSettings', {'setupStep': 'done'});
    await server.rows("UPDATE periods SET start_date = '2026-12-01'");
    await add({'type': 'incomeSchedule', 'day': 28, 'accountId': card});
    rent = await add(payment(8));
    server.clock.advance(const Duration(hours: 12));
  });

  /// An expense after the balance of the account.
  Future<String> spend(int euros, {String intent = 'everyday'}) async {
    server.clock.advance(const Duration(minutes: 1));
    await result('recordTransaction', {
      'accountId': card,
      'amount': _money(-euros),
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': intent,
    });
    final ids = await server.rows(
      'SELECT id::text FROM transactions ORDER BY occurred_at DESC LIMIT 1',
    );

    return ids.single.single! as String;
  }

  Future<Reply> mark(
    String mark, {
    String occurrence = '2026-12-08',
    String? item,
    String? transactionId,
    String? id,
  }) => server.command(token, 'markPayment', {
    'itemId': item ?? rent,
    'occurrence': occurrence,
    'mark': mark,
    'transactionId': ?transactionId,
  }, id: id);

  Future<void> marked(
    String kind, {
    String occurrence = '2026-12-08',
    String? transactionId,
  }) async {
    final reply = await mark(
      kind,
      occurrence: occurrence,
      transactionId: transactionId,
    );
    expect(reply.status, 200, reason: '${reply.json}');
    expect(reply.json!['result'], isNull);
  }

  Future<void> refuses(
    Future<Reply> Function() send,
    String code, [
    String? field,
  ]) async {
    // Any request moves the last use of the session.
    await server.sync(token);
    final before = await server.dump();
    expect(
      await send(),
      isError(422, code, field == null ? isEmpty : {'field': field}),
    );
    expect(await server.dump(), before);
  }

  Future<SyncBatch> sync({int since = 0, String feedFor = '2026-12-24'}) async {
    final reply = await server.sync(token, since: since, feedFor: feedFor);
    expect(reply.status, 200);

    return SyncBatch.fromJson(reply.json);
  }

  Future<FeedView> feed([String feedFor = '2026-12-24']) async =>
      (await sync(feedFor: feedFor)).feed!;

  /// "Can spend" until the payout, in euros.
  Future<num> canSpend() async =>
      (await feed()).canSpend.untilPayout.minor / 100;

  Future<List<List<Object?>>> marks() => server.rows(
    'SELECT occurrence::text, mark, transaction_id::text, '
    'period_id IS NOT NULL FROM item_marks ORDER BY occurrence',
  );

  Future<Object?> assignment(String transaction) async => (await server.rows(
    "SELECT assignment FROM transactions WHERE id = '$transaction'",
  )).single.single;

  Future<Object?> review(String transaction) async => (await server.rows(
    "SELECT status FROM review_items WHERE transaction_id = '$transaction'",
  )).single.single;

  Json paid(String occurrence) => {
    'type': 'paymentPaid',
    'itemId': rent,
    'occurrence': occurrence,
  };

  test('a payment is subtracted until it is marked', () async {
    expect(await canSpend(), 700);

    for (final kind in ['paid', 'skipped', 'outside']) {
      await marked(kind);
      expect(await canSpend(), 1000, reason: kind);
      final PaymentView(:itemId, :mark) =
          (await feed()).current.payments.single;
      expect((itemId, mark.name), (rent, kind));

      await marked('unpaid');
      expect(await canSpend(), 700, reason: kind);
      expect((await feed()).current.payments.single.mark, PaymentMark.unpaid);
    }

    // The other devices get the row, then its deletion.
    final since = (await sync()).rev;
    await marked('paid');
    final change = (await sync(since: since)).changes.single;
    expect((change.entity, change.op), ('item_marks', ChangeOp.upsert));
    expect(change.row, {
      'id': change.id,
      'item_id': rent,
      'occurrence': '2026-12-08',
      'period_id': isA<String>(),
      'mark': 'paid',
      'transaction_id': null,
      'carried_to': null,
      'marked_at': '2026-12-24T12:00:00.000Z',
    });

    await marked('unpaid');
    final deleted = (await sync(since: since)).changes.single;
    expect((deleted.id, deleted.op), (change.id, ChangeOp.delete));
  });

  test('the suggested transaction becomes the payment', () async {
    final transaction = await spend(290, intent: 'review');
    await server.rows("UPDATE transactions SET occurred_on = '2026-12-10'");
    await server.rows('UPDATE users SET rev = rev + 1');
    expect(await review(transaction), 'waiting');

    final before = await feed();
    final match = before.suggestions.single as PaymentMatch;
    expect(match.transactionId, transaction);
    expect(before.canSpend.untilPayout.minor, 41000);
    expect(before.current.everydaySpent!.minor, 29000);
    expect(before.current.reviewCount, 1);

    await marked(
      'paid',
      occurrence: '${match.occurrence}',
      transactionId: match.transactionId,
    );

    final after = await feed();
    expect(after.suggestions, isEmpty);
    expect(after.canSpend.untilPayout.minor, 71000);
    expect(after.current.everydaySpent!.minor, 0);
    expect(after.current.reviewCount, 0);
    expect(after.current.payments.single.transactionId, transaction);
    expect(await assignment(transaction), paid('2026-12-08'));
    expect(await review(transaction), 'reviewed');

    // Brought back: the transaction waits again and is suggested again.
    await marked('unpaid');
    expect(
      (await feed()).toJson()..remove('rev'),
      before.toJson()..remove('rev'),
    );
    expect(await assignment(transaction), isNull);
    expect(await review(transaction), 'waiting');
  });

  test('a payment moved to another day keeps its only mark', () async {
    await marked('paid');
    await moveRent(20);
    expect(await canSpend(), 1000);
    expect(
      '${(await feed()).current.payments.single.occurrence}',
      '2026-12-20',
    );

    await marked('skipped', occurrence: '2026-12-20');
    expect(await marks(), [
      ['2026-12-08', 'skipped', null, true],
    ]);
    expect((await feed()).current.payments.single.mark, PaymentMark.skipped);
    expect(await canSpend(), 1000);

    await marked('unpaid', occurrence: '2026-12-20');
    expect(await marks(), isEmpty);
    expect(await canSpend(), 700);
  });

  test('a device that has the old day marks the same payment', () async {
    await moveRent(20);
    final transaction = await spend(300);

    await marked('paid', transactionId: transaction);

    // The date is that of the payment now.
    expect(await marks(), [
      ['2026-12-20', 'paid', transaction, true],
    ]);
    expect(await assignment(transaction), paid('2026-12-20'));
  });

  test('a repeated command and a second device change nothing', () async {
    final transaction = await spend(300);
    const id = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';

    final first = await mark('paid', transactionId: transaction, id: id);
    expect(first.status, 200);
    final rev = (await sync()).rev;
    final repeated = await mark('paid', transactionId: transaction, id: id);
    expect(repeated.json, first.json);

    // Another device, also one that does not know the transaction.
    await marked('paid', transactionId: transaction);
    await marked('paid');
    expect((await sync()).rev, rev);
    expect(await marks(), [
      ['2026-12-08', 'paid', transaction, true],
    ]);

    await marked('unpaid');
    final left = (await sync()).rev;
    await marked('unpaid');
    expect((await sync()).rev, left);
  });

  test('another mark lets the transaction go', () async {
    final first = await spend(300);
    final second = await spend(310);

    await marked('paid', transactionId: first);
    await marked('paid', transactionId: second);
    expect(await assignment(first), isNull);
    expect(await assignment(second), paid('2026-12-08'));

    await marked('skipped');
    expect(await assignment(second), isNull);
    expect(await marks(), [
      ['2026-12-08', 'skipped', null, true],
    ]);

    // A skipped payment that was paid after all, by hand.
    await marked('paid');
    expect(await marks(), [
      ['2026-12-08', 'paid', null, true],
    ]);
  });

  test('a transaction pays one payment only', () async {
    final gym = await add({...payment(10), 'name': 'Gym'});
    final transaction = await spend(300);
    await marked('paid', transactionId: transaction);

    await refuses(
      () => mark(
        'paid',
        item: gym,
        occurrence: '2026-12-10',
        transactionId: transaction,
      ),
      'alreadyReviewed',
    );
    // The other payment is not offered it either.
    expect((await feed()).suggestions, isEmpty);
  });

  test('a transaction that cannot be the payment is refused', () async {
    final transaction = await spend(300);

    Future<void> refusesAfter(
      String change,
      String code, [
      String? field,
    ]) async {
      await server.rows('UPDATE transactions SET $change');
      await refuses(
        () => mark('paid', transactionId: transaction),
        code,
        field,
      );
    }

    await refuses(() => mark('paid', transactionId: _unknownId), 'notFound');
    await refusesAfter('deleted_at = now()', 'notFound');
    await refusesAfter("deleted_at = NULL, status = 'cancelled'", 'notFound');
    await refusesAfter(
      '''status = 'posted', assignment = '{"type": "largeOther"}' ''',
      'alreadyReviewed',
    );
    await refusesAfter(
      'assignment = NULL, amount = 30000',
      'invalidPayload',
      'payload.transactionId',
    );

    // One side of a transfer, whatever it is.
    await server.rows('''
      INSERT INTO transfers (user_id, id, debit_tx, assignment, by_rule)
      SELECT id, '$_unknownId', '$transaction', '{"type": "everyday"}', false
      FROM users
    ''');
    await refusesAfter(
      "amount = -30000, transfer_id = '$_unknownId'",
      'alreadyReviewed',
    );

    await server.rows('''
      UPDATE transactions
      SET transfer_id = NULL, assignment = '{"type": "everyday"}'
    ''');
    await marked('paid', transactionId: transaction);
  });

  test('the amount may be more than the plan and than the balance', () async {
    final transaction = await spend(1200);

    await marked('paid', transactionId: transaction);

    expect(await canSpend(), -200);
    expect((await feed()).current.everydaySpent!.minor, 0);
  });

  test('only a payment on one of its dates can be marked', () async {
    final line = await add({'type': 'everydaySpending', 'amount': _money(900)});

    await refuses(() => mark('paid', item: _unknownId), 'notFound');
    await refuses(() => mark('paid', item: line), 'notFound');

    final tax = await add({
      ...payment(8),
      'frequency': {
        'type': 'specificDates',
        'dates': ['2026-12-10'],
      },
    });

    for (final (item, occurrence) in [
      (rent, '2027-02-08'),
      (tax, '2026-12-09'),
    ]) {
      await refuses(
        () => mark('paid', item: item, occurrence: occurrence),
        'invalidPayload',
        'payload.occurrence',
      );
    }
  });

  test('closed periods stay as they are', () async {
    await marked('skipped');
    await server.rows("UPDATE periods SET start_date = '2026-12-09'");

    for (final kind in ['unpaid', 'paid']) {
      await refuses(() => mark(kind), 'closedPeriodsNotRewritten');
    }
  });

  test('before the end of the setup nothing can be marked', () async {
    await server.rows('DELETE FROM periods');

    for (final occurrence in ['2026-12-08', '2027-01-08']) {
      await refuses(
        () => mark('paid', occurrence: occurrence),
        'invalidPayload',
        'payload.occurrence',
      );
    }
  });

  test('a payment of the next period can only be paid, and late', () async {
    const next = '2027-01-08';
    await refuses(
      () => mark('paid', occurrence: next),
      'invalidPayload',
      'payload.occurrence',
    );

    // The payout of December 28 has not come.
    server.clock.advance(const Duration(days: 5));

    for (final kind in ['skipped', 'outside']) {
      await refuses(
        () => mark(kind, occurrence: next),
        'invalidPayload',
        'payload.mark',
      );
    }

    await marked('paid', occurrence: next);
    expect(await marks(), [
      [next, 'paid', null, false],
    ]);
    final view = await feed('2026-12-29');
    expect(view.canSpend.delayed, isTrue);
    expect(
      [for (final payment in view.current.payments) payment.mark],
      [PaymentMark.unpaid, PaymentMark.paid],
    );

    await marked('unpaid', occurrence: next);
    expect(await marks(), isEmpty);
  });

  test('a mark stays when the payout date moves before the payment', () async {
    await moveRent(20);
    await marked('paid', occurrence: '2026-12-20');
    await server.rows("UPDATE periods SET next_expected_date = '2027-01-01'");
    await moveRent(26);
    await server.rows("UPDATE periods SET next_expected_date = '2026-12-25'");
    await server.rows('UPDATE users SET rev = rev + 1');

    expect((await feed()).current.payments.single.mark, PaymentMark.paid);

    await marked('unpaid', occurrence: '2026-12-26');
    expect(await marks(), isEmpty);
    expect((await feed()).current.payments, isEmpty);
  });

  test('the forecast has the payments and names come from the plan', () async {
    await add({
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _money(2000)},
    });

    final batch = await sync();
    final payouts = batch.feed!.payouts;
    expect(payouts, hasLength(12));

    for (final payout in payouts) {
      final PayoutDeduction(:kind, :amount, :items) = payout.deductions.single;
      expect((kind, amount.minor), (PayoutDeductionKind.payments, -30000));
      expect(items.single.id, rent);
    }

    final names = [
      for (final change in batch.changes)
        if (change.entity == 'plan_versions' && change.row!['item_id'] == rent)
          (change.row!['data']! as Json)['name'],
    ];
    expect(names, ['Rent']);
  });
}
