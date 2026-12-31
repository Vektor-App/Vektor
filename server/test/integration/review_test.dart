import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _otherId = '5a4b3c2d-1e0f-4a9b-8c7d-6e5f4a3b2c1d';

typedef Json = Map<String, Object?>;

const _largeOther = {'type': 'largeOther'};
const _otherIncome = {'type': 'otherIncome'};
const _everyday = {'type': 'everyday'};
const _people = {'type': 'peopleUnexpected'};

Json _money(int euros) => {'minor': euros * 100, 'currency': 'EUR'};

/// 1000 is on the card since the morning of the 24th, the threshold is 200.
void main() {
  late AuthHarness server;
  late String token;
  late String card;

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> setUpUser(String token) async {
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    }, by: token);
    final account = await send('createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(1000),
    }, by: token);
    await send('updateSettings', {'setupStep': 'done'}, by: token);

    return (account! as Json)['accountId']! as String;
  }

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    card = await setUpUser(token);
    server.clock.advance(const Duration(hours: 12));
  });

  Future<String> lastTransaction() async {
    final rows = await server.rows(
      'SELECT id::text FROM transactions ORDER BY rev DESC LIMIT 1',
    );

    return rows.single.single! as String;
  }

  /// A record that waits; an expense is negative. Returns its id.
  Future<String> record(int euros, {String intent = 'review'}) async {
    server.clock.advance(const Duration(minutes: 1));
    await send('recordTransaction', {
      'accountId': card,
      'amount': _money(euros),
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': intent,
    });

    return lastTransaction();
  }

  /// The difference from what was counted waits. Returns its id.
  Future<String> recordBalance(int euros) async {
    server.clock.advance(const Duration(minutes: 1));
    await send('recordBalance', {
      'accountId': card,
      'amount': _money(euros),
      'kind': 'available',
      'at': server.clock.now().toIso8601String(),
    });

    return lastTransaction();
  }

  Future<List<Object?>> itemOf(String transaction) async => (await server.rows(
    "SELECT id::text, status FROM review_items "
    "WHERE transaction_id = '$transaction'",
  )).single;

  Future<Reply> markEveryday(String item, {String? by, String? id}) => server
      .command(by ?? token, 'markEveryday', {'reviewItemId': item}, id: id);

  Future<Reply> assign(
    String transaction,
    Json assignment, {
    String? by,
    bool isReview = true,
  }) => server.command(by ?? token, 'assign', {
    'transactionId': transaction,
    'assignment': assignment,
    if (isReview) 'expectStatus': 'waiting',
  });

  Future<void> applied(Future<Reply> sent) async {
    final reply = await sent;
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

  Future<Object?> assignmentOf(String transaction) async => (await server.rows(
    "SELECT assignment FROM transactions WHERE id = '$transaction'",
  )).single.single;

  Future<List<List<Object?>>> history(String transaction) => server.rows(
    'SELECT field, was, became FROM transaction_history '
    "WHERE transaction_id = '$transaction' ORDER BY rev",
  );

  Future<FeedView> feed() async {
    final reply = await server.sync(token, feedFor: '2026-12-24');

    return SyncBatch.fromJson(reply.json).feed!;
  }

  /// "Can spend", what was spent every day and what waits.
  Future<List<int>> numbers() async {
    final FeedView(:canSpend, :current) = await feed();

    return [
      canSpend.untilPayout.minor ~/ 100,
      current.everydaySpent!.minor ~/ 100,
      current.reviewCount,
    ];
  }

  test(
    'S-15e: "everyday" leaves the queue and is in the everyday spending',
    () async {
      final large = await record(-250);
      final [item, status] = await itemOf(large);
      expect(status, 'waiting');
      expect(await numbers(), [750, 250, 1]);

      await applied(markEveryday(item! as String));

      expect(await numbers(), [750, 250, 0]);
      expect((await itemOf(large)).last, 'reviewed');
      // It says only that this is decided, there is no purpose.
      expect(await assignmentOf(large), _everyday);
      expect(await history(large), [
        ['assignment', null, _everyday],
      ]);
    },
  );

  test('a large expense that is kept is not everyday spending', () async {
    final large = await record(-250);

    await applied(assign(large, _largeOther));

    expect(await numbers(), [750, 0, 0]);
    expect((await itemOf(large)).last, 'reviewed');
    expect(await assignmentOf(large), _largeOther);
    expect(await history(large), [
      ['assignment', null, _largeOther],
    ]);
  });

  test('an inflow that is kept is other income', () async {
    final inflow = await record(320);
    expect(await numbers(), [1320, -320, 1]);

    await refuses(
      () => assign(inflow, _largeOther),
      'invalidPayload',
      'payload.assignment',
    );
    await applied(assign(inflow, _otherIncome));

    expect(await numbers(), [1320, 0, 0]);
    expect(await assignmentOf(inflow), _otherIncome);
  });

  test('the difference of a balance is reviewed the same way', () async {
    final missing = await recordBalance(500);
    expect(await numbers(), [500, 500, 1]);
    await applied(assign(missing, _largeOther));
    expect(await numbers(), [500, 0, 0]);

    final found = await recordBalance(900);
    expect(await numbers(), [900, -400, 1]);
    await applied(assign(found, _otherIncome));
    expect(await numbers(), [900, 0, 0]);

    final spent = await recordBalance(600);
    await applied(markEveryday((await itemOf(spent)).first! as String));
    expect(await numbers(), [600, 300, 0]);
  });

  group('S-15b: an item reviewed twice', () {
    test('is decided by the first one', () async {
      final other = await server.token('anna', _password, deviceId: deviceB);
      final large = await record(-250);
      final item = (await itemOf(large)).first! as String;

      final replies = await Future.wait([
        markEveryday(item),
        assign(large, _largeOther, by: other),
      ]);

      expect([for (final reply in replies) reply.status]..sort(), [
        200,
        422,
      ], reason: '${[for (final reply in replies) reply.json]}');
      expect(
        replies.singleWhere((reply) => reply.status == 422),
        isError(422, 'alreadyReviewed', isEmpty),
      );
      expect(await history(large), hasLength(1));
      expect((await numbers()).last, 0);

      for (final again in [
        () => markEveryday(item),
        () => assign(large, _largeOther),
      ]) {
        await refuses(again, 'alreadyReviewed');
      }
    });

    test('by the same command is one change', () async {
      final item = (await itemOf(await record(-250))).first! as String;

      final first = await markEveryday(item, id: _otherId);
      expect(first.status, 200);
      expect((await markEveryday(item, id: _otherId)).json, first.json);
    });
  });

  test('what does not wait is not reviewed', () async {
    final everyday = await record(-30, intent: 'everyday');
    await refuses(() => assign(everyday, _largeOther), 'alreadyReviewed');

    final deleted = await record(-250);
    final item = (await itemOf(deleted)).first! as String;
    await send('deleteTransaction', {'transactionId': deleted});
    await refuses(() => markEveryday(item), 'alreadyReviewed');
    await refuses(() => assign(deleted, _largeOther), 'notFound');

    await refuses(() => markEveryday(_unknownId), 'notFound');
    await refuses(() => assign(_unknownId, _largeOther), 'notFound');
  });

  test('the queue of another user stays as it is', () async {
    final large = await record(-250);
    final item = (await itemOf(large)).first! as String;
    await server.createUser('boris', _password);
    final boris = await server.token('boris', _password);
    await setUpUser(boris);

    await refuses(() => markEveryday(item, by: boris), 'notFound');
    await refuses(() => assign(large, _largeOther, by: boris), 'notFound');
    expect((await itemOf(large)).last, 'waiting');
  });

  test('what does not suit it is refused', () async {
    final large = await record(-250);
    final inflow = await record(250);

    for (final (transaction, assignment) in [
      (large, _everyday),
      (large, _otherIncome),
      (large, {'type': 'payout', 'payoutId': _otherId}),
      (large, {'type': 'debt', 'recordId': _otherId}),
      (inflow, _largeOther),
      (inflow, _people),
      (inflow, {'type': 'eventSpend', 'itemId': _otherId}),
      (
        inflow,
        {'type': 'paymentPaid', 'itemId': _otherId, 'occurrence': '2026-12-08'},
      ),
    ]) {
      await refuses(
        () => assign(transaction, assignment),
        'invalidPayload',
        'payload.assignment',
      );
    }

    for (final assignment in [
      {'type': 'eventSpend', 'itemId': _otherId},
      {'type': 'paymentPaid', 'itemId': _otherId, 'occurrence': '2026-12-08'},
    ]) {
      await refuses(() => assign(large, assignment), 'notFound');
    }
  });

  /// Of a version that did not join the sides by itself.
  Future<void> transfer(String debit, String credit) => server.rows('''
    WITH t AS (
      INSERT INTO transfers (user_id, id, debit_tx, credit_tx, by_rule)
      SELECT user_id, '$_otherId', id, '$credit', false FROM transactions
      WHERE id = '$debit' RETURNING user_id, id
    )
    UPDATE transactions SET transfer_id = t.id FROM t
    WHERE transactions.id IN ('$debit', '$credit')
  ''');

  Future<Reply> unassign(String transaction, Json shown, {String? by}) =>
      server.command(by ?? token, 'unassign', {
        'transactionId': transaction,
        'assignment': shown,
      });

  test('a side of a transfer is not decided on its own', () async {
    final large = await record(-250);
    final credit = await record(10, intent: 'everyday');
    await transfer(large, credit);

    // Not an answer to what waits.
    await refuses(
      () => assign(large, _largeOther, isReview: false),
      'invalidPayload',
      'payload.transactionId',
    );
    // It waits already.
    await applied(unassign(large, _largeOther));
    expect((await itemOf(large)).last, 'waiting');
  });

  group('what an app without transfers says about one that waits', () {
    for (final (name, send) in [
      ('everyday', (String large, String item) => markEveryday(item)),
      ('large', (String large, String item) => assign(large, _largeOther)),
      (
        'other income',
        (String large, String item) => assign(large, {'type': 'otherIncome'}),
      ),
    ]) {
      test('makes it an own transfer: $name', () async {
        final large = await record(-250);
        final credit = await record(10, intent: 'everyday');
        await transfer(large, credit);
        final item = (await itemOf(large)).first! as String;

        await applied(send(large, item));

        expect(await server.rows('SELECT assignment FROM transfers'), [
          [
            {'type': 'ownTransfer'},
          ],
        ]);
        expect((await itemOf(large)).last, 'reviewed');
        // A second tap changes nothing.
        await refuses(() => send(large, item), 'alreadyReviewed');
        expect(await history(large), hasLength(1));
      });
    }
  });

  test('an item of another kind is not marked as everyday', () async {
    final large = await record(-250);

    for (final (kind, transaction) in [
      ('unrecognized', 'NULL'),
      ('duplicate', "'$large'"),
    ]) {
      await server.rows('''
        INSERT INTO review_items (user_id, id, kind, status, transaction_id)
        SELECT id, '$_otherId', '$kind', 'waiting', $transaction FROM users
      ''');

      await refuses(() => markEveryday(_otherId), 'notFound');
      await server.rows("DELETE FROM review_items WHERE id = '$_otherId'");
    }
  });

  test('a purpose of a ledger stays while its module is off', () async {
    final large = await record(-250);

    for (final purpose in [
      {'type': 'shared', 'expenseId': _otherId},
      {'type': 'settlement', 'settlementId': _otherId},
    ]) {
      await server.rows(
        "UPDATE transactions SET assignment = '${jsonEncode(purpose)}' "
        "WHERE id = '$large'",
      );
      await server.rows("UPDATE review_items SET status = 'reviewed'");

      for (final send in [
        () => assign(large, _largeOther, isReview: false),
        () => unassign(large, purpose),
      ]) {
        expect(
          await send(),
          isError(422, 'moduleDisabled', {'module': 'sharedExpenses'}),
        );
        expect(await assignmentOf(large), purpose);
      }
    }
  });

  group('a paid payment', () {
    late String rent;

    setUp(() async {
      await server.rows("UPDATE periods SET start_date = '2026-12-01'");

      Future<Object?> add(Json data) => send('addPlanItem', {
        'kind': data['type'],
        'data': data,
        'effectiveFrom': '2026-12-01',
      });
      await add({'type': 'incomeSchedule', 'day': 28, 'accountId': card});
      final added = await add({
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money(300),
        'frequency': {'type': 'everyPeriod', 'day': 8},
        'accountId': card,
      });
      rent = (added! as Json)['itemId']! as String;
    });

    Future<void> mark(String mark, [String? transaction]) =>
        send('markPayment', {
          'itemId': rent,
          'occurrence': '2026-12-08',
          'mark': mark,
          'transactionId': ?transaction,
        });

    Json paid() => {
      'type': 'paymentPaid',
      'itemId': rent,
      'occurrence': '2026-12-08',
    };

    test('is not paid any more when its transaction gets another '
        'purpose', () async {
      final large = await record(-300);
      await mark('paid', large);
      expect(await numbers(), [700, 0, 0]);
      await refuses(() => assign(large, _largeOther), 'alreadyReviewed');

      await applied(assign(large, _largeOther, isReview: false));

      final payment = (await feed()).current.payments.single;
      expect(payment.mark, PaymentMark.unpaid);
      expect(payment.transactionId, isNull);
      expect(await server.rows('SELECT 1 FROM item_marks'), isEmpty);
      // The payment is ahead again.
      expect(await numbers(), [400, 0, 0]);
      expect(await history(large), [
        ['assignment', null, paid()],
        ['assignment', paid(), _largeOther],
      ]);
    });

    test('that is undone puts back what waited', () async {
      final large = await record(-300);
      await mark('paid', large);

      await mark('unpaid');

      expect((await itemOf(large)).last, 'waiting');
      expect(await assignmentOf(large), isNull);
      expect(await history(large), [
        ['assignment', null, paid()],
        ['assignment', paid(), null],
      ]);
    });

    test('that is undone leaves what was everyday before', () async {
      final first = await record(-300);
      await applied(markEveryday((await itemOf(first)).first! as String));
      final second = await record(-310);

      await mark('paid', first);
      // Another transaction lets the first one go.
      await mark('paid', second);
      expect(await assignmentOf(first), _everyday);
      expect((await itemOf(first)).last, 'reviewed');

      await mark('paid', first);
      await mark('unpaid');

      expect(await assignmentOf(first), _everyday);
      expect((await itemOf(first)).last, 'reviewed');
      expect((await itemOf(second)).last, 'waiting');
      expect(await numbers(), [90, 610, 1]);
    });
  });

  group('in a regular period', () {
    /// Of the plan.
    late String rent;
    late String gym;
    late String gift;
    late String savings;

    setUp(() async {
      await server.rows('''
        INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
          no_payout)
        SELECT id, '$_unknownId', '2026-12-01', '2026-12-01', 100000, false
        FROM users
      ''');
      await server.rows(
        "UPDATE periods SET kind = 'regular', payout_id = '$_unknownId', "
        "start_date = '2026-12-01'",
      );

      Future<String> add(Json data) async {
        final added = await send('addPlanItem', {
          'kind': data['type'],
          'data': data,
          'effectiveFrom': '2026-12-01',
        });

        return (added! as Json)['itemId']! as String;
      }

      Future<String> payment(String name, int amount, int day) => add({
        'type': 'mandatoryPayment',
        'name': name,
        'amount': _money(amount),
        'frequency': {'type': 'everyPeriod', 'day': day},
        'accountId': card,
      });

      savings =
          ((await send('createAccount', {
                    'name': 'Savings',
                    'type': 'savings',
                    'currencyRole': 'primary',
                    'balance': _money(500),
                  }))!
                  as Json)['accountId']!
              as String;
      await add({'type': 'incomeSchedule', 'day': 28, 'accountId': card});
      await add({'type': 'peopleLine', 'amount': _money(180)});
      rent = await payment('Rent', 300, 8);
      gym = await payment('Gym', 40, 10);
      gift = await add({
        'type': 'yearlyEvent',
        'name': 'Gift',
        'amount': _money(150),
        'date': '2026-12-20',
        'repeats': true,
      });
    });

    Json paid(String item, String day) => {
      'type': 'paymentPaid',
      'itemId': item,
      'occurrence': '2026-12-$day',
    };

    /// The marks of the rent and of the gym.
    Future<List<(PaymentMark, String?)>> payments() async => [
      for (final PaymentView(:mark, :transactionId)
          in (await feed()).current.payments)
        (mark, transactionId),
    ];

    const unpaid = (PaymentMark.unpaid, null);

    test('S-15: "for people" uses the line and then the reserve', () async {
      final large = await record(-250);
      expect((await feed()).current.reserve!.lineLeft.minor, 18000);

      await applied(assign(large, _people));

      final CurrentPeriodView(:reserve, :reviewCount, :everydaySpent) =
          (await feed()).current;
      expect(reviewCount, 0);
      expect(everydaySpent!.minor, 0);
      expect(reserve!.lineLeft.minor, 0);
      expect(reserve.expenses.single.transactionId, large);
      expect((await itemOf(large)).last, 'reviewed');
      expect(await history(large), [
        ['assignment', null, _people],
      ]);

      await applied(unassign(large, _people));

      expect((await feed()).current.reserve!.lineLeft.minor, 18000);
      expect((await itemOf(large)).last, 'waiting');
    });

    test('an expense of an event lowers what is expected for it', () async {
      Json spent() => {'type': 'eventSpend', 'itemId': gift};
      Future<int> expected() async => (await feed()).canSpend.terms
          .firstWhere((term) => term.kind == CanSpendTermKind.events)
          .amount
          .minor;
      final large = await record(-100);
      expect(await expected(), -15000);

      await applied(assign(large, spent()));

      expect(await expected(), -5000);
      expect((await itemOf(large)).last, 'reviewed');

      await applied(assign(large, _largeOther, isReview: false));

      expect(await expected(), -15000);
      expect((await history(large)).last, ['assignment', spent(), _largeOther]);
      // A payment is not an event.
      await refuses(
        () => assign(large, {
          'type': 'eventSpend',
          'itemId': rent,
        }, isReview: false),
        'notFound',
      );
    });

    test('a payment becomes paid, whatever it was for before', () async {
      final large = await record(-300);
      await applied(assign(large, paid(rent, '08')));

      expect(await payments(), [(PaymentMark.paid, large), unpaid]);
      expect((await itemOf(large)).last, 'reviewed');

      // The same one again changes nothing.
      final rev = (await feed()).rev;
      await applied(assign(large, paid(rent, '08'), isReview: false));
      expect((await feed()).rev, rev);

      await applied(assign(large, _people, isReview: false));
      expect(await payments(), [unpaid, unpaid]);

      await applied(assign(large, paid(gym, '10'), isReview: false));
      expect(await payments(), [unpaid, (PaymentMark.paid, large)]);

      await applied(assign(large, paid(rent, '08'), isReview: false));
      expect(await payments(), [(PaymentMark.paid, large), unpaid]);
      expect(await history(large), [
        ['assignment', null, paid(rent, '08')],
        ['assignment', paid(rent, '08'), _people],
        ['assignment', _people, paid(gym, '10')],
        ['assignment', paid(gym, '10'), paid(rent, '08')],
      ]);
    });

    test('a payment takes the place of a transfer with one side', () async {
      final large = await record(-300);
      final reply = await server.command(token, 'assign', {
        'transactionId': large,
        'assignment': {'type': 'ownTransfer'},
        'otherAccountId': savings,
        'expectStatus': 'waiting',
      });
      expect(reply.status, 200);
      expect(await server.rows('SELECT 1 FROM transfers'), hasLength(1));

      await applied(assign(large, paid(rent, '08'), isReview: false));

      expect(await server.rows('SELECT 1 FROM transfers'), isEmpty);
      expect(await payments(), [(PaymentMark.paid, large), unpaid]);
    });

    test('another transaction for the same payment takes its place', () async {
      final first = await record(-300);
      final second = await record(-310);
      await applied(assign(first, paid(rent, '08')));

      await applied(assign(second, paid(rent, '08')));

      expect(await payments(), [(PaymentMark.paid, second), unpaid]);
      expect((await itemOf(first)).last, 'waiting');
    });

    group('a payment that is undone', () {
      late String trip;

      /// What an expense of [account] was before it became the payment.
      Future<List<(String, Json, {String? other})>> purposes() async => [
        (card, _largeOther, other: null),
        (card, _people, other: null),
        (card, {'type': 'eventSpend', 'itemId': gift}, other: null),
        (card, paid(gym, '10'), other: null),
        (card, {'type': 'ownTransfer'}, other: savings),
        (savings, {'type': 'fromGoal', 'goalId': trip}, other: null),
      ];

      setUp(() async {
        final added = await send('addPlanItem', {
          'kind': 'goal',
          'data': {
            'type': 'goal',
            'name': 'Trip',
            'accountId': savings,
            'target': _money(2000),
            'kind': 'asap',
            'contribution': _money(10),
          },
          'effectiveFrom': '2026-12-01',
          'opening': _money(400),
        });
        trip = (added! as Json)['itemId']! as String;
      });

      // Neither of them has ever been in the queue.
      for (final euros in [-30, -300]) {
        test('sends an expense of $euros with another purpose to the '
            'review', () async {
          for (final (account, purpose, :other) in await purposes()) {
            for (final isReplaced in [false, true]) {
              final reason = '$purpose, $isReplaced';
              server.clock.advance(const Duration(minutes: 1));
              await send('recordTransaction', {
                'accountId': account,
                'amount': _money(euros),
                'occurredAt': server.clock.now().toIso8601String(),
                'intent': 'everyday',
              });
              final id = await lastTransaction();
              final reply = await server.command(token, 'assign', {
                'transactionId': id,
                'assignment': purpose,
                'otherAccountId': ?other,
              });
              expect(reply.status, 200, reason: '$reason ${reply.json}');
              await applied(assign(id, paid(rent, '08'), isReview: false));

              if (isReplaced) {
                await applied(
                  assign(
                    await record(-310, intent: 'everyday'),
                    paid(rent, '08'),
                    isReview: false,
                  ),
                );
              }
              await send('markPayment', {
                'itemId': rent,
                'occurrence': '2026-12-08',
                'mark': 'unpaid',
              });

              // Nothing is lost without a word.
              expect((await itemOf(id)).last, 'waiting', reason: reason);
              expect(await assignmentOf(id), isNull, reason: reason);
              expect(await history(id), [
                ['assignment', null, purpose],
                ['assignment', purpose, paid(rent, '08')],
                ['assignment', paid(rent, '08'), null],
              ], reason: reason);
              expect(await payments(), [unpaid, unpaid], reason: reason);
            }
          }
        });
      }

      test('leaves one that had no purpose as it was', () async {
        for (final euros in [-30, -300]) {
          final id = await record(euros, intent: 'everyday');
          await applied(assign(id, paid(rent, '08'), isReview: false));

          await applied(unassign(id, paid(rent, '08')));

          expect(await assignmentOf(id), isNull);
          expect(await server.rows('SELECT 1 FROM review_items'), isEmpty);
        }
      });
    });

    test('an expense in the second currency is nothing of the plan', () async {
      await send('updateSettings', {
        'modules': ['secondCurrency'],
        'secondCurrency': 'USD',
      });
      Json dollars(int amount) => {..._money(amount), 'currency': 'USD'};
      final created = await send('createAccount', {
        'name': 'Dollars',
        'type': 'everyday',
        'currencyRole': 'second',
        'balance': dollars(1000),
      });
      server.clock.advance(const Duration(minutes: 1));
      await send('recordTransaction', {
        'accountId': (created! as Json)['accountId'],
        'amount': dollars(-300),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
      });
      final id = await lastTransaction();

      for (final assignment in [
        _people,
        {'type': 'eventSpend', 'itemId': gift},
        paid(rent, '08'),
      ]) {
        await refuses(
          () => assign(id, assignment, isReview: false),
          'invalidPayload',
          'payload.assignment',
        );
      }

      await applied(assign(id, _largeOther, isReview: false));
    });

    test('only a payment of the period can be paid', () async {
      final large = await record(-300);

      await refuses(
        () => assign(large, {...paid(rent, '08'), 'occurrence': '2026-11-08'}),
        'closedPeriodsNotRewritten',
      );
      await refuses(
        () => assign(large, {...paid(rent, '08'), 'occurrence': '2027-03-08'}),
        'invalidPayload',
        'payload.assignment',
      );
      await refuses(() => assign(large, paid(gift, '20')), 'notFound');
    });

    test('a new expense can be recorded as paid', () async {
      server.clock.advance(const Duration(minutes: 1));
      final result = await send('recordTransaction', {
        'accountId': card,
        'amount': _money(-300),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'review',
        'assignment': paid(rent, '08'),
      });

      final id = (result! as Json)['transactionId'] as String?;
      expect(await payments(), [(PaymentMark.paid, id), unpaid]);
    });

    test('an inflow from the queue is the payout', () async {
      final inflow = await record(2000);

      await send('confirmPayout', {
        'expectedDate': '2026-12-28',
        'amount': _money(2000),
        'actualDate': '2026-12-24',
        'transactionId': inflow,
        'closingMarks': [
          for (final (item, day) in [(rent, '08'), (gym, '10'), (gift, '20')])
            {
              'item': {'itemId': item, 'occurrence': '2026-12-$day'},
              'mark': 'skipped',
            },
        ],
        'deviations': <Object?>[],
      });

      expect((await itemOf(inflow)).last, 'reviewed');
      expect(((await assignmentOf(inflow))! as Json)['type'], 'payout');
    });
  });

  group('a decision that is undone', () {
    test('waits again, whatever it was', () async {
      final large = await record(-250);
      final inflow = await record(320);
      final missing = await recordBalance(500);
      final before = await numbers();
      expect(before.last, 3);

      for (final (id, assignment) in [
        (large, _largeOther),
        (inflow, _otherIncome),
        (missing, _largeOther),
        (missing, _everyday),
      ]) {
        final item = (await itemOf(id)).first! as String;
        await applied(
          assignment == _everyday ? markEveryday(item) : assign(id, assignment),
        );
        expect((await numbers()).last, 2);

        await applied(unassign(id, assignment));

        expect(await numbers(), before);
        expect(await itemOf(id), [item, 'waiting']);
        expect(await assignmentOf(id), isNull);
        expect((await history(id)).last, ['assignment', assignment, null]);
      }

      // And can be decided again.
      await applied(assign(large, _largeOther));
    });

    test('waits again also after a payment that was undone', () async {
      final large = await record(-250);
      final item = (await itemOf(large)).first! as String;
      await applied(markEveryday(item));
      await applied(assign(large, _largeOther, isReview: false));

      await applied(unassign(large, _largeOther));

      expect(await assignmentOf(large), isNull);
      expect((await itemOf(large)).last, 'waiting');
    });

    test('once more changes nothing', () async {
      final large = await record(-250);
      await applied(assign(large, _largeOther));
      await applied(unassign(large, _largeOther));
      final rev = (await feed()).rev;

      await applied(unassign(large, _largeOther));

      expect((await feed()).rev, rev);
      expect(await history(large), hasLength(2));
    });

    test('is only the one that was shown', () async {
      final large = await record(-250);
      final item = (await itemOf(large)).first! as String;
      await applied(assign(large, _largeOther));
      // Another device has changed its mind.
      await applied(unassign(large, _largeOther));
      await applied(markEveryday(item));

      await refuses(() => unassign(large, _largeOther), 'alreadyReviewed');

      expect(await assignmentOf(large), _everyday);
    });

    test('is one of the review', () async {
      final everyday = await record(-30, intent: 'everyday');
      await refuses(() => unassign(everyday, _everyday), 'alreadyReviewed');
      // It has never been in the queue and is below the threshold.
      await applied(assign(everyday, _largeOther, isReview: false));
      await applied(unassign(everyday, _largeOther));
      expect(await assignmentOf(everyday), null);
      expect(
        await server.rows(
          "SELECT 1 FROM review_items WHERE transaction_id = '$everyday'",
        ),
        isEmpty,
      );

      final large = await record(-250);
      const payout = {'type': 'payout', 'payoutId': _otherId};
      await server.rows(
        "UPDATE transactions SET assignment = '${jsonEncode(payout)}' "
        "WHERE id = '$large'",
      );
      await server.rows("UPDATE review_items SET status = 'reviewed'");
      await refuses(
        () => unassign(large, payout),
        'invalidPayload',
        'payload.transactionId',
      );
      await refuses(() => unassign(large, _largeOther), 'alreadyReviewed');
    });

    test('is not of one merged into another', () async {
      final large = await record(-250);
      await applied(assign(large, _largeOther));
      final other = await record(-10, intent: 'everyday');
      await server.rows(
        "UPDATE transactions SET merged_into = '$large' WHERE id = '$other'",
      );

      await refuses(
        () => unassign(other, _largeOther),
        'invalidPayload',
        'payload.transactionId',
      );
      await applied(unassign(large, _largeOther));
    });

    test('is not of a deleted transaction or of another user', () async {
      final large = await record(-250);
      await applied(assign(large, _largeOther));
      await server.createUser('boris', _password);
      final boris = await server.token('boris', _password);
      await setUpUser(boris);
      await refuses(() => unassign(large, _largeOther, by: boris), 'notFound');

      await send('deleteTransaction', {'transactionId': large});
      await refuses(() => unassign(large, _largeOther), 'notFound');
    });
  });

  test('S-15a: the advice for a difference is right', () async {
    server.clock.advance(const Duration(minutes: 1));
    final between = server.clock.now();
    final missing = await recordBalance(500);
    Future<Object?> spend(DateTime at) {
      server.clock.advance(const Duration(minutes: 1));

      return send('recordTransaction', {
        'accountId': card,
        'amount': _money(-120),
        'occurredAt': at.toIso8601String(),
        'intent': 'everyday',
      });
    }

    Future<Object?> left() async => (await server.rows(
      "SELECT remaining FROM transactions WHERE id = '$missing'",
    )).single.single;

    // "Now" is after the balance.
    server.clock.advance(const Duration(minutes: 1));
    await spend(server.clock.now());
    expect(await left(), -50000);
    // Before the balance that was there first.
    await spend(between.subtract(const Duration(days: 1)));
    expect(await left(), -50000);
    // When it was paid.
    await spend(between);
    expect(await left(), -38000);
  });

  test('the same purpose again changes nothing', () async {
    final large = await record(-250);
    await applied(assign(large, _largeOther));
    final rev = (await feed()).rev;

    await applied(assign(large, _largeOther, isReview: false));

    expect((await feed()).rev, rev);
    expect(await history(large), hasLength(1));
  });
}
