import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';

typedef Json = Map<String, Object?>;

const _cushion = {'type': 'cushion'};
const _own = {'type': 'ownTransfer'};
const _everyday = {'type': 'everyday'};
const _largeOther = {'type': 'largeOther'};

Json _money(int euros, [String currency = 'EUR']) => {
  'minor': euros * 100,
  'currency': currency,
};

Json _pot(String id) => {'type': 'goal', 'itemId': id};

Json _toSavings(List<(Json, int)> splits) => {
  'type': 'toSavings',
  'splits': [
    for (final (target, euros) in splits)
      {'target': target, 'amount': _money(euros)},
  ],
};

Json _fromGoal(String id) => {'type': 'fromGoal', 'goalId': id};

Json _field(String name) => {'field': 'payload.$name'};

/// 1000 is on the card, 500 in cash and 1000 on the savings account since the
/// morning of December 24, the threshold is 200. The period began on the 1st.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String cash;
  late String savings;

  /// Two goals and the cushion, all on the savings account.
  late String trip;
  late String bike;
  late String cushion;

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> createAccount(
    String name,
    String type,
    int euros, {
    String? by,
    String role = 'primary',
    String currency = 'EUR',
  }) async {
    final result = await send('createAccount', {
      'name': name,
      'type': type,
      'currencyRole': role,
      'balance': _money(euros, currency),
    }, by: by);

    return (result! as Json)['accountId']! as String;
  }

  Json goal(String name, {String? account, String? date}) => {
    'type': 'goal',
    'name': name,
    'accountId': account ?? savings,
    'target': _money(2000),
    'kind': date == null ? 'asap' : 'byDate',
    'date': ?date,
    if (date == null) 'contribution': _money(100),
  };

  Json cushionData() => {
    'type': 'cushion',
    'accountId': savings,
    'size': _money(3000),
    'contribution': _money(100),
  };

  Future<Reply> add(Json data, {String? by}) => server.command(
    by ?? token,
    'addPlanItem',
    {'kind': data['type'], 'data': data, 'effectiveFrom': '2026-12-24'},
  );

  Future<String> added(Json data, {String? by}) async {
    final reply = await add(data, by: by);
    expect(reply.status, 200, reason: '${reply.json}');

    return (reply.json!['result']! as Json)['itemId']! as String;
  }

  Future<String> newUser(String login) async {
    await server.createUser(login, _password);
    final token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    }, by: token);

    return token;
  }

  setUp(() async {
    server = await AuthHarness.start();
    token = await newUser('anna');
    card = await createAccount('Card', 'everyday', 1000);
    cash = await createAccount('Cash', 'everyday', 500);
    savings = await createAccount('Savings', 'savings', 1000);
    await send('updateSettings', {'setupStep': 'done'});
    await server.rows("UPDATE periods SET start_date = '2026-12-01'");
    trip = await added(goal('Trip'));
    bike = await added(goal('Bike'));
    cushion = await added(cushionData());
    server.clock.advance(const Duration(hours: 12));
  });

  Json entry(String account, int euros, String intent) => {
    'accountId': account,
    'amount': _money(euros),
    'occurredAt': server.clock.now().toIso8601String(),
    'intent': intent,
  };

  Future<Set<String>> transactions() async => {
    for (final row in await server.rows('SELECT id::text FROM transactions'))
      row.single! as String,
  };

  /// The id of the transaction that [send] records, a minute later than the one
  /// before.
  Future<String> recording(Future<Object?> Function() send) async {
    server.clock.advance(const Duration(minutes: 1));
    final before = await transactions();
    await send();

    return (await transactions()).difference(before).single;
  }

  /// One that the user wants to review. An expense is negative.
  Future<String> record(String account, int euros) => recording(
    () => send('recordTransaction', entry(account, euros, 'review')),
  );

  /// One that the user calls everyday.
  Future<String> spend(String account, int euros) => recording(
    () => send('recordTransaction', entry(account, euros, 'everyday')),
  );

  Future<String> enterBalance(String account, int euros) => recording(
    () => send('recordBalance', {
      'accountId': account,
      'amount': _money(euros),
      'kind': 'available',
      'at': server.clock.now().toIso8601String(),
    }),
  );

  Future<Reply> assign(
    String transaction,
    Json assignment, {
    String? other,
    bool isReview = false,
    String? by,
  }) => server.command(by ?? token, 'assign', {
    'transactionId': transaction,
    'assignment': assignment,
    if (isReview) 'expectStatus': 'waiting',
    'otherAccountId': ?other,
  });

  Future<Reply> unassign(String transaction, Json shown) => server.command(
    token,
    'unassign',
    {'transactionId': transaction, 'assignment': shown},
  );

  Future<void> applied(Future<Reply> sent) async {
    final reply = await sent;
    expect(reply.status, 200, reason: '${reply.json}');
  }

  Future<void> refuses(
    Future<Reply> Function() send,
    String code, [
    Object params = isEmpty,
  ]) async {
    // Any request moves the last use of the session.
    await server.sync(token);
    final before = await server.dump();
    expect(await send(), isError(422, code, params));
    expect(await server.dump(), before);
  }

  Future<String> saveRule({
    int euros = 100,
    Json target = _cushion,
    String? from,
    String? id,
  }) async {
    final result = await send('saveTransferRule', {
      'ruleId': ?id,
      'toAccountId': savings,
      'fromAccountId': ?from,
      'amount': _money(euros),
      'target': target,
    });

    return (result! as Json)['ruleId']! as String;
  }

  Future<FeedView> feed() async =>
      SyncBatch.fromJson((await server.sync(token, feedFor: '2026-12-24')).json)
          .feed!;

  /// What is in the cushion, the trip and the bike.
  Future<List<int>> saved() async {
    final views = (await feed()).savings;

    return [
      for (final id in [cushion, trip, bike])
        views.singleWhere((view) => view.itemId == id).accumulated.minor ~/ 100,
    ];
  }

  /// What is in one pot.
  Future<int> savedIn(String id) async =>
      (await feed()).savings
          .singleWhere((view) => view.itemId == id)
          .accumulated
          .minor ~/
      100;

  /// The balances of the card, the cash and the savings, what was spent every
  /// day and what waits.
  Future<List<int>> numbers() async {
    final current = (await feed()).current;

    return [
      for (final id in [card, cash, savings])
        current.balances
                .singleWhere((balance) => balance.accountId == id)
                .available
                .minor ~/
            100,
      current.everydaySpent!.minor ~/ 100,
      current.reviewCount,
    ];
  }

  Future<List<SetAsideByRule>> byRule() async =>
      (await feed()).warnings.whereType<SetAsideByRule>().toList();

  /// The debit, the credit, the assignment and whether a rule has set it.
  Future<List<List<Object?>>> transfers() => server.rows(
    'SELECT debit_tx::text, credit_tx::text, assignment, by_rule '
    'FROM transfers ORDER BY rev',
  );

  /// Of the assignment: "was → became".
  Future<List<List<Object?>>> history(String transaction) => server.rows(
    'SELECT was, became FROM transaction_history '
    "WHERE transaction_id = '$transaction' AND field = 'assignment' "
    'ORDER BY rev',
  );

  Future<List<List<Object?>>> events() => server.rows(
    'SELECT kind, amount / 100, was / 100, became / 100 FROM savings_events '
    'ORDER BY rev',
  );

  Future<void> deposit(Json target, int euros) async => applied(
    assign(await record(savings, euros), _toSavings([(target, euros)])),
  );

  test('S-7a: a pot needs a savings account', () async {
    final boris = await newUser('boris');
    final only = await createAccount('Card', 'everyday', 100, by: boris);

    for (final data in [
      goal('Trip', account: only),
      goal('Trip', account: _unknownId),
      {...cushionData(), 'accountId': only},
    ]) {
      await refuses(() => add(data, by: boris), 'needsSavingsAccount');
    }

    final first = await createAccount('Savings', 'savings', 0, by: boris);
    await added(goal('Trip', account: first), by: boris);
  });

  test('S-7j: a goal date in the past saves nothing', () async {
    await refuses(
      () => add(goal('Late', date: '2026-12-23')),
      'goalDateInPast',
    );
    final late = await added(goal('Late', date: '2026-12-24'));

    Future<Reply> revise(Json data) => server.command(token, 'revisePlanItem', {
      'itemId': late,
      'data': data,
      'effectiveFrom': '2026-12-24',
      'reason': 'x',
    });

    await refuses(
      () => revise(goal('Late', date: '2026-12-20')),
      'goalDateInPast',
    );

    // Its date is over: the rest can still be corrected.
    server.clock.advance(const Duration(days: 2));
    await applied(revise(goal('Renamed', date: '2026-12-24')));
  });

  group('S-7g: a transfer between own accounts', () {
    test('is one event, also below the threshold', () async {
      final debit = await spend(card, -100);
      expect(await numbers(), [900, 500, 1000, 100, 0]);

      final credit = await spend(cash, 100);

      expect(await numbers(), [900, 600, 1000, 0, 0]);
      expect(await transfers(), [
        [debit, credit, _own, false],
      ]);

      for (final id in [debit, credit]) {
        expect(await history(id), [
          [null, _own],
        ]);
      }
    });

    test('takes the side that waits out of the queue', () async {
      final debit = await record(card, -500);
      expect(await numbers(), [500, 500, 1000, 500, 1]);

      await record(cash, 500);

      expect(await numbers(), [500, 1000, 1000, 0, 0]);
      // Without the transfer there is nothing to go back to.
      await applied(unassign(debit, _own));
      expect((await transfers()).single[2], _own);
      expect(await numbers(), [500, 1000, 1000, 0, 0]);
    });

    test('replaces "everyday" that the user has said', () async {
      final debit = await record(card, -500);
      final item = (await server.rows('SELECT id::text FROM review_items'))
          .single
          .single;
      await send('markEveryday', {'reviewItemId': item});

      await spend(cash, 500);

      expect(await numbers(), [500, 1000, 1000, 0, 0]);
      expect(await history(debit), [
        [null, _everyday],
        [_everyday, _own],
      ]);
      await applied(unassign(debit, _own));
      expect((await numbers()).last, 0);
    });

    test('without a pair is an ordinary expense', () async {
      await spend(card, -100);
      await record(card, -500);

      expect(await numbers(), [400, 500, 1000, 600, 1]);
      expect(await transfers(), isEmpty);
    });

    test('to a savings account without a rule waits for a pot', () async {
      final debit = await spend(card, -500);
      final credit = await record(savings, 500);

      expect(await numbers(), [500, 500, 1500, 0, 1]);
      expect(await transfers(), [
        [debit, credit, null, false],
      ]);

      final splits = _toSavings([(_pot(trip), 500)]);
      await applied(assign(debit, splits, isReview: true));
      // The item is that of both sides.
      await refuses(
        () => assign(credit, _own, isReview: true),
        'alreadyReviewed',
      );
      expect(await numbers(), [500, 500, 1500, 0, 0]);
      expect(await saved(), [0, 500, 0]);

      // A decision of the review waits there again.
      await applied(unassign(credit, splits));
      expect(await numbers(), [500, 500, 1500, 0, 1]);
      expect(await saved(), [0, 0, 0]);
    });

    test('is one item of the queue', () async {
      await record(card, -500);
      final credit = await record(savings, 500);
      expect((await numbers()).last, 1);

      final splits = _toSavings([(_cushion, 500)]);
      await applied(assign(credit, splits));
      await applied(unassign(credit, splits));
      expect((await numbers()).last, 1);
    });

    test('to a savings account waits from the threshold on', () async {
      await record(card, -199);
      final credit = await record(savings, 199);
      expect(await numbers(), [801, 500, 1199, 0, 0]);
      await applied(assign(credit, _toSavings([(_cushion, 199)])));
      expect(await saved(), [199, 0, 0]);

      await spend(card, -200);
      await spend(savings, 200);
      expect(await numbers(), [601, 500, 1399, 0, 1]);
    });

    test('is only of what has no other purpose', () async {
      final expense = await record(card, -500);
      await applied(assign(expense, _largeOther));
      await record(cash, 500);

      expect(await transfers(), isEmpty);
      expect((await numbers()).last, 1);
    });

    test('is not an expense', () async {
      final debit = await spend(card, -100);
      await spend(cash, 100);

      await refuses(
        () => assign(debit, _largeOther),
        'invalidPayload',
        _field('transactionId'),
      );
    });
  });

  group('S-7g: a rule', () {
    Future<List<List<Object?>>> sides() =>
        server.rows('SELECT debit_tx, credit_tx FROM transfers');

    test('that was changed meanwhile leaves what is set aside', () async {
      final id = await saveRule();
      await record(savings, 100);
      await saveRule(id: id, target: _pot(trip));

      await record(card, -100);

      expect(await saved(), [100, 0, 0]);
      expect((await sides()).single, [isNotNull, isNotNull]);
    });

    for (final isForAny in [true, false]) {
      test('is weaker than "everyday" in the review: '
          '${isForAny ? 'any account' : 'its account'}', () async {
        final debit = await record(card, -100);
        final [[item]] = await server.rows(
          "SELECT id::text FROM review_items WHERE status = 'waiting'",
        );
        await send('markEveryday', {'reviewItemId': item});
        // Before the answer, one that names the account would take the expense.
        await saveRule(from: isForAny ? null : card);

        await record(savings, 100);

        // The inflow alone fits the first one.
        expect(await saved(), [if (isForAny) 100 else 0, 0, 0]);
        expect(
          [for (final transfer in await sides()) transfer.first],
          [if (isForAny) isNull],
        );
        expect((await numbers())[3], 100);
        expect(
          await server.rows(
            "SELECT transfer_id FROM transactions WHERE id = '$debit'",
          ),
          [
            [isNull],
          ],
        );
      });
    }

    test('leaves an answered expense and takes the other one', () async {
      final at = server.clock.now().subtract(const Duration(days: 1));
      final waiting = await recording(
        () => send('recordTransaction', {
          ...entry(card, -300, 'review'),
          'occurredAt': at.toIso8601String(),
        }),
      );
      // Nearer to the inflow.
      final answered = await record(card, -300);
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE transaction_id = '$answered'",
      );
      await send('markEveryday', {'reviewItemId': item});
      await saveRule(euros: 300, from: card, target: _pot(trip));

      final credit = await record(savings, 300);

      expect(await saved(), [0, 300, 0]);
      expect(await transfers(), [
        [
          waiting,
          credit,
          _toSavings([(_pot(trip), 300)]),
          true,
        ],
      ]);
      expect((await numbers()).skip(3), [300, 0]);
    });

    test('that has taken the expense alone waits for its inflow', () async {
      final answered = await record(card, -100);
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE transaction_id = '$answered'",
      );
      await send('markEveryday', {'reviewItemId': item});
      await saveRule(from: card);
      final at = server.clock.now().subtract(const Duration(days: 1));
      final debit = await recording(
        () => send('recordTransaction', {
          ...entry(card, -100, 'review'),
          'occurredAt': at.toIso8601String(),
        }),
      );
      expect((await transfers()).single.take(2), [debit, null]);

      final credit = await record(savings, 100);

      expect(await saved(), [100, 0, 0]);
      expect((await transfers()).single.take(2), [debit, credit]);
      expect((await numbers())[3], 100);
    });

    test('that fits the other expense only takes that one', () async {
      final waiting = await recording(
        () => send('recordTransaction', {
          ...entry(card, -100, 'review'),
          'occurredAt': server.clock
              .now()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
        }),
      );
      final answered = await record(cash, -100);
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE transaction_id = '$answered'",
      );
      await send('markEveryday', {'reviewItemId': item});
      await saveRule(from: card);

      final credit = await record(savings, 100);

      expect((await transfers()).single.take(2), [waiting, credit]);
      expect(await saved(), [100, 0, 0]);
    });

    final splits = _toSavings([(_cushion, 100)]);

    test('assigns a merged transfer once', () async {
      await saveRule();
      final debit = await spend(card, -100);
      expect(await saved(), [0, 0, 0]);
      final credit = await spend(savings, 100);

      expect(await saved(), [100, 0, 0]);
      expect(await numbers(), [900, 500, 1100, 0, 0]);
      expect(await transfers(), [
        [debit, credit, splits, true],
      ]);

      final warning = (await byRule()).single;
      expect(warning.target, SavingsTarget.cushion);
      expect(warning.amount.minor, 10000);

      await applied(unassign(warning.transactionId, splits));
      expect(await saved(), [0, 0, 0]);
      // Never everyday spending.
      expect(await numbers(), [900, 500, 1100, 0, 0]);
      expect(await transfers(), [
        [debit, credit, _own, false],
      ]);
      expect(await byRule(), isEmpty);
      expect(await history(debit), [
        [null, splits],
        [splits, _own],
      ]);
    });

    test('needs its exact amount', () async {
      await saveRule();

      for (final euros in [101, 99, -100]) {
        await spend(savings, euros);
      }

      expect(await saved(), [0, 0, 0]);
      expect(await transfers(), isEmpty);
    });

    test('assigns a credit before the debit comes', () async {
      await saveRule(euros: 300, target: _pot(trip));
      final credit = await record(savings, 300);
      expect(await saved(), [0, 300, 0]);
      expect((await numbers()).last, 0);

      final debit = await record(card, -300);

      expect(await saved(), [0, 300, 0]);
      expect(await numbers(), [700, 500, 1300, 0, 0]);
      expect((await transfers()).single.take(2), [debit, credit]);
      expect(await byRule(), hasLength(1));
    });

    test('with a source assigns a debit alone', () async {
      await saveRule(from: card);
      final debit = await spend(card, -100);

      expect(await saved(), [100, 0, 0]);
      expect(await numbers(), [900, 500, 1000, 0, 0]);
      expect((await byRule()).single.transactionId, debit);

      // The money of the transfer does not come to another account.
      await spend(cash, 100);
      expect((await transfers()).single[1], isNull);
      final credit = await spend(savings, 100);
      expect((await transfers()).single[1], credit);
      expect(await saved(), [100, 0, 0]);
    });

    test('with a source waits for the debit', () async {
      await saveRule(from: card);
      await spend(savings, 100);
      expect(await saved(), [0, 0, 0]);

      await spend(card, -100);
      expect(await saved(), [100, 0, 0]);
    });

    test('is chosen again when the debit comes later', () async {
      await saveRule();
      await saveRule(from: card, target: _pot(trip));
      final credit = await spend(savings, 100);
      expect(await saved(), [100, 0, 0]);

      final debit = await spend(card, -100);

      expect(await saved(), [0, 100, 0]);
      expect(await transfers(), [
        [
          debit,
          credit,
          _toSavings([(_pot(trip), 100)]),
          true,
        ],
      ]);
      expect((await byRule()).single.target, SavingsTarget.goal(trip));
    });

    test('does not replace what the user has chosen', () async {
      await saveRule();
      await saveRule(from: card, target: _pot(trip));
      final credit = await spend(savings, 100);
      await applied(assign(credit, _toSavings([(_pot(bike), 100)])));

      await spend(card, -100);

      expect(await saved(), [0, 0, 100]);
      expect((await transfers()).single.last, false);
    });

    test('stays when its money is spent already', () async {
      await saveRule();
      await saveRule(from: card, target: _pot(trip));
      await spend(savings, 100);
      final spent = await record(savings, -100);
      await applied(assign(spent, {'type': 'fromCushion', 'reason': 'Repair'}));
      expect(await saved(), [0, 0, 0]);

      final debit = await spend(card, -100);

      expect(await saved(), [0, 0, 0]);
      expect(await history(debit), [
        [null, splits],
      ]);
    });

    test('that was cancelled does not come back with the other side', () async {
      await saveRule();
      final credit = await spend(savings, 100);
      await applied(unassign(credit, splits));
      expect(await transfers(), isEmpty);

      await spend(card, -100);

      expect(await saved(), [0, 0, 0]);
      expect((await transfers()).single.skip(2), [_own, false]);
      expect((await numbers()).skip(3), [0, 0]);
    });

    test(
      'that is cancelled at the threshold leaves it to the review',
      () async {
        await saveRule(euros: 200);
        final credit = await spend(savings, 200);
        expect((await numbers()).last, 0);

        // Two taps.
        for (var i = 0; i < 2; i++) {
          await applied(unassign(credit, _toSavings([(_cushion, 200)])));
          expect((await numbers()).last, 1);
        }
      },
    );

    test('is shown until the period of its moment closes', () async {
      await saveRule();
      final credit = await spend(savings, 100);
      expect(await byRule(), hasLength(1));

      await server.rows(
        "UPDATE periods SET end_date = '2026-12-25', status = 'closed', "
        'closed_at = now()',
      );
      await server.rows('''
        INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
          no_payout)
        SELECT id, '$_unknownId', '2026-12-25', '2026-12-25', 1, false
        FROM users
      ''');
      await server.rows('''
        INSERT INTO periods (user_id, id, kind, status, start_date, payout_id)
        SELECT id, '$_unknownId', 'regular', 'open', '2026-12-25',
          '$_unknownId'
        FROM users
      ''');

      // The feed is kept until something changes.
      await spend(card, -1);
      expect(await byRule(), isEmpty);
      // It can be cancelled all the same.
      await applied(unassign(credit, splits));
      expect(await saved(), [0, 0, 0]);
    });

    test('for a pot that is gone or has moved does nothing', () async {
      await saveRule(target: _pot(trip));
      final other = await createAccount('Other', 'savings', 0);
      await send('revisePlanItem', {
        'itemId': trip,
        'data': goal('Trip', account: other),
        'effectiveFrom': '2026-12-24',
        'reason': 'x',
      });
      await saveRule(euros: 50, target: _pot(bike));
      await send('archiveGoal', {'goalId': bike});

      await spend(savings, 100);
      await spend(savings, 50);

      expect(await transfers(), isEmpty);
    });
  });

  test(
    'S-15c, AC-121: another pot gets the money, the history says so',
    () async {
      final credit = await record(savings, 300);
      final toTrip = _toSavings([(_pot(trip), 300)]);
      final toCushion = _toSavings([(_cushion, 300)]);
      await applied(assign(credit, toTrip));
      expect(await saved(), [0, 300, 0]);

      await applied(assign(credit, toCushion));

      expect(await saved(), [300, 0, 0]);
      expect(await history(credit), [
        [null, toTrip],
        [toTrip, toCushion],
      ]);
    },
  );

  group('S-7h: one transfer between several pots', () {
    test('gives each its part', () async {
      await record(card, -500);
      final credit = await record(savings, 500);

      await applied(
        assign(credit, _toSavings([(_pot(trip), 300), (_pot(bike), 200)])),
      );

      expect(await saved(), [0, 300, 200]);
      expect(await numbers(), [500, 500, 1500, 0, 0]);
    });

    test('is split without a rest', () async {
      final credit = await record(savings, 500);

      for (final euros in [299, 301]) {
        await refuses(
          () => assign(
            credit,
            _toSavings([(_pot(trip), euros), (_pot(bike), 200)]),
          ),
          'splitMismatch',
        );
      }

      // The sum is more than an amount can be.
      await refuses(
        () => assign(
          credit,
          _toSavings([
            for (var i = 0; i < 20; i++)
              (_pot(server.random.uuid()), 10000000000000),
          ]),
        ),
        'splitMismatch',
      );
    });

    test('keeps its amount and its parts', () async {
      final credit = await record(savings, 500);
      await applied(assign(credit, _toSavings([(_pot(trip), 500)])));

      await refuses(
        () => server.command(token, 'editTransaction', {
          'transactionId': credit,
          'amount': _money(400),
        }),
        'invalidPayload',
        _field('transactionId'),
      );
      expect(await saved(), [0, 500, 0]);

      // Only with all of it.
      await send('deleteTransaction', {'transactionId': credit});
      expect(await saved(), [0, 0, 0]);
    });
  });

  group('an assignment to a pot', () {
    test('moves the whole amount to another pot', () async {
      final credit = await record(savings, 300);
      final [toTrip, toCushion] = [
        for (final target in [_pot(trip), _cushion])
          _toSavings([(target, 300)]),
      ];
      await applied(assign(credit, toTrip));
      expect(await saved(), [0, 300, 0]);

      await applied(assign(credit, toCushion));

      expect(await saved(), [300, 0, 0]);
      expect(await transfers(), hasLength(1));
      expect(await history(credit), [
        [null, toTrip],
        [toTrip, toCushion],
      ]);
    });

    test('takes the second side that comes later', () async {
      final splits = _toSavings([(_pot(trip), 300)]);
      final debit = await record(card, -300);
      await applied(assign(debit, splits));
      expect(await saved(), [0, 300, 0]);

      // The money went to the savings account.
      await spend(cash, 300);
      expect((await transfers()).single[1], isNull);
      final credit = await record(savings, 300);

      expect((await transfers()).single.take(2), [debit, credit]);
      expect(await saved(), [0, 300, 0]);
      expect((await numbers()).last, 0);
      expect(await history(credit), [
        [null, splits],
      ]);
    });

    test('takes the second side that is already there', () async {
      final debit = await record(card, -300);
      await applied(assign(debit, _largeOther));
      final credit = await record(savings, 300);
      expect(await transfers(), isEmpty);

      await applied(assign(debit, _toSavings([(_pot(trip), 300)])));

      expect((await transfers()).single.take(2), [debit, credit]);
      expect(await saved(), [0, 300, 0]);
      expect(await numbers(), [700, 500, 1300, 0, 0]);
    });

    test('is not counted twice after a new balance', () async {
      await saveRule(euros: 300, from: card);
      await spend(card, -300);
      expect(await saved(), [300, 0, 0]);
      // The bank of the savings account sends no notifications.
      final unknown = await enterBalance(savings, 1300);
      expect((await numbers()).last, 1);

      await applied(assign(unknown, _toSavings([(_cushion, 300)])));

      expect(await saved(), [300, 0, 0]);
      expect(await numbers(), [700, 500, 1300, 0, 0]);
      expect(await transfers(), hasLength(1));
    });

    test('that is undone leaves a small one everyday', () async {
      final splits = _toSavings([(_cushion, 100)]);
      final debit = await spend(card, -100);
      await applied(assign(debit, splits));
      expect(await numbers(), [900, 500, 1000, 0, 0]);

      await applied(unassign(debit, splits));

      expect(await numbers(), [900, 500, 1000, 100, 0]);
      expect(await transfers(), isEmpty);
    });

    test('that is undone leaves a large one to the review', () async {
      final splits = _toSavings([(_cushion, 200)]);
      final debit = await spend(card, -200);
      await applied(assign(debit, splits));
      await applied(unassign(debit, splits));
      expect(await numbers(), [800, 500, 1000, 200, 1]);
    });

    test('that has changed since is not undone', () async {
      final debit = await spend(card, -100);
      await applied(assign(debit, _toSavings([(_pot(trip), 100)])));

      for (final other in [
        _toSavings([(_pot(bike), 100)]),
        _own,
      ]) {
        await refuses(() => unassign(debit, other), 'alreadyReviewed');
      }
    });

    test('can become an ordinary expense', () async {
      final debit = await record(card, -300);
      await applied(assign(debit, _toSavings([(_cushion, 300)])));

      await applied(assign(debit, _largeOther));

      expect(await saved(), [0, 0, 0]);
      expect(await transfers(), isEmpty);
      expect(await numbers(), [700, 500, 1000, 0, 0]);
    });

    test('again changes nothing', () async {
      final splits = _toSavings([(_cushion, 300)]);
      final debit = await record(card, -300);
      await applied(assign(debit, splits));
      final rev = (await feed()).rev;
      await applied(assign(debit, splits));
      expect((await feed()).rev, rev);
    });

    test('needs the account of the pot and its currency', () async {
      final other = await createAccount('Other', 'savings', 0);
      final far = await added(goal('Far', account: other));
      final credit = await record(savings, 300);

      for (final (transaction, splits) in [
        (credit, _toSavings([(_pot(far), 300)])),
        (credit, _toSavings([(_pot(far), 100), (_pot(trip), 200)])),
        (await record(savings, -310), _toSavings([(_pot(trip), 310)])),
        (await record(cash, 250), _toSavings([(_pot(trip), 250)])),
        (
          credit,
          {
            'type': 'toSavings',
            'splits': [
              {'target': _pot(trip), 'amount': _money(300, 'USD')},
            ],
          },
        ),
      ]) {
        await refuses(
          () => assign(transaction, splits),
          'invalidPayload',
          _field('assignment'),
        );
      }

      // An account is no goal, nor is the cushion.
      for (final id in [_unknownId, card, cushion]) {
        await refuses(
          () => assign(credit, _toSavings([(_pot(id), 300)])),
          'notFound',
        );
      }
    });

    test('is not of the second currency', () async {
      await send('updateSettings', {
        'modules': ['secondCurrency'],
        'secondCurrency': 'USD',
      });
      final dollars = await createAccount(
        'Dollars',
        'savings',
        0,
        role: 'second',
        currency: 'USD',
      );
      final credit = await recording(
        () => send('recordTransaction', {
          ...entry(dollars, 0, 'review'),
          'amount': _money(100, 'USD'),
        }),
      );

      await refuses(
        () => assign(credit, _toSavings([(_pot(trip), 100)])),
        'invalidPayload',
        _field('assignment'),
      );
      await refuses(() => assign(credit, _own, other: card), 'notFound');
    });
  });

  group('an own transfer with one side', () {
    test('needs the other account', () async {
      final debit = await record(card, -300);

      for (final (assignment, other) in [
        (_own, null),
        (_own, card),
        (_largeOther, cash),
      ]) {
        await refuses(
          () => assign(debit, assignment, other: other),
          'invalidPayload',
          _field('otherAccountId'),
        );
      }

      await refuses(() => assign(debit, _own, other: _unknownId), 'notFound');
    });

    test('takes the other side only from that account', () async {
      final other = await createAccount('Other', 'everyday', 0);
      final debit = await record(card, -300);
      await applied(assign(debit, _own, other: cash));
      expect(await numbers(), [700, 500, 1000, 0, 0]);

      await spend(other, 300);
      expect((await transfers()).single[1], isNull);
      final credit = await record(cash, 300);

      expect((await transfers()).single.take(3), [debit, credit, _own]);
      expect((await numbers()).take(3), [700, 800, 1000]);
    });

    test('can get another account', () async {
      final debit = await record(card, -300);
      await applied(assign(debit, _own, other: savings));
      await applied(assign(debit, _own, other: cash));
      await record(cash, 300);
      expect((await transfers()).single[1], isNotNull);
    });

    test('that is undone waits again', () async {
      final debit = await record(card, -300);
      await applied(assign(debit, _own, other: cash));
      await applied(unassign(debit, _own));
      expect(await numbers(), [700, 500, 1000, 300, 1]);
      expect(await transfers(), isEmpty);
    });

    test('keeps the other account', () async {
      final empty = await createAccount('Empty', 'everyday', 0);
      await applied(assign(await record(card, -300), _own, other: empty));

      await refuses(
        () => server.command(token, 'deleteAccount', {'accountId': empty}),
        'accountHasTransactions',
      );
    });
  });

  group('a spend', () {
    const withdrawal = {'type': 'fromCushion', 'reason': 'The car'};

    test('lowers the pot and not the everyday spending', () async {
      await deposit(_pot(trip), 800);
      final expense = await record(savings, -500);
      await applied(assign(expense, _fromGoal(trip)));

      expect(await saved(), [0, 300, 0]);
      expect(await events(), [
        ['spent', -500, 800, 300],
      ]);
      expect((await numbers()).skip(2), [1300, 0, 0]);

      // The other side of the transfer does not take it again.
      final credit = await record(card, 500);
      expect((await transfers()).last[1], credit);
      expect(await saved(), [0, 300, 0]);
      expect((await numbers()).skip(3), [0, 0]);
    });

    test('above what is in the pot takes only that', () async {
      await deposit(_pot(trip), 300);
      final expense = await record(savings, -500);
      await applied(assign(expense, _fromGoal(trip)));

      expect(await saved(), [0, 0, 0]);
      expect(await events(), [
        ['spent', -300, 300, 0],
      ]);
      // It is still not everyday spending.
      expect((await numbers())[3], 0);

      await deposit(_pot(trip), 100);
      expect(await saved(), [0, 100, 0]);
    });

    test('that is entered late takes no more than there is now', () async {
      await deposit(_pot(trip), 500);
      final first = await record(savings, -400);
      await applied(assign(first, _fromGoal(trip)));
      // It was before the first one.
      await server.rows("UPDATE savings_events SET at = '2026-12-25 12:00Z'");
      final late = await record(savings, -300);
      await applied(assign(late, _fromGoal(trip)));

      expect((await events()).last, ['spent', -100, 500, 400]);
      expect(await saved(), [0, 0, 0]);
      await deposit(_pot(trip), 50);
      expect(await saved(), [0, 50, 0]);
    });

    test('does not take what came later', () async {
      final early = await record(savings, -300);
      await server.rows(
        "UPDATE transactions SET occurred_on = '2026-12-23', "
        "occurred_at = '2026-12-23 12:00Z' WHERE id = '$early'",
      );
      await deposit(_pot(trip), 500);

      await applied(assign(early, _fromGoal(trip)));

      expect(await events(), [
        ['spent', 0, 0, 0],
      ]);
      expect(await saved(), [0, 500, 0]);
    });

    test('from the cushion needs a reason', () async {
      await deposit(_cushion, 400);
      final expense = await record(savings, -250);

      await refuses(
        () => assign(expense, {'type': 'fromCushion', 'reason': ' '}),
        'reasonRequired',
      );
      await applied(assign(expense, withdrawal));

      expect(await saved(), [150, 0, 0]);
      expect(await events(), [
        ['withdrawal', -250, 400, 150],
      ]);
      expect(await server.rows('SELECT reason FROM savings_events'), [
        ['The car'],
      ]);
    });

    test('that is undone gives everything back, every time', () async {
      await deposit(_cushion, 400);
      final expense = await record(savings, -250);
      Future<SavingsStatus> status() async => (await feed()).savings
          .singleWhere((view) => view.itemId == cushion)
          .status;

      for (var i = 0; i < 2; i++) {
        await applied(assign(expense, withdrawal));
        expect(await status(), SavingsStatus.recovering);
        expect(await saved(), [150, 0, 0]);

        await applied(unassign(expense, withdrawal));
        expect(await status(), SavingsStatus.building);
        expect(await saved(), [400, 0, 0]);
        expect((await numbers()).last, 1);
      }

      expect(await events(), [
        for (var i = 0; i < 2; i++) ...[
          ['withdrawal', -250, 400, 150],
          ['cancel', 250, 150, 400],
        ],
      ]);
    });

    test('moves to another pot', () async {
      await deposit(_pot(trip), 400);
      await deposit(_pot(bike), 300);
      final expense = await record(savings, -250);
      await applied(assign(expense, _fromGoal(trip)));
      await applied(assign(expense, _fromGoal(bike)));
      expect(await saved(), [0, 400, 50]);
    });

    test('is from the account of the pot', () async {
      await deposit(_pot(trip), 400);

      for (final transaction in [
        await record(card, -250),
        await record(savings, 260),
      ]) {
        await refuses(
          () => assign(transaction, _fromGoal(trip)),
          'invalidPayload',
          _field('assignment'),
        );
      }

      // Only the account that got the money shows it.
      await applied(assign(await record(card, 270), _fromGoal(trip)));
      expect(await saved(), [0, 130, 0]);
    });
  });

  test('S-12a: a purchase lowers its pot and nothing else', () async {
    await deposit(_pot(trip), 800);
    final versions = await server.rows('SELECT id FROM plan_versions');
    final expense = await record(savings, -500);

    await applied(assign(expense, _fromGoal(trip), isReview: true));

    expect(await saved(), [0, 300, 0]);
    expect(await events(), [
      ['spent', -500, 800, 300],
    ]);
    expect(await server.rows('SELECT id FROM plan_versions'), versions);
    expect((await numbers()).skip(2), [1300, 0, 0]);
  });

  test('S-12b: above what is in the pot the rest is a large expense', () async {
    await deposit(_pot(trip), 800);
    final expense = await record(savings, -1000);

    await applied(assign(expense, _fromGoal(trip), isReview: true));

    expect(await savedIn(trip), 0);
    // 200 of the transaction have come from no pot, and are not everyday.
    expect(
      await server.rows('''
        SELECT t.amount / 100, e.amount / 100, e.became, t.kind
        FROM transactions t JOIN savings_events e ON e.transaction_id = t.id
      '''),
      [
        [-1000, -800, 0, 'large'],
      ],
    );
    expect((await numbers()).skip(3), [0, 0]);
    expect((await history(expense)).last, [null, _fromGoal(trip)]);
  });

  group('a withdrawal from the cushion', () {
    late String income;

    Json withdrawal([String reason = 'The car']) => {
      'type': 'fromCushion',
      'reason': reason,
    };
    Json salary(int euros) => {
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _money(euros)},
    };
    Future<SavingsView> view() async =>
        (await feed()).savings.singleWhere((view) => view.itemId == cushion);
    Future<Reply> cancel(String transaction, {String? by}) => server.command(
      by ?? token,
      'cancelWithdrawal',
      {'transactionId': transaction},
    );
    Future<List<List<Object?>>> frozen() => server.rows(
      'SELECT kind, reason, was / 100, became / 100, recovery_date::text '
      'FROM savings_events ORDER BY rev',
    );

    /// 500 in a cushion of 500, which gets 100 with each payout.
    setUp(() async {
      await added({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
      income = await added(salary(2000));
      await send('revisePlanItem', {
        'itemId': cushion,
        'data': {...cushionData(), 'size': _money(500)},
        'effectiveFrom': '2026-12-24',
        'reason': 'Enough',
      });
      await server.rows('''
        INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
          no_payout)
        SELECT id, '$_unknownId', '2026-12-15', '2026-12-15', 200000, false
        FROM users
      ''');
      await server.rows('''
        UPDATE periods SET kind = 'regular', payout_id = '$_unknownId',
          start_date = '2026-12-15', next_expected_date = '2027-01-15'
      ''');
      await deposit(_cushion, 500);
    });

    test('S-12c: needs a reason, and its numbers are kept', () async {
      final expense = await record(savings, -250);
      final before = await view();
      expect(before.status, SavingsStatus.full);

      for (final reason in ['', ' \n']) {
        await refuses(
          () => assign(expense, withdrawal(reason), isReview: true),
          'reasonRequired',
        );
      }

      await applied(assign(expense, withdrawal(), isReview: true));

      final after = await view();
      expect(after.status, SavingsStatus.recovering);
      expect(after.accumulated.minor, 25000);
      expect(after.contribution, before.contribution);
      expect(after.contribution.minor, 10000);
      expect(after.forecast!.usual, LocalDate(2027, 3, 15));
      const kept = [
        ['withdrawal', 'The car', 500, 250, '2027-03-15'],
      ];
      expect(await frozen(), kept);

      // What changes later does not change what was expected then.
      await send('revisePlanItem', {
        'itemId': income,
        'data': salary(50),
        'effectiveFrom': '2026-12-24',
        'reason': 'Another job',
      });
      await send('revisePlanItem', {
        'itemId': cushion,
        'data': {
          ...cushionData(),
          'size': _money(500),
          'contribution': _money(50),
        },
        'effectiveFrom': '2026-12-24',
        'reason': 'Another job',
      });
      expect((await view()).forecast?.usual, isNot(LocalDate(2027, 3, 15)));
      expect(await frozen(), kept);
    });

    test('that leaves the cushion full has no date', () async {
      await deposit(_cushion, 300);
      await applied(assign(await record(savings, -250), withdrawal()));

      expect((await view()).status, SavingsStatus.full);
      expect(await frozen(), [
        ['withdrawal', 'The car', 800, 550, null],
      ]);
    });

    test('S-12d: that is cancelled gives everything back', () async {
      final expense = await record(savings, -300);
      await applied(assign(expense, withdrawal(), isReview: true));
      expect((await view()).status, SavingsStatus.recovering);
      expect((await numbers()).last, 0);

      await applied(cancel(expense));

      final after = await view();
      expect(after.accumulated.minor, 50000);
      expect(after.status, SavingsStatus.full);
      expect((await numbers()).last, 1);
      expect(await frozen(), [
        ['withdrawal', 'The car', 500, 200, '2027-03-15'],
        ['cancel', null, 200, 500, null],
      ]);
      expect((await history(expense)).last, [withdrawal(), null]);

      // It waits like any other.
      await applied(assign(expense, _largeOther, isReview: true));
      expect((await numbers()).last, 0);
    });

    test(
      'a small one that never waited waits after its cancellation',
      () async {
        final expense = await spend(savings, -30);
        await applied(assign(expense, withdrawal()));

        await applied(cancel(expense));

        expect((await view()).accumulated.minor, 50000);
        expect((await numbers()).last, 1);
      },
    );

    test('with both sides stays a transfer and waits', () async {
      final debit = await spend(savings, -300);
      final credit = await spend(card, 300);
      await applied(assign(debit, withdrawal()));
      expect((await view()).accumulated.minor, 20000);

      await applied(cancel(credit));

      expect((await view()).accumulated.minor, 50000);
      expect((await transfers()).last, [debit, credit, null, false]);
      expect((await numbers()).last, 1);
    });

    test('is cancelled once, also by two devices', () async {
      final other = await server.token('anna', _password, deviceId: deviceB);
      final expense = await record(savings, -300);
      await applied(assign(expense, withdrawal()));

      final replies = await Future.wait([
        cancel(expense),
        cancel(expense, by: other),
      ]);

      expect([for (final reply in replies) reply.status], [200, 200]);
      expect((await view()).accumulated.minor, 50000);
      expect(await events(), hasLength(2));

      // Another purpose by now stays.
      await applied(assign(expense, _largeOther));
      await refuses(() => cancel(expense), 'alreadyReviewed');
    });

    test('of a purchase from a pot is the same', () async {
      await deposit(_pot(trip), 400);
      final expense = await record(savings, -250);
      await applied(assign(expense, _fromGoal(trip)));

      await applied(cancel(expense));

      expect(await savedIn(trip), 400);
      expect((await numbers()).last, 1);
    });

    test('is not of another user, nor of what is unknown', () async {
      final boris = await newUser('boris');
      final expense = await record(savings, -300);
      await applied(assign(expense, withdrawal()));

      await refuses(() => cancel(expense, by: boris), 'notFound');
      await refuses(() => cancel(_unknownId), 'notFound');
    });

    test('that took nothing does not start a recovery', () async {
      final bigger = await record(savings, -600);
      await applied(assign(bigger, withdrawal()));
      final late = await record(savings, -100);
      await applied(assign(late, withdrawal()));
      await applied(cancel(late));
      await applied(cancel(bigger));
      await applied(assign(await record(savings, -50), _own, other: card));

      await send('revisePlanItem', {
        'itemId': cushion,
        'data': {...cushionData(), 'size': _money(900)},
        'effectiveFrom': '2026-12-24',
        'reason': 'More',
      });
      expect((await view()).status, SavingsStatus.building);
    });
  });

  test('a purchase from the card and its transfer are not counted '
      'twice', () async {
    await deposit(_pot(trip), 500);
    final [onCard, _, onSavings, everyday, _] = await numbers();
    final purchase = await record(card, -400);
    await applied(assign(purchase, _largeOther, isReview: true));

    // The money leaves the savings and comes to the card.
    final at = server.clock.now().toIso8601String();
    await send('recordTransaction', {
      ...entry(savings, -400, 'everyday'),
      'occurredAt': at,
      'assignment': _fromGoal(trip),
    });
    await send('recordTransaction', {
      ...entry(card, 400, 'everyday'),
      'occurredAt': at,
      'assignment': _own,
      'otherAccountId': savings,
    });

    expect(await savedIn(trip), 100);
    expect(await numbers(), [onCard, 500, onSavings - 400, everyday, 0]);
    expect((await transfers()).last.skip(2), [_fromGoal(trip), false]);
    expect((await feed()).warnings, isEmpty);
  });

  test('a purchase that is called large when it is entered', () async {
    await deposit(_pot(trip), 400);
    final [onCard, _, onSavings, everyday, _] = await numbers();
    final at = server.clock.now().toIso8601String();
    await send('recordTransaction', {
      ...entry(savings, -400, 'everyday'),
      'occurredAt': at,
      'assignment': _fromGoal(trip),
    });
    await send('recordTransaction', {
      ...entry(card, 400, 'everyday'),
      'occurredAt': at,
      'assignment': _own,
      'otherAccountId': savings,
    });

    final purchase = await recording(
      () => send('recordTransaction', {
        ...entry(card, -400, 'review'),
        'assignment': _largeOther,
      }),
    );

    // It is neither a side of a transfer nor in the queue.
    expect(await numbers(), [onCard, 500, onSavings - 400, everyday, 0]);
    expect(
      await server.rows(
        'SELECT assignment, transfer_id FROM transactions '
        "WHERE id = '$purchase'",
      ),
      [
        [_largeOther, null],
      ],
    );
  });

  group('a duplicate', () {
    const package = 'com.example.bank';

    setUp(() => deposit(_pot(trip), 300));

    /// The bank app tells of a transaction of [account].
    Future<String> notified(
      String account,
      int euros, {
      bool isHold = false,
    }) async {
      await send('saveNotificationSource', {
        'package': package,
        'appLabel': 'Bank',
        'accountId': account,
        'silenceDays': 3,
        'warningHidden': false,
      });

      return recording(
        () => send('recordNotification', {
          'sourceRef': server.random.uuid(),
          'notificationKey': 'a1' * 32,
          'package': package,
          'postedAt': server.clock.now().toIso8601String(),
          'parsed': {
            'amount': _money(euros),
            'isHold': isHold,
            'balanceKind': 'available',
          },
        }),
      );
    }

    Future<String> spent(int euros, Json assignment) => recording(
      () => send('recordTransaction', {
        ...entry(savings, euros, 'review'),
        'assignment': assignment,
      }),
    );

    Future<List<Object?>> waiting() async => [
      for (final row in await server.rows('''
        SELECT transaction_id::text, other_transaction_id::text
        FROM review_items WHERE kind = 'duplicate' AND status = 'waiting'
        ORDER BY rev
      '''))
        (row.first, row.last),
    ];

    Future<void> resolve(String later, String decision) async {
      final [[item]] = await server.rows('''
        SELECT id::text FROM review_items
        WHERE transaction_id = '$later' AND kind = 'duplicate'
          AND status = 'waiting'
      ''');
      await send('resolveDuplicate', {
        'reviewItemId': item,
        'decision': decision,
      });
    }

    Future<Reply> cancel(String id) =>
        server.command(token, 'cancelWithdrawal', {'transactionId': id});
    Future<void> unmerge(String id) => send('unmerge', {'transactionId': id});

    test('of a purchase takes its money out of the goal once', () async {
      final first = await spent(-200, _fromGoal(trip));
      final later = await notified(savings, -200);
      expect(await waiting(), [(later, first)]);
      expect(await savedIn(trip), 100);
      await refuses(() => cancel(later), 'invalidPayload', {
        'field': 'payload.transactionId',
      });

      await resolve(later, 'merge');
      expect(await savedIn(trip), 100);
      expect((await numbers())[2], 1100);
      await refuses(() => cancel(later), 'invalidPayload', {
        'field': 'payload.transactionId',
      });

      await unmerge(later);
      expect(await savedIn(trip), 100);
      expect((await numbers())[2], 900);
    });

    test('merged, the purchase can still be cancelled', () async {
      final first = await spent(-200, _fromGoal(trip));
      final later = await notified(savings, -200);
      await resolve(later, 'merge');

      await applied(cancel(first));
      expect(await savedIn(trip), 300);
      expect((await numbers()).skip(2), [1100, 0, 1]);
      // The second tap.
      await applied(cancel(first));

      await unmerge(later);
      expect(await savedIn(trip), 300);
      expect((await numbers())[2], 900);
    });

    test('of money out of the cushion too', () async {
      await deposit(_cushion, 300);
      final first = await spent(-200, {
        'type': 'fromCushion',
        'reason': 'Repair',
      });
      final later = await notified(savings, -200);
      await resolve(later, 'merge');
      expect(await savedIn(cushion), 100);

      await applied(cancel(first));
      expect(await savedIn(cushion), 300);
      await unmerge(later);
      expect(await savedIn(cushion), 300);
    });

    test('with the purpose takes the money when it is merged', () async {
      final first = await notified(savings, -200);
      final later = await spent(-200, _fromGoal(trip));
      expect(await savedIn(trip), 300);

      await resolve(later, 'merge');
      expect(await savedIn(trip), 100);

      // The purpose stays with the first one.
      await unmerge(later);
      expect(await savedIn(trip), 100);
      await applied(cancel(first));
      expect(await savedIn(trip), 300);
    });

    test('called different takes no more than there is', () async {
      final first = await spent(-200, _fromGoal(trip));
      final later = await notified(savings, -200);
      await resolve(later, 'different');
      await applied(assign(later, _fromGoal(trip)));
      expect(await savedIn(trip), 0);

      await applied(cancel(first));
      expect(await savedIn(trip), 200);
      await applied(cancel(later));
      expect(await savedIn(trip), 300);
    });

    test('of a purchase from a goal that is closed since', () async {
      final first = await spent(-300, _fromGoal(trip));
      await send('archiveGoal', {'goalId': trip});
      final later = await notified(savings, -300);
      await resolve(later, 'merge');
      expect((await numbers())[2], 1000);

      final used = {
        'list': [trip],
      };
      await refuses(() => cancel(first), 'savingsUsed', used);
      await unmerge(later);
      expect((await numbers())[2], 700);
      await refuses(() => cancel(first), 'savingsUsed', used);
    });

    test('with a purpose of a goal that is closed since is merged', () async {
      final first = await notified(savings, -300);
      final later = await spent(-300, _fromGoal(trip));
      await applied(assign(first, _fromGoal(trip)));
      await send('archiveGoal', {'goalId': trip});

      await resolve(later, 'merge');
      expect((await numbers())[2], 1000);
    });

    test(
      'a cancelled hold gives the money back, but not to a closed goal',
      () async {
        Future<Reply> cancelHold(String id) => server.command(
          token,
          'resolveHold',
          {'transactionId': id, 'decision': 'cancelled'},
        );
        final hold = await notified(savings, -200, isHold: true);
        await applied(assign(hold, _fromGoal(trip)));
        final later = await spent(-200, _fromGoal(trip));
        await resolve(later, 'merge');
        expect(await savedIn(trip), 100);

        await applied(cancelHold(hold));
        expect(await savedIn(trip), 300);
        expect((await numbers())[2], 1300);

        final second = await notified(savings, -300, isHold: true);
        await applied(assign(second, _fromGoal(trip)));
        await send('archiveGoal', {'goalId': trip});
        await refuses(() => cancelHold(second), 'savingsUsed', {
          'list': [trip],
        });
      },
    );

    test('of a side of a transfer is no second transfer by the rule', () async {
      await saveRule(from: card);
      final debit = await notified(card, -100);
      final credit = await record(savings, 100);
      expect(await saved(), [100, 300, 0]);
      final later = await spend(card, -100);
      final laterCredit = await notified(savings, 100);
      expect(await waiting(), [(later, debit), (laterCredit, credit)]);
      expect(await saved(), [100, 300, 0]);

      await resolve(later, 'merge');
      await resolve(laterCredit, 'merge');
      expect(await saved(), [100, 300, 0]);
      expect(await transfers(), hasLength(2));
      expect((await numbers()).take(3), [900, 500, 1400]);

      // Both are of another transfer.
      await unmerge(later);
      await unmerge(laterCredit);
      expect(await transfers(), hasLength(3));
      expect(await saved(), [200, 300, 0]);
      expect((await numbers()).take(3), [800, 500, 1500]);
    });

    test('that is everyday keeps the expense from a rule', () async {
      await saveRule(euros: 250);
      final first = await notified(card, -250);
      await resolve(await spend(card, -250), 'merge');
      expect(
        await server.rows(
          "SELECT assignment FROM transactions WHERE id = '$first'",
        ),
        [
          [_everyday],
        ],
      );

      // The rule sets the inflow aside alone.
      await record(savings, 250);
      expect(await saved(), [250, 300, 0]);
      expect(await transfers(), hasLength(2));
      expect((await numbers())[3], 250);
    });
  });

  test('a goal that is closed after its purchase keeps the purchase', () async {
    Future<Reply> prioritize(List<String> goals) =>
        server.command(token, 'addPlanItem', {
          'kind': 'priorities',
          'data': {
            'type': 'priorities',
            'order': [
              for (final id in goals) {'type': 'goal', 'itemId': id},
              {'type': 'cushion'},
            ],
          },
          'effectiveFrom': '2026-12-24',
        });

    await deposit(_pot(trip), 300);
    final spent = await record(savings, -300);
    await applied(assign(spent, _fromGoal(trip)));
    final before = await numbers();
    await send('archiveGoal', {'goalId': trip});

    expect(await numbers(), before);
    expect([
      for (final view in (await feed()).savings) view.itemId,
    ], unorderedEquals([cushion, bike]));

    for (final send in [
      () => server.command(token, 'cancelWithdrawal', {'transactionId': spent}),
      () =>
          server.command(token, 'deleteTransaction', {'transactionId': spent}),
    ]) {
      await refuses(send, 'savingsUsed', {
        'list': [trip],
      });
    }

    await refuses(() => prioritize([trip, bike]), 'notFound');
    await applied(prioritize([bike]));
  });

  group('Unassign', () {
    test('of a purpose that was never in the queue', () async {
      final small = await spend(card, -30);
      final large = await spend(card, -200);

      for (final id in [small, large]) {
        await applied(assign(id, _largeOther));
      }

      expect(await numbers(), [770, 500, 1000, 0, 0]);

      for (final id in [small, large]) {
        await applied(unassign(id, _largeOther));
      }

      expect(await numbers(), [770, 500, 1000, 230, 1]);
    });

    test('of a payment makes it unpaid', () async {
      final rent = await added({
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money(300),
        'frequency': {'type': 'everyPeriod', 'day': 28},
        'accountId': card,
      });
      final expense = await record(card, -300);
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-28',
        'mark': 'paid',
        'transactionId': expense,
      });

      await applied(
        unassign(expense, {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2026-12-28',
        }),
      );

      expect((await feed()).current.payments.single.mark, PaymentMark.unpaid);
      expect((await numbers()).skip(3), [300, 1]);
    });
  });

  group('an entry with a purpose', () {
    test('is recorded together with it', () async {
      final splits = _toSavings([(_pot(trip), 300), (_pot(bike), 200)]);
      final debit = await recording(
        () => send('recordTransaction', {
          ...entry(card, -500, 'review'),
          'assignment': splits,
        }),
      );

      expect(await saved(), [0, 300, 200]);
      expect(await numbers(), [500, 500, 1000, 0, 0]);
      expect(await history(debit), [
        [null, splits],
      ]);
    });

    test('is not recorded without it', () async {
      server.clock.advance(const Duration(minutes: 1));
      await refuses(
        () => server.command(token, 'recordTransaction', {
          ...entry(card, -500, 'review'),
          'assignment': _toSavings([(_pot(trip), 400)]),
        }),
        'splitMismatch',
      );
    });

    test('is not for a rule', () async {
      await saveRule();
      await send('recordTransaction', {
        ...entry(savings, 100, 'everyday'),
        'assignment': _toSavings([(_pot(trip), 100)]),
      });

      expect(await saved(), [0, 100, 0]);
      expect(await byRule(), isEmpty);
    });

    test('of an own transfer names the other account', () async {
      await send('recordTransaction', {
        ...entry(card, -300, 'review'),
        'assignment': _own,
        'otherAccountId': cash,
      });
      expect(await numbers(), [700, 500, 1000, 0, 0]);
    });
  });

  group('a transfer rule', () {
    Future<Reply> save([Json changes = const {}]) =>
        server.command(token, 'saveTransferRule', {
          'toAccountId': savings,
          'amount': _money(100),
          'target': _cushion,
          ...changes,
        });

    test('is changed and deleted', () async {
      final id = await saveRule();
      expect(await saveRule(id: id, euros: 150, target: _pot(bike)), id);
      await spend(savings, 150);
      await spend(savings, 100);
      expect(await saved(), [0, 0, 150]);

      await send('deleteTransferRule', {'ruleId': id});
      await spend(savings, 150);
      expect(await saved(), [0, 0, 150]);
      await refuses(
        () => server.command(token, 'deleteTransferRule', {'ruleId': id}),
        'notFound',
      );
    });

    test('is one for one transfer', () async {
      final id = await saveRule();
      // Another device has made the same one.
      expect(await saveRule(), id);
      expect(await server.rows('SELECT 1 FROM transfer_rules'), hasLength(1));

      final other = await saveRule(euros: 150);

      for (final changes in [
        {'target': _pot(trip)},
        {'ruleId': other},
      ]) {
        await refuses(() => save(changes), 'invalidPayload', _field('amount'));
      }

      await saveRule(from: card, target: _pot(trip));
    });

    test('has two accounts, an amount and a pot on the first', () async {
      final other = await createAccount('Other', 'savings', 0);

      for (final (changes, wrong) in [
        ({'fromAccountId': savings}, 'fromAccountId'),
        ({'amount': _money(0)}, 'amount'),
        ({'amount': _money(1, 'USD')}, 'amount'),
        ({'toAccountId': card}, 'toAccountId'),
        ({'toAccountId': other}, 'toAccountId'),
      ]) {
        await refuses(() => save(changes), 'invalidPayload', _field(wrong));
      }

      for (final changes in [
        {'toAccountId': _unknownId},
        {'fromAccountId': _unknownId},
        {'target': _pot(_unknownId)},
        {'ruleId': _unknownId},
      ]) {
        await refuses(() => save(changes), 'notFound');
      }
    });

    test('keeps its accounts', () async {
      final source = await createAccount('Source', 'everyday', 0);
      final id = await saveRule(from: source);
      Future<Reply> delete() =>
          server.command(token, 'deleteAccount', {'accountId': source});

      await refuses(delete, 'accountInUse', {
        'list': [id],
      });
      await send('deleteTransferRule', {'ruleId': id});
      await applied(delete());
    });
  });

  group('S-7: what is there at the start', () {
    Future<Reply> open(Json data, Object? opening, {String? id}) =>
        server.command(token, 'addPlanItem', {
          'kind': data['type'],
          'data': data,
          'effectiveFrom': '2026-12-24',
          'opening': opening,
        }, id: id);
    Future<Reply> undo(String id) async {
      final version = (await server.rows(
        "SELECT id::text FROM plan_versions WHERE item_id = '$id'",
      )).single.single;

      return server.command(token, 'undoPlanVersion', {
        'itemId': id,
        'versionId': version,
      });
    }

    test('is in the pot and in its history, once', () async {
      final before = (await feed()).canSpend.untilPayout;
      final id = server.random.uuid();
      final first = await open(goal('Car'), _money(400), id: id);
      expect(first.status, 200, reason: '${first.json}');
      final again = await open(goal('Car'), _money(400), id: id);

      expect(again.json, first.json);
      expect(await events(), [
        ['opening', 400, 0, 400],
      ]);
      final car = (await feed()).savings.singleWhere(
        (view) => view.itemId == (first.json!['result']! as Json)['itemId'],
      );
      expect((car.accumulated.minor, car.deposited.minor), (40000, 0));
      expect((await feed()).canSpend.untilPayout, before);
    });

    test('is no more than is free on the account', () async {
      await deposit(_pot(trip), 300);
      // 1,300 are on the account now.
      await applied(open(goal('Car'), _money(600)));
      await refuses(
        () => open(goal('Boat'), _money(401)),
        'invalidPayload',
        _field('opening'),
      );
      await applied(open(goal('Boat'), _money(400)));
    });

    test('is in the primary currency', () async {
      await refuses(
        () => open(goal('Car'), _money(1, 'USD')),
        'invalidPayload',
        _field('opening'),
      );
    });

    test('is in the date of the first version', () async {
      await added({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
      await added({
        'type': 'expectedIncome',
        'usual': {'type': 'incomeAmount', 'value': _money(2000)},
        'cautious': {'type': 'incomeAmount', 'value': _money(2000)},
      });
      final car = {...goal('Car'), 'target': _money(1200)};
      final reply = await open(car, _money(1000));
      final id = (reply.json!['result']! as Json)['itemId'];

      // Two contributions of 100 are left.
      expect(
        (await server.rows(
          "SELECT goal_dates FROM plan_versions WHERE item_id = '$id'",
        )).single.single,
        {
          'after': {'usual': '2027-02-15', 'cautious': '2027-02-15'},
        },
      );
    });

    test('goes away when the creation is undone', () async {
      final car =
          ((await open(goal('Car'), _money(1000))).json!['result']!
                  as Json)['itemId']!
              as String;
      await applied(undo(car));

      expect(await events(), [
        ['opening', 1000, 0, 1000],
        ['opening', -1000, 1000, 0],
      ]);
      // It is free again.
      await applied(open(goal('Boat'), _money(1000)));
    });

    test('stays when there is more than that', () async {
      final car =
          ((await open(goal('Car'), _money(100))).json!['result']!
                  as Json)['itemId']!
              as String;
      await deposit(_pot(car), 50);
      await refuses(() => undo(car), 'undoUnavailable');
    });

    test('stays when something else has made it the same', () async {
      final car =
          ((await open(goal('Car'), _money(100))).json!['result']!
                  as Json)['itemId']!
              as String;
      final purchase = await record(savings, -100);
      await applied(assign(purchase, _fromGoal(car)));
      await refuses(() => undo(car), 'undoUnavailable');
      await deposit(_pot(car), 100);
      expect(await savedIn(car), 100);

      await refuses(() => undo(car), 'undoUnavailable');
    });

    test('is money, so the pot is deleted from today only', () async {
      final car =
          ((await open(goal('Car'), _money(100))).json!['result']!
                  as Json)['itemId']!
              as String;
      Future<Reply> delete(String from) =>
          server.command(token, 'deletePlanItem', {
            'itemId': car,
            'effectiveFrom': from,
            'reason': 'x',
            'moveTo': {'kind': 'goal', 'goalId': bike},
          });

      await refuses(
        () => delete('2026-12-25'),
        'invalidPayload',
        _field('effectiveFrom'),
      );
      await applied(delete('2026-12-24'));
      expect(await savedIn(bike), 100);
    });
  });

  group('a goal with money', () {
    Future<Reply> archive([Json? moveTo]) => server.command(
      token,
      'archiveGoal',
      {'goalId': trip, 'moveTo': ?moveTo},
    );
    Future<Reply> delete([Json? moveTo]) =>
        server.command(token, 'deletePlanItem', {
          'itemId': trip,
          'effectiveFrom': '2026-12-24',
          'reason': 'x',
          'moveTo': ?moveTo,
        });

    /// The cushion and the bike.
    Future<List<int>> left() async => [
      for (final view in (await feed()).savings) view.accumulated.minor ~/ 100,
    ];

    test('does not end without a place for it', () async {
      await deposit(_pot(trip), 500);

      for (final close in [archive, delete]) {
        for (final moveTo in [
          null,
          {'kind': 'goal'},
          {'kind': 'goal', 'goalId': trip},
        ]) {
          await refuses(() => close(moveTo), 'moveToRequired');
        }

        for (final id in [_unknownId, cushion]) {
          await refuses(
            () => close({'kind': 'goal', 'goalId': id}),
            'notFound',
          );
        }

        await refuses(
          () => close({'kind': 'cushion', 'goalId': bike}),
          'invalidPayload',
          _field('moveTo.goalId'),
        );
      }
    });

    test('gives it to the cushion', () async {
      await deposit(_pot(trip), 500);
      await applied(archive({'kind': 'cushion'}));

      expect(await left(), [500, 0]);
      expect(await events(), [
        ['move', -500, 500, 0],
        ['move', 500, 0, 500],
      ]);
      expect(
        await server.rows(
          'SELECT status, archived_at IS NOT NULL FROM plan_items '
          "WHERE id = '$trip'",
        ),
        [
          ['archived', true],
        ],
      );
      await refuses(() => archive({'kind': 'cushion'}), 'notFound');
    });

    test('gives it to another goal', () async {
      await deposit(_pot(trip), 300);
      await applied(delete({'kind': 'goal', 'goalId': bike}));
      expect(await left(), [0, 300]);
    });

    test('releases it', () async {
      await deposit(_pot(trip), 300);
      await applied(delete({'kind': 'release'}));
      expect(await left(), [0, 0]);
      expect(await events(), [
        ['move', -300, 300, 0],
      ]);
    });

    test('comes back without it', () async {
      await deposit(_pot(trip), 300);
      await applied(delete({'kind': 'cushion'}));
      final version = (await server.rows(
        'SELECT id::text FROM plan_versions ORDER BY rev DESC LIMIT 1',
      )).single.single;
      await send('undoPlanVersion', {'itemId': trip, 'versionId': version});
      expect(await saved(), [300, 0, 0]);
    });

    test('stays in the plan when its creation is undone', () async {
      final version = (await server.rows(
        "SELECT id::text FROM plan_versions WHERE item_id = '$trip'",
      )).single.single;
      await deposit(_pot(trip), 300);
      await refuses(
        () => server.command(token, 'undoPlanVersion', {
          'itemId': trip,
          'versionId': version,
        }),
        'undoUnavailable',
      );
    });

    test('is only a goal', () async {
      final line = await added({'type': 'peopleLine', 'amount': _money(1)});

      for (final id in [cushion, line]) {
        await refuses(
          () => server.command(token, 'archiveGoal', {'goalId': id}),
          'itemNotDeletable',
        );
      }

      await refuses(
        () => server.command(token, 'archiveGoal', {'goalId': _unknownId}),
        'notFound',
      );
      final rent = await added({
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money(300),
        'frequency': {'type': 'everyPeriod', 'day': 28},
        'accountId': card,
      });
      await refuses(
        () => server.command(token, 'deletePlanItem', {
          'itemId': rent,
          'effectiveFrom': '2026-12-24',
          'reason': 'x',
          'moveTo': {'kind': 'release'},
        }),
        'invalidPayload',
        _field('moveTo'),
      );
    });

    test('without money needs no place for it', () async {
      await applied(archive());
      await applied(
        server.command(token, 'archiveGoal', {
          'goalId': bike,
          'moveTo': {'kind': 'release'},
        }),
      );
      expect(await events(), isEmpty);
    });

    test('takes nothing once its end is planned', () async {
      await send('deletePlanItem', {
        'itemId': trip,
        'effectiveFrom': '2027-03-01',
        'reason': 'x',
      });
      final credit = await record(savings, 300);
      await refuses(
        () => assign(credit, _toSavings([(_pot(trip), 300)])),
        'notFound',
      );
    });
  });

  test('a correction does not turn an expense into an income', () async {
    final expense = await record(card, -250);
    Future<Reply> edit(int euros) => server.command(token, 'editTransaction', {
      'transactionId': expense,
      'amount': _money(euros),
    });
    await applied(assign(expense, _largeOther));

    await refuses(() => edit(250), 'invalidPayload', _field('amount'));
    await applied(edit(-260));

    // Without a purpose it can.
    await applied(unassign(expense, _largeOther));
    await applied(edit(250));
    expect(await numbers(), [1250, 500, 1000, -250, 1]);
    await applied(assign(expense, {'type': 'otherIncome'}));
    await refuses(() => edit(-250), 'invalidPayload', _field('amount'));
  });

  test('a payment marked before its expense came is offered it', () async {
    final rent = await added({
      'type': 'mandatoryPayment',
      'name': 'Rent',
      'amount': _money(300),
      'frequency': {'type': 'everyPeriod', 'day': 26},
      'accountId': card,
    });
    Future<void> mark(String kind, [String? transaction]) =>
        send('markPayment', {
          'itemId': rent,
          'occurrence': '2026-12-26',
          'mark': kind,
          'transactionId': ?transaction,
        });

    final expense = await spend(card, -300);

    for (final kind in ['outside', 'skipped']) {
      await mark(kind);
      expect((await feed()).suggestions, isEmpty, reason: kind);
    }

    await mark('paid');
    expect((await numbers())[3], 300);
    expect((await feed()).suggestions.single.toJson(), {
      'type': 'paymentMatch',
      'itemId': rent,
      'occurrence': '2026-12-26',
      'transactionId': expense,
    });

    await mark('paid', expense);
    expect((await numbers())[3], 0);
    expect((await feed()).suggestions, isEmpty);
  });

  group('the second side called an own transfer', () {
    for (final (name, isSpend) in [('a deposit', false), ('a spend', true)]) {
      for (final isPotFirst in [true, false]) {
        test('of $name keeps the pot, ${isPotFirst ? 'after' : 'before'} '
            'the other side', () async {
          if (isSpend) await deposit(_pot(trip), 200);
          final sign = isSpend ? -1 : 1;
          final pot = isSpend
              ? _fromGoal(trip)
              : _toSavings([(_pot(trip), 80)]);
          // Seen when neither has a pair: both have a purpose at once.
          Json purposeOf(bool isPot) => isPot
              ? {'assignment': pot}
              : {'assignment': _own, 'otherAccountId': savings};
          Json entryOf(bool isPot) => {
            ...entry(
              isPot ? savings : card,
              isPot ? 80 * sign : -80 * sign,
              'review',
            ),
            ...purposeOf(isPot),
          };

          final first = await recording(
            () => send('recordTransaction', entryOf(isPotFirst)),
          );
          final second = await recording(
            () => send('recordTransaction', entryOf(!isPotFirst)),
          );

          expect(await saved(), [0, isSpend ? 120 : 80, 0]);
          final last = (await transfers()).last;
          expect(last.take(2), unorderedEquals([first, second]));
          expect(last.skip(2), [pot, false]);
          expect([
            for (final event in await events()) event.first,
          ], isSpend ? ['spent'] : isEmpty);
          expect((await numbers()).last, 0);

          // Asked for either side it is one.
          await applied(unassign(isPotFirst ? second : first, pot));
          expect(await saved(), [0, isSpend ? 200 : 0, 0]);
        });
      }
    }

    test('waited in the review until now', () async {
      final credit = await record(savings, 300);
      final debit = await record(card, -299);
      await applied(assign(credit, _toSavings([(_pot(trip), 300)])));
      await server.rows(
        "UPDATE transactions SET amount = -30000 WHERE id = '$debit'",
      );

      await applied(assign(debit, _own, other: savings, isReview: true));

      expect(await saved(), [0, 300, 0]);
      expect((await numbers()).last, 0);
      expect((await history(debit)).last, [
        null,
        _toSavings([(_pot(trip), 300)]),
      ]);
    });
  });

  group('a deposit whose money is not there any more', () {
    late String credit;
    late Json shown;

    Object blocked(List<String> pots) => {'list': pots};

    /// Everything that would take it away.
    Future<void> stays(String id, Json shown, List<String> pots) async {
      for (final send in [
        () => unassign(id, shown),
        () => assign(id, _own, other: card),
        () => assign(id, _toSavings([(_pot(bike), 300)])),
        () => server.command(token, 'deleteTransaction', {'transactionId': id}),
        if (shown['type'] == 'toSavings')
          () => assign(id, {'type': 'otherIncome'}),
      ]) {
        await refuses(send, 'savingsUsed', blocked(pots));
      }
    }

    setUp(() async {
      credit = await record(savings, 300);
      shown = _toSavings([(_pot(trip), 300)]);
      await applied(assign(credit, shown));
    });

    test('stays while it is spent', () async {
      final spent = await record(savings, -260);
      await applied(assign(spent, _fromGoal(trip)));

      await stays(credit, shown, [trip]);
      await refuses(
        () => assign(credit, _toSavings([(_pot(trip), 259), (_pot(bike), 41)])),
        'savingsUsed',
        blocked([trip]),
      );
      // What is spent stays covered.
      final enough = _toSavings([(_pot(trip), 260), (_pot(bike), 40)]);
      await applied(assign(credit, enough));
      expect(await saved(), [0, 0, 40]);

      await applied(unassign(spent, _fromGoal(trip)));
      await applied(unassign(credit, enough));
      expect(await saved(), [0, 0, 0]);

      await deposit(_pot(trip), 100);
      expect(await saved(), [0, 100, 0]);
    });

    test('stays when it is moved with its goal', () async {
      await send('archiveGoal', {
        'goalId': trip,
        'moveTo': {'kind': 'goal', 'goalId': bike},
      });

      await stays(credit, shown, [trip]);
      expect(await savedIn(bike), 300);
    });

    test('of a rule stays too', () async {
      await saveRule();
      final byRule = await spend(savings, 100);
      final spent = await record(savings, -100);
      await applied(assign(spent, {'type': 'fromCushion', 'reason': 'x'}));

      await refuses(
        () => unassign(byRule, _toSavings([(_cushion, 100)])),
        'savingsUsed',
        blocked([cushion]),
      );
    });

    test('and a spend from a goal that is gone does not come back', () async {
      final spent = await record(savings, -210);
      await applied(assign(spent, _fromGoal(trip)));
      await send('archiveGoal', {
        'goalId': trip,
        'moveTo': {'kind': 'release'},
      });

      for (final send in [
        () => unassign(spent, _fromGoal(trip)),
        () => assign(spent, _own, other: card),
        () => assign(spent, _fromGoal(bike)),
        () => assign(spent, _largeOther),
        () => server.command(token, 'deleteTransaction', {
          'transactionId': spent,
        }),
      ]) {
        await refuses(send, 'savingsUsed', blocked([trip]));
      }
    });
  });

  test('a spend undone on a later day covers the same again', () async {
    await deposit(_pot(trip), 300);
    final spent = await record(savings, -250);
    await applied(assign(spent, _fromGoal(trip)));
    server.clock.advance(const Duration(days: 2));
    await applied(unassign(spent, _fromGoal(trip)));

    await applied(assign(spent, _fromGoal(trip)));

    expect((await events()).last, ['spent', -250, 300, 50]);
  });

  test('a goal with money is deleted from today only', () async {
    await deposit(_pot(trip), 300);
    Future<Reply> delete(String id, String from) =>
        server.command(token, 'deletePlanItem', {
          'itemId': id,
          'effectiveFrom': from,
          'reason': 'x',
          'moveTo': {'kind': 'goal', 'goalId': id == trip ? bike : trip},
        });

    await refuses(
      () => delete(trip, '2026-12-25'),
      'invalidPayload',
      _field('effectiveFrom'),
    );
    await applied(delete(trip, '2026-12-24'));
    expect(await savedIn(bike), 300);

    // Without money it can be planned.
    final empty = await added(goal('Empty'));
    await applied(delete(empty, '2027-03-01'));
  });

  for (final seed in [2, 3, 4]) {
    // 8 s alone, much longer next to other work.
    test(
      'no pot is ever below 0, $seed',
      timeout: const Timeout(Duration(minutes: 2)),
      () async {
        final random = Random(seed);
        T any<T>(List<T> all) => all[random.nextInt(all.length)];
        final goals = [trip, bike];
        final done = <String, int>{};
        final refused = <String, int>{};

        Future<List<List<Object?>>> live() => server.rows('''
        SELECT t.id::text, coalesce(r.assignment, t.assignment), t.amount,
          t.account_id::text, (SELECT o.id::text FROM transactions o
            WHERE o.transfer_id = t.transfer_id AND o.id <> t.id)
        FROM transactions t LEFT JOIN transfers r ON r.id = t.transfer_id
        WHERE t.deleted_at IS NULL ORDER BY t.occurred_at, t.id
      ''');
        Json target() => random.nextBool() ? _cushion : _pot(any(goals));
        Json moveTo() => any([
          {'kind': 'release'},
          {'kind': 'cushion'},
          {'kind': 'goal', 'goalId': any(goals)},
        ]);

        for (var step = 0; step < 160; step++) {
          if (step % 20 == 19) server.clock.advance(const Duration(days: 1));
          server.clock.advance(const Duration(minutes: 1));
          final [id, purpose, amount, account, other] = any([
            ...await live(),
            [_unknownId, null, 100, card, null],
          ]);
          final euros = (amount! as int).abs() ~/ 100;
          // The one that the pot of the savings account sees.
          final isCredit = (amount as int) > 0 == (account == savings);

          final (type, payload) = switch (random.nextInt(16)) {
            0 || 1 || 2 => (
              'recordTransaction',
              entry(
                any([card, savings, savings]),
                any([-300, -100, 100, 300]),
                any(['review', 'everyday']),
              ),
            ),
            3 || 4 || 5 || 6 || 7 || 8 => (
              'assign',
              {
                'transactionId': id,
                ...any([
                  if (isCredit) ...[
                    {
                      'assignment': _toSavings([(target(), euros)]),
                    },
                    {
                      'assignment': _toSavings([
                        (_cushion, euros - euros ~/ 3),
                        if (euros > 2) (_pot(any(goals)), euros ~/ 3),
                      ]),
                    },
                  ] else ...[
                    {'assignment': _fromGoal(any(goals))},
                    {
                      'assignment': {'type': 'fromCushion', 'reason': 'x'},
                    },
                  ],
                  {
                    'assignment': _own,
                    'otherAccountId': account == card ? savings : card,
                  },
                  {'assignment': _largeOther},
                ]),
              },
            ),
            9 || 10 => (
              'unassign',
              {'transactionId': id, 'assignment': purpose ?? _own},
            ),
            11 => ('cancelWithdrawal', {'transactionId': id}),
            12 || 13 || 14 => (
              'deleteTransaction',
              {'transactionId': id, 'otherSideId': ?other},
            ),
            _ => (
              random.nextBool() ? 'archiveGoal' : 'deletePlanItem',
              <String, Object?>{},
            ),
          };
          final reply = await server.command(token, type, switch (type) {
            'archiveGoal' => {'goalId': any(goals), 'moveTo': moveTo()},
            'deletePlanItem' => {
              'itemId': any(goals),
              'moveTo': moveTo(),
              'reason': 'x',
              'effectiveFrom': '${server.clock.now()}'.split(' ').first,
            },
            _ => payload,
          });
          expect(reply.status, anyOf(200, 422), reason: '$type $payload');
          final counts = reply.status == 200 ? done : refused;
          final code = '${reply.json!['code'] ?? type}';
          counts[code] = (counts[code] ?? 0) + 1;

          if (step % 15 == 14) {
            goals
              ..removeAt(0)
              ..add(await added(goal('G$step')));
          }

          // Not what the engine says, which hides what is below 0.
          final sums = {
            for (final [target, sum] in await server.rows('''
            SELECT target, sum(amount)::bigint FROM (
              SELECT s->'target' AS target,
                (s->'amount'->>'minor')::bigint AS amount
              FROM transfers r, jsonb_array_elements(CASE
                WHEN r.assignment->>'type' = 'toSavings'
                THEN r.assignment->'splits' ELSE '[]' END) s
              WHERE EXISTS (SELECT 1 FROM transactions t
                WHERE t.transfer_id = r.id AND t.deleted_at IS NULL)
              UNION ALL SELECT target, amount FROM savings_events
            ) parts GROUP BY target
          '''))
              (target! as Json)['itemId'] ?? cushion: sum! as int,
          };
          final shown = {
            for (final view in (await feed()).savings)
              view.itemId: view.accumulated.minor,
          };

          for (final MapEntry(key: pot, value: sum) in sums.entries) {
            expect(sum, shown[pot] ?? 0, reason: '$step $type $payload');
          }
        }

        expect(done, contains('cancelWithdrawal'));

        for (final type in ['assign', 'unassign', 'deleteTransaction']) {
          expect(done[type], greaterThan(3), reason: '$done $refused');
        }

        expect(refused, contains('savingsUsed'));
      },
    );
  }

  group('AC-180: a deleted transfer', () {
    Future<void> delete(String id, [String? other]) =>
        send('deleteTransaction', {'transactionId': id, 'otherSideId': ?other});

    /// The [transfers] that are not deleted.
    Future<List<List<Object?>>> alive() => server.rows('''
      SELECT debit_tx::text, credit_tx::text, assignment, by_rule
      FROM transfers r WHERE EXISTS (SELECT 1 FROM transactions t
        WHERE t.transfer_id = r.id AND t.deleted_at IS NULL)
    ''');

    test('to a pot lowers it by its amount', () async {
      final debit = await record(card, -500);
      final credit = await record(savings, 500);
      await applied(
        assign(debit, _toSavings([(_pot(trip), 300), (_cushion, 200)])),
      );
      expect(await saved(), [200, 300, 0]);

      await delete(credit, debit);

      expect(await saved(), [0, 0, 0]);
      expect(await numbers(), [1000, 500, 1000, 0, 0]);
    });

    test('from a pot gives back only what it has taken', () async {
      await deposit(_pot(trip), 300);
      final debit = await record(savings, -400);
      final credit = await record(card, 400);
      await applied(assign(debit, _fromGoal(trip)));
      expect(await saved(), [0, 0, 0]);

      await delete(debit, credit);

      expect(await saved(), [0, 300, 0]);
      expect((await events()).last, ['cancel', 300, 0, 300]);
    });

    test('with one side is deleted too', () async {
      await deposit(_pot(bike), 300);
      final spent = await record(savings, -100);
      await applied(assign(spent, _fromGoal(bike)));
      expect(await saved(), [0, 0, 200]);

      await delete(spent);

      expect(await saved(), [0, 0, 300]);

      final own = await record(card, -250);
      await applied(assign(own, _own, other: cash));
      await delete(own);
      expect(await numbers(), [1000, 500, 1300, 0, 0]);

      // Nothing waits for its other side any more.
      await record(cash, 250);
      expect((await numbers()).last, 1);
    });

    test('that waits in the review leaves it', () async {
      final debit = await record(card, -500);
      final credit = await record(savings, 500);
      expect((await numbers()).last, 1);

      await delete(credit, debit);

      expect(await numbers(), [1000, 500, 1000, 0, 0]);
    });

    test('and entered again does not take a rule twice', () async {
      await saveRule();
      final debit = await spend(card, -100);
      final credit = await spend(savings, 100);
      expect(await saved(), [100, 0, 0]);

      await delete(debit, credit);
      expect(await saved(), [0, 0, 0]);
      expect(await byRule(), isEmpty);

      await spend(card, -100);
      await spend(savings, 100);
      expect(await saved(), [100, 0, 0]);
    });

    for (final isCreditFirst in [false, true]) {
      final order = isCreditFirst ? 'the inflow first' : 'the expense first';

      /// The transfer of 100 is entered, deleted and entered again; [first] is
      /// done between the deletion and the new entry.
      Future<List<String>> enteredAgain(Future<void> Function() first) async {
        final debit = await record(card, -100);
        await delete(debit, await record(savings, 100));
        await first();

        return [
          for (final (account, euros) in [
            if (isCreditFirst) (savings, 100),
            (card, -100),
            if (!isCreditFirst) (savings, 100),
          ])
            await record(account, euros),
        ];
      }

      Future<void> isOne(List<int> inPots) async {
        expect(await saved(), inPots);
        expect(await alive(), [
          [isNotNull, isNotNull, isNotNull, isTrue],
        ]);
        expect(await numbers(), [900, 500, 1100, 0, 0]);
      }

      group('and entered again, $order,', () {
        test('is one for a rule for any account', () async {
          await enteredAgain(saveRule);

          await isOne([100, 0, 0]);
        });

        test('is one for a rule for this account', () async {
          await enteredAgain(() => saveRule(from: card));

          await isOne([100, 0, 0]);
        });

        test('is set aside once by two rules', () async {
          await enteredAgain(() async {
            await saveRule();
            await saveRule(from: card, target: _pot(trip));
          });

          await isOne([0, 100, 0]);
        });

        test('leaves what the user calls everyday spending alone', () async {
          await saveRule();
          await delete(await spend(card, -100), await spend(savings, 100));

          if (isCreditFirst) await spend(savings, 100);
          final debit = await spend(card, -100);
          if (!isCreditFirst) await spend(savings, 100);

          expect(await saved(), [100, 0, 0]);
          expect(await alive(), [
            [
              isNull,
              isNotNull,
              _toSavings([(_cushion, 100)]),
              true,
            ],
          ]);
          expect(await history(debit), isEmpty);
          expect(await numbers(), [900, 500, 1100, 100, 0]);
        });

        test('leaves what was called everyday in the review alone', () async {
          await saveRule();
          await delete(await spend(card, -100), await spend(savings, 100));
          final credit = isCreditFirst ? await record(savings, 100) : null;
          if (!isCreditFirst) {
            await record(card, -100);
            final [[item]] = await server.rows(
              "SELECT id::text FROM review_items WHERE status = 'waiting'",
            );
            await send('markEveryday', {'reviewItemId': item});
            await record(savings, 100);
          } else {
            await spend(card, -100);
          }

          expect(credit == null || (await alive()).length == 1, isTrue);
          expect((await alive()).single.first, isNull);
          expect(await saved(), [100, 0, 0]);
        });

        test('takes the side that the user has set aside', () async {
          final debit = await record(card, -100);
          await delete(debit, await record(savings, 100));
          if (isCreditFirst) await record(savings, 100);
          await recording(
            () => send('recordTransaction', {
              ...entry(card, -100, 'everyday'),
              'assignment': _toSavings([(_cushion, 100)]),
            }),
          );
          if (!isCreditFirst) await record(savings, 100);

          expect(await saved(), [100, 0, 0]);
          expect(await alive(), [
            [isNotNull, isNotNull, isNotNull, isFalse],
          ]);
          expect(await numbers(), [900, 500, 1100, 0, 0]);
        });

        test('stays two without a rule', () async {
          await enteredAgain(() async {});

          expect(await alive(), isEmpty);
          expect((await numbers()).last, 2);
        });
      });
    }

    test(
      'and entered again as everyday takes no rule for its account',
      () async {
        await saveRule(from: card);
        await delete(await spend(card, -100), await spend(savings, 100));

        await spend(card, -100);
        await spend(savings, 100);

        expect(await saved(), [0, 0, 0]);
        expect(await alive(), isEmpty);
        expect((await numbers())[3], 100);
      },
    );

    test(
      'and entered again joins what the user himself has set aside',
      () async {
        await delete(await spend(card, -100), await spend(savings, 100));
        final credit = await record(savings, 100);
        await applied(assign(credit, _toSavings([(_pot(trip), 100)])));

        final debit = await spend(card, -100);

        expect(await saved(), [0, 100, 0]);
        expect(await alive(), [
          [
            debit,
            credit,
            _toSavings([(_pot(trip), 100)]),
            false,
          ],
        ]);
      },
    );

    test('and entered again is one with the account of the rule', () async {
      Future<String> yesterday(int euros, String account) => recording(
        () => send('recordTransaction', {
          ...entry(account, euros, 'everyday'),
          'occurredAt': '2026-12-23T12:00:00Z',
        }),
      );

      await delete(await spend(card, -100), await yesterday(100, savings));
      await delete(await spend(card, -100), await spend(cash, 100));
      await saveRule(from: card);
      final credit = await yesterday(100, savings);
      // Nearer, but the rule is for another account.
      await spend(cash, 100);
      final debit = await record(card, -100);

      expect(await saved(), [100, 0, 0]);
      expect((await alive()).single.sublist(0, 2), [debit, credit]);
    });

    test('and entered again takes no rule after a cancelled one', () async {
      await saveRule(from: card);
      await delete(await spend(card, -100), await spend(savings, 100));
      final debit = await record(card, -100);
      final [[assignment]] = await server.rows(
        "SELECT assignment FROM transfers WHERE debit_tx = '$debit'",
      );
      await applied(unassign(debit, assignment! as Json));
      await delete(debit);
      expect(await saved(), [0, 0, 0]);
      await server.rows('DELETE FROM transfer_rules');
      await saveRule();

      // The rule for any account needs only the inflow.
      final credit = await spend(savings, 100);
      final [[again]] = await server.rows(
        "SELECT assignment FROM transfers WHERE credit_tx = '$credit'",
      );
      await applied(unassign(credit, again! as Json));
      await server.rows('DELETE FROM transfer_rules');
      await saveRule(from: card);

      await spend(card, -100);
      expect(await saved(), [0, 0, 0]);
      expect(await alive(), isEmpty);
    });
  });

  test('a spend that took nothing from a goal that is gone can be '
      'undone', () async {
    final spent = await record(savings, -100);
    await applied(assign(spent, _fromGoal(trip)));
    expect((await events()).single, ['spent', 0, 0, 0]);
    await send('deletePlanItem', {
      'itemId': trip,
      'reason': 'x',
      'effectiveFrom': '2026-12-24',
    });

    await applied(unassign(spent, _fromGoal(trip)));

    expect(await transfers(), isEmpty);
    expect(await events(), hasLength(1));
  });

  test('a recorded transaction says which one it was joined with', () async {
    Future<Json> result(String account, int euros, [Json more = const {}]) =>
        send('recordTransaction', {
          ...entry(account, euros, 'everyday'),
          ...more,
        }).then((result) => result! as Json);

    final debit = await result(card, -30);
    expect(debit, {'transactionId': (await transactions()).single});

    final credit = await result(cash, 30);
    expect(credit, {
      'transactionId': isNot(debit['transactionId']),
      'otherSideId': debit['transactionId'],
    });

    // One side that waits for the other is not joined yet.
    final own = await result(card, -40, {
      'assignment': _own,
      'otherAccountId': cash,
    });
    expect(own.keys, ['transactionId']);
    expect((await result(cash, 40))['otherSideId'], own['transactionId']);
  });

  group('two devices', () {
    late String other;

    setUp(() async {
      other = await server.token('anna', _password, deviceId: deviceB);
    });

    Future<void> onlyOne(List<Future<Reply>> sent) async {
      final replies = await Future.wait(sent);
      expect([for (final reply in replies) reply.status]..sort(), [200, 422]);
    }

    test('assign one transfer once', () async {
      final credit = await record(savings, 300);

      await onlyOne([
        for (final (by, goal) in [(token, trip), (other, bike)])
          assign(
            credit,
            _toSavings([(_pot(goal), 300)]),
            isReview: true,
            by: by,
          ),
      ]);

      expect((await saved()).reduce((a, b) => a + b), 300);
      expect(await transfers(), hasLength(1));
    });

    test('move the money of a goal once', () async {
      await deposit(_pot(trip), 300);

      await onlyOne([
        for (final by in [token, other])
          server.command(by, 'archiveGoal', {
            'goalId': trip,
            'moveTo': {'kind': 'cushion'},
          }),
      ]);

      expect((await feed()).savings.first.accumulated.minor, 30000);
    });
  });

  test('a command that is sent again is applied once', () async {
    await deposit(_pot(trip), 400);
    final expense = await record(savings, -100);
    final credit = await record(savings, 300);

    for (final (type, payload) in <(String, Json)>[
      (
        'saveTransferRule',
        {'toAccountId': savings, 'amount': _money(150), 'target': _cushion},
      ),
      (
        'assign',
        {
          'transactionId': credit,
          'assignment': _toSavings([(_pot(bike), 300)]),
        },
      ),
      ('assign', {'transactionId': expense, 'assignment': _fromGoal(trip)}),
      ('unassign', {'transactionId': expense, 'assignment': _fromGoal(trip)}),
      ('assign', {'transactionId': expense, 'assignment': _fromGoal(trip)}),
      ('cancelWithdrawal', {'transactionId': expense}),
      (
        'recordTransaction',
        {
          ...entry(savings, 70, 'everyday'),
          'assignment': _toSavings([(_cushion, 70)]),
        },
      ),
      ('recordTransaction', entry(savings, 150, 'everyday')),
      (
        'archiveGoal',
        {
          'goalId': trip,
          'moveTo': {'kind': 'cushion'},
        },
      ),
    ]) {
      final id = server.random.uuid();
      final first = await server.command(token, type, payload, id: id);
      expect(first.status, 200, reason: '$type ${first.json}');
      await server.sync(token);
      final before = await server.dump();

      final again = await server.command(token, type, payload, id: id);

      expect(again.json, first.json, reason: type);
      expect(await server.dump(), before, reason: type);
    }

    expect(
      [for (final view in (await feed()).savings) view.accumulated.minor],
      [62000, 30000],
    );
  });

  test('the ids of another user are not found', () async {
    final boris = await newUser('boris');
    final foreignCard = await createAccount('C', 'everyday', 0, by: boris);
    final foreign = await createAccount('S', 'savings', 0, by: boris);
    final foreignGoal = await added(goal('G', account: foreign), by: boris);
    final debit = await record(card, -300);
    await deposit(_pot(trip), 250);

    for (final (type, payload) in <(String, Json)>[
      (
        'addPlanItem',
        {
          'kind': 'goal',
          'data': goal('Car', account: foreign),
          'effectiveFrom': '2026-12-24',
          'opening': _money(1),
        },
      ),
      (
        'assign',
        {
          'transactionId': debit,
          'assignment': _own,
          'otherAccountId': foreignCard,
        },
      ),
      (
        'assign',
        {
          'transactionId': debit,
          'assignment': _toSavings([(_pot(foreignGoal), 300)]),
        },
      ),
      (
        'assign',
        {'transactionId': debit, 'assignment': _fromGoal(foreignGoal)},
      ),
      for (final wrong in [
        {'fromAccountId': foreignCard},
        {'target': _pot(foreignGoal)},
      ])
        (
          'saveTransferRule',
          {
            'toAccountId': savings,
            'amount': _money(100),
            'target': _cushion,
            ...wrong,
          },
        ),
      (
        'archiveGoal',
        {
          'goalId': trip,
          'moveTo': {'kind': 'goal', 'goalId': foreignGoal},
        },
      ),
      (
        'deletePlanItem',
        {
          'itemId': trip,
          'effectiveFrom': '2026-12-24',
          'reason': 'x',
          'moveTo': {'kind': 'goal', 'goalId': foreignGoal},
        },
      ),
    ]) {
      await refuses(() => server.command(token, type, payload), 'notFound');
    }
  });

  test('the other devices get every change of a transfer', () async {
    final debit = await record(card, -300);
    await applied(assign(debit, _own, other: cash));
    var rev = (await feed()).rev;

    Future<Change> change(String entity) async {
      final batch = SyncBatch.fromJson(
        (await server.sync(token, since: rev)).json,
      );

      return batch.changes.singleWhere((change) => change.entity == entity);
    }

    final credit = await record(cash, 300);
    final joined = (await change('transfers')).row!;
    expect(
      [joined['debit_tx'], joined['credit_tx'], joined['other_account']],
      [debit, credit, null],
    );

    final single = await record(card, -450);
    await applied(assign(single, _own, other: cash));
    rev = (await feed()).rev;
    await applied(unassign(single, _own));
    expect((await change('transfers')).op, ChangeOp.delete);
    expect((await change('transactions')).row!['transfer_id'], isNull);
  });
}
