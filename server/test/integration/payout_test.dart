import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_server/src/engine/everyday_spending.dart';
import 'package:vektor_server/src/engine/state_loader.dart';
import 'package:vektor_server/src/engine/user_state.dart' show UserState;
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';

typedef Json = Map<String, Object?>;

Json _money(num euros) => {'minor': (euros * 100).round(), 'currency': 'EUR'};

const _cushion = {'type': 'cushion'};
const _skip = {'type': 'skip'};

Json _set(num euros) => {'type': 'setAmount', 'amount': _money(euros)};

Json _extra(num euros) => {
  'type': 'extraContribution',
  'amount': _money(euros),
};

Json _move(String date) => {'type': 'moveDate', 'date': date};

Json _pot(String id) => {'type': 'goal', 'itemId': id};

Json _corridor(num usual, num cautious) => {
  'usual': _money(usual),
  'cautious': _money(cautious),
};

num _eur(Money amount) => amount.minor / 100;

/// The setup ends on December 24 with 1000 on the card. The payouts are on the
/// 15th, 2400 or 1800. The time zone is Berlin, an hour before UTC.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String savings;
  late String schedule;
  late String income;

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  /// Moves the clock to [moment], for example '2027-01-15 12:00', in UTC.
  void go(String moment) {
    final [date, time] = moment.split(' ');
    final to = DateTime.parse('${date}T$time:00Z');
    server.clock.advance(to.difference(server.clock.now()));
  }

  LocalDate today() {
    final now = server.clock.now().add(const Duration(hours: 1));

    return LocalDate(now.year, now.month, now.day);
  }

  Future<String> account(String name, String type, num euros) async {
    final result = await send('createAccount', {
      'name': name,
      'type': type,
      'currencyRole': 'primary',
      'balance': _money(euros),
    });

    return (result! as Json)['accountId']! as String;
  }

  Future<String> add(Json data, {String? from, num? opening}) async {
    final result = await send('addPlanItem', {
      'kind': data['type'],
      'data': data,
      'effectiveFrom': from ?? '${today()}',
      if (opening != null) 'opening': _money(opening),
    });

    return (result! as Json)['itemId']! as String;
  }

  Future<Reply> revise(String item, Json data, {String? from}) =>
      server.command(token, 'revisePlanItem', {
        'itemId': item,
        'data': data,
        'effectiveFrom': from ?? '${today()}',
        'reason': 'New terms',
      });

  Json payment(num euros, int dayOfMonth, {String name = 'Rent'}) => {
    'type': 'mandatoryPayment',
    'name': name,
    'amount': _money(euros),
    'frequency': {'type': 'everyPeriod', 'day': dayOfMonth},
    'accountId': card,
  };

  Json amount(String type, num euros) => {
    'type': type,
    'amount': _money(euros),
  };

  Json event(num euros, String date) => {
    'type': 'yearlyEvent',
    'name': 'Birthday',
    'date': date,
    'amount': _money(euros),
    'repeats': false,
  };

  Json incomeOf(num usual, num cautious) => {
    'type': 'expectedIncome',
    for (final (kind, value) in [('usual', usual), ('cautious', cautious)])
      kind: {'type': 'incomeAmount', 'value': _money(value)},
  };

  Json goal(num target, {String? date, num? contribution}) => {
    'type': 'goal',
    'name': 'Trip',
    'accountId': savings,
    'target': _money(target),
    'kind': date == null ? 'asap' : 'byDate',
    'date': ?date,
    if (contribution != null) 'contribution': _money(contribution),
  };

  Json cushionData(num contribution) => {
    'type': 'cushion',
    'accountId': savings,
    'size': _money(3000),
    'contribution': _money(contribution),
  };

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    });
    card = await account('Card', 'everyday', 1000);
    savings = await account('Savings', 'savings', 0);
    schedule = await add({
      'type': 'incomeSchedule',
      'day': 15,
      'accountId': card,
    });
    income = await add(incomeOf(2400, 1800));
    await send('updateSettings', {'setupStep': 'done'});
    go('2026-12-24 12:00');
  });

  Future<List<List<Object?>>> rows(String sql) => server.rows(sql);

  /// Puts [euros] on the savings account.
  Future<void> haveSavings(num euros) => send('recordBalance', {
    'accountId': savings,
    'amount': _money(euros),
    'kind': 'available',
    'at': server.clock.now().toIso8601String(),
  });

  /// Undoes the last version of [item].
  Future<Reply> undo(String item) async =>
      server.command(token, 'undoPlanVersion', {
        'itemId': item,
        'versionId': (await rows(
          "SELECT id::text FROM plan_versions WHERE item_id = '$item' "
          'ORDER BY seq DESC LIMIT 1',
        )).single.single,
      });

  /// The id of the new transaction, a minute after the one before.
  Future<String> record(
    num euros, {
    String? on,
    String? at,
    String intent = 'review',
  }) async {
    server.clock.advance(const Duration(minutes: 1));
    final before = {
      for (final row in await rows('SELECT id::text FROM transactions'))
        row.single,
    };
    await send('recordTransaction', {
      'accountId': on ?? card,
      'amount': _money(euros),
      'occurredAt': at == null
          ? server.clock.now().toIso8601String()
          : '${at.replaceFirst(' ', 'T')}:00Z',
      'intent': intent,
    });

    return (await rows('SELECT id::text FROM transactions'))
            .map((row) => row.single)
            .firstWhere((id) => !before.contains(id))!
        as String;
  }

  /// The same, from the app of the bank of the card.
  Future<String> notified(
    num euros, {
    bool isHold = false,
    String? sourceRef,
    bool isParsed = true,
  }) async {
    server.clock.advance(const Duration(minutes: 1));
    await send('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'accountId': card,
      'silenceDays': 3,
      'warningHidden': false,
    });
    final ref = sourceRef ?? server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': ref.replaceAll('-', '') * 2,
      'package': 'com.example.bank',
      'postedAt': server.clock.now().toIso8601String(),
      if (isParsed)
        'parsed': {
          'amount': _money(euros),
          'isHold': isHold,
          'balanceKind': 'available',
        },
    });

    return (await rows(
          "SELECT id::text FROM transactions WHERE source_ref = '$ref' "
          "UNION ALL SELECT id::text FROM review_items WHERE source_ref = '$ref'",
        )).first.single!
        as String;
  }

  /// The possible duplicates: item, the later one, the first one.
  Future<List<List<Object?>>> pairs() => rows(
    'SELECT id::text, transaction_id::text, other_transaction_id::text '
    "FROM review_items WHERE kind = 'duplicate' AND status = 'waiting'",
  );

  Future<void> decided(String later, String decision) async {
    final item = (await pairs()).singleWhere((pair) => pair[1] == later);
    await send('resolveDuplicate', {
      'reviewItemId': item.first,
      'decision': decision,
    });
  }

  /// A transfer from the card to [target]. Only its debit is visible.
  Future<String> deposit(Json target, num euros, {String? at}) async {
    final id = await record(-euros, at: at);
    await send('assign', {
      'transactionId': id,
      'assignment': {
        'type': 'toSavings',
        'splits': [
          {'target': target, 'amount': _money(euros)},
        ],
      },
    });

    return id;
  }

  Json mark(String item, String? occurrence, String mark) => {
    'item': {'itemId': item, 'occurrence': ?occurrence},
    'mark': mark,
  };

  Future<Reply> confirm(
    String expected,
    num euros, {
    String? actual,
    String? transactionId,
    List<Json> marks = const [],
    List<Json> deviations = const [],
    Json? surplusTo,
    String? by,
    String? id,
  }) => server.command(by ?? token, 'confirmPayout', {
    'expectedDate': expected,
    'amount': _money(euros),
    'actualDate': actual ?? expected,
    'transactionId': ?transactionId,
    'closingMarks': marks,
    if (deviations.isNotEmpty) 'deviations': deviations,
    'surplusTo': ?surplusTo,
  }, id: id);

  /// The id of the payout.
  Future<String> confirmed(
    String expected,
    num euros, {
    String? actual,
    String? transactionId,
    List<Json> marks = const [],
    List<Json> deviations = const [],
    Json? surplusTo,
  }) async {
    final reply = await confirm(
      expected,
      euros,
      actual: actual,
      transactionId: transactionId,
      marks: marks,
      deviations: deviations,
      surplusTo: surplusTo,
    );
    expect(reply.status, 200, reason: '${reply.json}');

    return (reply.json!['result']! as Json)['payoutId']! as String;
  }

  Future<Reply> noPayout(
    String expected, {
    String? actual,
    List<Json> marks = const [],
    List<Json> deviations = const [],
    String? by,
    String? id,
  }) => server.command(by ?? token, 'confirmPayout', {
    'expectedDate': expected,
    'amount': _money(0),
    'actualDate': actual ?? expected,
    'noPayout': true,
    'closingMarks': marks,
    if (deviations.isNotEmpty) 'deviations': deviations,
  }, id: id);

  /// The id of the payout 0.
  Future<String> missed(String expected, {List<Json> marks = const []}) async {
    final reply = await noPayout(expected, marks: marks);
    expect(reply.status, 200, reason: '${reply.json}');

    return (reply.json!['result']! as Json)['payoutId']! as String;
  }

  Future<Reply> answer(String inflow, {bool isPayout = true, String? by}) =>
      server.command(by ?? token, 'answerDelayedPayout', {
        'transactionId': inflow,
        'isPayout': isPayout,
      });

  Future<Reply> correct(
    String payout,
    num euros, {
    String? reason = 'Counted again',
    String? by,
    String? id,
  }) => server.command(by ?? token, 'correctPayout', {
    'payoutId': payout,
    'amount': _money(euros),
    'reason': ?reason,
  }, id: id);

  Future<Reply> replace(String payout, String inflow, {String? reason}) =>
      server.command(token, 'replacePayoutTransaction', {
        'payoutId': payout,
        'transactionId': inflow,
        'reason': ?reason,
      });

  /// A payout: amount, inflow, whether there was none, and its history: was,
  /// became, reason.
  Future<List<Object?>> payoutOf(String id) async {
    final [amount, inflow, isMissing, history] = (await rows(
      'SELECT amount, transaction_id::text, no_payout, history FROM payouts '
      "WHERE id = '$id'",
    )).single;

    return [
      (amount! as int) / 100,
      inflow,
      isMissing,
      [
        for (final entry in (history ?? <Object?>[]) as List<Object?>)
          if (entry case {
            'at': final String _,
            'was': {'minor': final int was},
            'became': {'minor': final int became},
          })
            [was / 100, became / 100, entry['reason']],
      ],
    ];
  }

  Future<Object?> purposeOf(String transaction) async => (await rows(
    "SELECT assignment->>'type' FROM transactions WHERE id = '$transaction'",
  )).single.single;

  Future<FeedView> feed() async {
    final reply = await server.sync(token, feedFor: '${today()}');

    return SyncBatch.fromJson(reply.json).feed!;
  }

  Future<num> onCard() async =>
      _eur((await feed()).current.balances.first.available);

  /// "Is this the delayed payout?": the inflows.
  Future<List<String>> delayed() async => [
    for (final suggestion in (await feed()).suggestions)
      if (suggestion case DelayedPayoutCandidate(:final transactionId))
        transactionId,
  ];

  Future<PayoutToConfirm?> toConfirm() async =>
      (await feed()).suggestions.whereType<PayoutToConfirm>().firstOrNull;

  Future<num> canSpend() async => _eur((await feed()).canSpend.untilPayout);

  Future<Map<String, num>> terms() async => {
    for (final term in (await feed()).canSpend.terms)
      term.kind.name: _eur(term.amount),
  };

  Future<SavingsView> pot(String item) async =>
      (await feed()).savings.singleWhere((view) => view.itemId == item);

  Json change(String item, Json change, {String? on}) => {
    'item': {'itemId': item, 'occurrence': ?on},
    'change': change,
  };

  Json part(Json target, num euros) => {
    'target': target,
    'amount': _money(euros),
  };

  Future<String> openPeriod() async =>
      (await rows("SELECT id::text FROM periods WHERE status = 'open'"))
              .single
              .single!
          as String;

  Future<Reply> deviate(
    String item,
    Json to, {
    String? on,
    String? period,
    String? reason,
    String? by,
    String? id,
  }) async => server.command(by ?? token, 'setDeviation', {
    'periodId': period ?? await openPeriod(),
    ...change(item, to, on: on),
    'reason': ?reason,
  }, id: id);

  Future<void> deviated(String item, Json to, {String? on}) async {
    final reply = await deviate(item, to, on: on);
    expect(reply.status, 200, reason: '${reply.json}');
  }

  Future<AllocationView> allocation() async =>
      (await feed()).current.allocation!;

  Future<num> free() async => _eur((await allocation()).free);

  /// The cuts that are offered: item, now, offered.
  Future<List<(String, num, num)>> cuts() async => [
    for (final AllocationCut(:item, :from, :to) in (await allocation()).cuts)
      (item.itemId, _eur(from), _eur(to)),
  ];

  /// The deviations of [item]: day, change, the start of the period.
  Future<List<List<Object?>>> deviationsOf(String item) => rows(
    'SELECT d.occurrence::text, d.change, p.start_date::text '
    'FROM deviations d JOIN periods p ON p.id = d.period_id '
    "WHERE d.item_id = '$item' ORDER BY d.occurrence, d.rev",
  );

  Future<Object?> versions() async =>
      (await rows('SELECT count(*)::int FROM plan_versions')).single.single;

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

  /// The periods: kind, first day, end, next payout.
  Future<List<List<Object?>>> periods() => rows(
    'SELECT kind, start_date::text, end_date::text, next_expected_date::text '
    'FROM periods ORDER BY start_date, end_date',
  );

  /// The marks of [item]: day, mark, the start of its period and of the one it
  /// was carried to.
  Future<List<List<Object?>>> marksOf(String item) => rows(
    'SELECT m.occurrence::text, m.mark, p.start_date::text, c.start_date::text '
    'FROM item_marks m LEFT JOIN periods p ON p.id = m.period_id '
    'LEFT JOIN periods c ON c.id = m.carried_to '
    "WHERE m.item_id = '$item' ORDER BY m.occurrence",
  );

  /// All that a closed period has remembered.
  Future<List<Object?>> snapshotOf(String start) async => [
    for (final sql in [
      "SELECT p::text FROM periods p WHERE start_date = '$start'",
      'SELECT o::text FROM payouts o JOIN periods p ON p.payout_id = o.id '
          "WHERE p.start_date = '$start'",
      'SELECT m::text FROM item_marks m JOIN periods p '
          'ON p.id = coalesce(m.carried_to, m.period_id) '
          "WHERE p.start_date = '$start' ORDER BY m.id",
      'SELECT e::text FROM reserve_entries e JOIN periods p '
          "ON p.id = e.period_id WHERE p.start_date = '$start' ORDER BY e.id",
      'SELECT d::text FROM deviations d JOIN periods p ON p.id = d.period_id '
          "WHERE p.start_date = '$start' ORDER BY d.id",
      "SELECT e::text FROM savings_events e WHERE kind = 'deadline_passed' "
          'ORDER BY e.id',
    ])
      await rows(sql),
  ];

  Future<UserState> load() async {
    final [[id]] = await rows('SELECT id::text FROM users');

    return SyncStore(server.db).snapshot(
      UserId(id! as String),
      (db) async => (await StateLoader.load(db))!,
    );
  }

  test('S-10h: the first payout closes the initial period', () async {
    final rent = await add(payment(100, 28));
    final party = await add(event(200, '2027-01-05'));
    await add(amount('everydaySpending', 900));
    await add(amount('peopleLine', 300));
    final trip = await add(goal(3000, contribution: 300));
    expect(await terms(), {'balances': 1000, 'payments': -100, 'events': -200});

    go('2027-01-15 12:00');
    final inflow = await record(2000);

    // There is no list of what is open.
    await refuses(
      () => confirm(
        '2027-01-15',
        2000,
        marks: [mark(rent, '2026-12-28', 'skipped')],
      ),
      'invalidPayload',
      'payload.closingMarks',
    );
    final payout = await confirmed('2027-01-15', 2000, transactionId: inflow);

    expect(await periods(), [
      ['initial', '2026-12-24', '2027-01-15', '2027-01-15'],
      ['regular', '2027-01-15', null, '2027-02-15'],
    ]);
    expect(await marksOf(rent), [
      ['2026-12-28', 'not_marked', '2026-12-24', null],
    ]);
    expect(await marksOf(party), [
      ['2027-01-05', 'not_marked', '2026-12-24', null],
    ]);
    expect(await marksOf(trip), isEmpty);
    expect(await rows('SELECT 1 FROM reserve_entries'), isEmpty);
    // There was no forecast at the start.
    expect(
      await rows(
        'SELECT id::text, expected_date::text, actual_date::text, amount, '
        'transaction_id::text, expected_at_confirm, forecast_at_prev_open, '
        'no_payout FROM payouts',
      ),
      [
        [
          payout,
          '2027-01-15',
          '2027-01-15',
          200000,
          inflow,
          _corridor(2400, 1800),
          null,
          false,
        ],
      ],
    );
    expect(
      await rows("SELECT assignment FROM transactions WHERE id = '$inflow'"),
      [
        [
          {'type': 'payout', 'payoutId': payout},
        ],
      ],
    );
    expect(await terms(), {
      'balances': 3000,
      'contributions': -300,
      'payments': -100,
      'line': -300,
    });
    final current = (await feed()).current;
    expect((current.reviewCount, _eur(current.everydaySpent!)), (0, 0));
  });

  test('S-10b: a payout is confirmed once', () async {
    final other = await server.token('anna', _password, deviceId: deviceB);
    go('2027-01-15 12:00');

    // Two devices at once, each with its own amount.
    late List<Reply> replies;
    await server.overtake(
      () async => replies = await Future.wait([
        confirm('2027-01-15', 2000),
        confirm('2027-01-15', 2100, by: other),
      ]),
      [],
      requests: 2,
    );
    expect([for (final reply in replies) reply.status], [200, 200]);
    expect(replies.first.json!['result'], replies.last.json!['result']);
    final payouts = await rows('SELECT id::text, amount FROM payouts');
    expect(payouts, hasLength(1));
    expect(payouts.single.last, anyOf(200000, 210000));
    expect(await periods(), hasLength(2));

    // The answer was lost, a second tap, another day and another transaction.
    go('2027-01-16 12:00');
    final rev = (await server.sync(token)).json!['rev'];
    for (final again in [
      () => confirm('2027-01-15', 2000),
      () => confirm('2027-01-15', 5, actual: '2027-01-16'),
      () => confirm('2027-01-15', 5, transactionId: _unknownId),
      () =>
          confirm('2027-01-15', 5, marks: [mark(_unknownId, null, 'skipped')]),
    ]) {
      expect((await again()).json!['result'], replies.first.json!['result']);
    }
    expect((await server.sync(token)).json!['rev'], rev);

    // Also after the next one.
    go('2027-02-15 12:00');
    const id = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
    final second = await confirm('2027-02-15', 2000, id: id);
    expect(second.status, 200);
    expect((await confirm('2027-02-15', 2000, id: id)).json, second.json);
    expect(
      (await confirm('2027-01-15', 2000)).json!['result'],
      replies.first.json!['result'],
    );
    expect(await periods(), hasLength(3));
  });

  test('S-4d: the payday stays, the period starts with the money', () async {
    go('2027-01-17 12:00');
    await confirmed('2027-01-15', 2000, actual: '2027-01-17');

    expect((await periods()).last, [
      'regular',
      '2027-01-17',
      null,
      '2027-02-15',
    ]);
    expect(
      await rows('SELECT expected_date::text, actual_date::text FROM payouts'),
      [
        ['2027-01-15', '2027-01-17'],
      ],
    );
  });

  group('S-10c: what is left open', () {
    late String rent;
    late String gym;
    late String tax;
    late String loan;
    late String party;
    late String bike;
    late String trip;
    late String cushion;

    /// The period of January 15 with 3000 on the card. The rent, the gym, the
    /// tax, the loan and the event are open, and so are a goal, one by a date
    /// and the cushion, each after 100.
    setUp(() async {
      rent = await add(payment(300, 20));
      gym = await add(payment(50, 21, name: 'Gym'));
      tax = await add(payment(70, 22, name: 'Tax'));
      loan = await add(payment(20, 23, name: 'Loan'));
      party = await add(event(200, '2027-01-25'));
      bike = await add(goal(3000, contribution: 300));
      trip = await add(goal(900, date: '2027-03-15'));
      cushion = await add(cushionData(250));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000, transactionId: await record(2000));

      for (final target in [_pot(bike), _pot(trip), _cushion]) {
        await deposit(target, 100);
      }

      go('2027-02-15 12:00');
    });

    test('stays, or is carried to the next period once', () async {
      expect(await terms(), {
        'balances': 2700,
        'contributions': -200 - 200 - 150,
        'payments': -440,
        'events': -200,
      });

      await confirmed(
        '2027-02-15',
        2000,
        marks: [
          mark(rent, '2027-01-20', 'carried'),
          mark(gym, '2027-01-21', 'skipped'),
          mark(tax, '2027-01-22', 'outside'),
          mark(party, '2027-01-25', 'carried'),
          mark(bike, null, 'carried'),
          mark(cushion, null, 'skipped'),
        ],
      );

      const n = '2027-01-15';
      const next = '2027-02-15';
      expect(await marksOf(rent), [
        ['2027-01-20', 'carried', n, next],
      ]);
      expect(await marksOf(gym), [
        ['2027-01-21', 'skipped', n, null],
      ]);
      expect(await marksOf(tax), [
        ['2027-01-22', 'outside', n, null],
      ]);
      expect(await marksOf(loan), [
        ['2027-01-23', 'not_marked', n, null],
      ]);
      expect(await marksOf(party), [
        ['2027-01-25', 'carried', n, next],
      ]);
      expect(await marksOf(bike), [
        [n, 'carried', n, next],
      ]);
      expect(await marksOf(trip), [
        [n, 'not_marked', n, null],
      ]);
      expect(await marksOf(cushion), [
        [n, 'skipped', n, null],
      ]);

      // 440 of February and 300 of January; 300 and the 200 that were left; for
      // the trip (900 - 100) / 2; 250 for the cushion, nothing is added.
      expect(await terms(), {
        'balances': 2700,
        'contributions': -500 - 400 - 250,
        'payments': -740,
        'events': -200,
      });
      expect(_eur((await pot(bike)).accumulated), 100);
      final payments = (await feed()).current.payments;
      expect(
        [for (final p in payments) ('${p.occurrence}', p.mark.name)].first,
        ('2027-01-20', 'unpaid'),
      );
      expect(payments, hasLength(5));

      // In the period after it there is nothing of them.
      go('2027-03-15 12:00');
      await refuses(
        () => confirm(
          '2027-03-15',
          2000,
          marks: [mark(rent, '2027-01-20', 'carried')],
        ),
        'invalidPayload',
        'payload.closingMarks[0].mark',
      );
      await confirmed('2027-03-15', 2000);
      expect(await terms(), {
        'balances': 2700,
        'contributions': -300 - 800 - 250,
        'payments': -440,
      });
      // The first period still says that it was carried.
      expect((await marksOf(rent)).first, [
        '2027-01-20',
        'not_marked',
        n,
        next,
      ]);
    });

    test('a carried payment is paid in the new period', () async {
      await confirmed(
        '2027-02-15',
        2000,
        marks: [mark(rent, '2027-01-20', 'carried')],
      );
      final before = await canSpend();
      const carried = ['2027-01-20', 'carried', '2027-01-15', '2027-02-15'];
      Future<void> marks(String kind, [String? transaction]) =>
          send('markPayment', {
            'itemId': rent,
            'occurrence': '2027-01-20',
            'mark': kind,
            'transactionId': ?transaction,
          });

      for (final kind in ['paid', 'skipped', 'outside']) {
        await marks(kind);
        expect(await marksOf(rent), [
          ['2027-01-20', kind, '2027-01-15', '2027-02-15'],
        ]);
        expect(await canSpend(), before + 300, reason: kind);

        // Not a second time, and the payment is not lost.
        await marks('unpaid');
        final rev = (await server.sync(token)).json!['rev'];
        await marks('unpaid');
        expect((await server.sync(token)).json!['rev'], rev);
        expect(await marksOf(rent), [carried]);
        expect(await canSpend(), before, reason: kind);
      }

      final expense = await record(-300);
      await marks('paid', expense);
      expect(await canSpend(), before);
      await send('unassign', {
        'transactionId': expense,
        'assignment': {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2027-01-20',
        },
      });
      expect(await marksOf(rent), [carried]);
      expect(await canSpend(), before - 300);
    });

    test('the marks are those of what is open', () async {
      await send('markPayment', {
        'itemId': gym,
        'occurrence': '2027-01-21',
        'mark': 'paid',
      });

      for (final (marks, code, field) in [
        ([mark(_unknownId, '2027-01-20', 'skipped')], 'notFound', null),
        // Paid by now, of another day, of the next period, without a day.
        for (final (item, occurrence) in [
          (gym, '2027-01-21'),
          (rent, '2026-12-20'),
          (rent, '2027-02-20'),
          (rent, null),
          (bike, '2027-01-15'),
          (income, null),
        ])
          (
            [mark(item, occurrence, 'skipped')],
            'invalidPayload',
            'payload.closingMarks[0].item',
          ),
        (
          [
            mark(rent, '2027-01-20', 'skipped'),
            mark(rent, '2027-01-20', 'carried'),
          ],
          'invalidPayload',
          'payload.closingMarks[1].item',
        ),
        // A contribution comes only with a transfer; that of a goal by a date
        // is computed again.
        ([mark(bike, null, 'outside')], 'invalidPayload', 'mark'),
        ([mark(cushion, null, 'outside')], 'invalidPayload', 'mark'),
        ([mark(trip, null, 'carried')], 'invalidPayload', 'mark'),
      ]) {
        await refuses(
          () => confirm('2027-02-15', 2000, marks: marks),
          code,
          field == 'mark' ? 'payload.closingMarks[0].mark' : field,
        );
      }
    });
  });

  test('S-6d: the rest of the line goes to the reserve', () async {
    final cushion = await add(cushionData(0));
    await add(amount('peopleLine', 300));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);

    Future<void> forPeople(num euros, {String? at}) async {
      final id = await record(-euros, at: at);
      await rows(
        "UPDATE transactions SET assignment = '{\"type\": "
        "\"peopleUnexpected\"}' WHERE id = '$id'",
      );
    }

    Future<List<List<Object?>>> entries() => rows(
      'SELECT e.kind, amount / 100, was / 100, became / 100, p.start_date::text '
      'FROM reserve_entries e JOIN periods p ON p.id = e.period_id '
      'ORDER BY e.rev',
    );

    await forPeople(120);
    // The payout comes on the 14th; what is spent then is of the new period.
    go('2027-02-15 12:00');
    await forPeople(50, at: '2027-02-14 12:00');
    await confirmed('2027-02-15', 2000, actual: '2027-02-14');

    expect(await entries(), [
      ['replenish', 180, 0, 180, '2027-01-15'],
    ]);
    var reserve = (await feed()).current.reserve!;
    expect((_eur(reserve.amount), _eur(reserve.lineLeft)), (180, 250));
    expect(_eur((await pot(cushion)).accumulated), 0);

    // 50 + 350: the line of 300, then 100 of the reserve.
    await forPeople(350);
    go('2027-03-15 12:00');
    await confirmed('2027-03-15', 2000);
    expect((await entries()).last, ['consume', -100, 180, 80, '2027-02-14']);
    reserve = (await feed()).current.reserve!;
    expect((_eur(reserve.amount), _eur(reserve.lineLeft)), (80, 300));
  });

  test('S-7d: the deadline passes with the last period', () async {
    final trip = await add(goal(1200, date: '2027-03-15'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    expect(_eur((await pot(trip)).contribution), 400);
    await deposit(_pot(trip), 400);
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);
    await deposit(_pot(trip), 400);

    go('2027-03-16 12:00');
    expect((await pot(trip)).status, isNot(SavingsStatus.deadlinePassed));
    go('2027-03-18 12:00');
    await confirmed('2027-03-15', 2000, actual: '2027-03-18');
    var view = await pot(trip);
    expect(
      (view.payoutsLeft, _eur(view.contribution), view.status),
      (1, 400, SavingsStatus.building),
    );
    Future<List<List<Object?>>> passed() => rows(
      'SELECT target, amount, was / 100, became / 100 FROM savings_events '
      "WHERE kind = 'deadline_passed'",
    );
    expect(await passed(), isEmpty);

    go('2027-04-15 12:00');
    await confirmed('2027-04-15', 2000);
    view = await pot(trip);
    expect(
      (view.status, _eur(view.accumulated), _eur(view.contribution)),
      (SavingsStatus.deadlinePassed, 800, 0),
    );
    expect(await passed(), [
      [_pot(trip), 0, 800, 800],
    ]);

    // Once.
    go('2027-05-15 12:00');
    await confirmed('2027-05-15', 2000);
    expect(await passed(), hasLength(1));
  });

  test('a goal that is reached does not miss its date', () async {
    final trip = await add(goal(400, date: '2027-01-20'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    await deposit(_pot(trip), 400);
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);

    expect((await pot(trip)).status, SavingsStatus.reached);
    expect(await rows('SELECT 1 FROM savings_events'), isEmpty);
  });

  test('S-10i: the snapshot keeps the forecast and the plan', () async {
    final rent = await add(payment(300, 20));
    await add(amount('everydaySpending', 900));
    await add(amount('peopleLine', 100));
    final trip = await add(goal(1200, date: '2027-03-15'));
    final bike = await add(goal(500, contribution: 50));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);

    final [[allocation, next, dates]] = await rows(
      'SELECT allocation, next_forecast, goal_dates FROM periods '
      "WHERE status = 'open'",
    );
    expect(allocation, [
      {
        'kind': 'payments',
        'amount': _money(-300),
        'items': [
          {'id': rent, 'amount': _money(-300), 'occurrence': '2027-01-20'},
        ],
      },
      {
        'kind': 'everyday',
        'amount': _money(-900),
        'items': [isA<Json>()],
      },
      {
        'kind': 'line',
        'amount': _money(-100),
        'items': [isA<Json>()],
      },
      {
        'kind': 'contributions',
        'amount': _money(-450),
        'items': unorderedEquals([
          {'id': trip, 'amount': _money(-400)},
          {'id': bike, 'amount': _money(-50)},
        ]),
      },
    ]);
    // The first payout of the forecast, whole.
    final first = (await feed()).payouts.first.toJson();
    expect(next, first);
    expect((next! as Json)['income'], _corridor(2400, 1800));
    // Before the payout there was no money for the trip in time.
    final after = (await pot(trip)).forecast!.toJson();
    expect((dates! as Json).keys, unorderedEquals([trip, bike]));
    final ofTrip = (dates as Json)[trip]! as Json;
    expect(ofTrip['after'], after);
    expect(ofTrip['before'], isA<Json>());

    // The income changes before the payout, and after it.
    await add(event(10, '2027-02-20'));
    await send('revisePlanItem', {
      'itemId': income,
      'data': incomeOf(3000, 2900),
      'effectiveFrom': '2027-01-16',
      'reason': 'Raise',
    });
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2100);
    final snapshot = await snapshotOf('2027-01-15');
    Future<List<List<Object?>>> payout() => rows(
      'SELECT forecast_at_prev_open, expected_at_confirm, amount FROM payouts '
      'ORDER BY expected_date DESC LIMIT 1',
    );
    final fact = [_corridor(2400, 1800), _corridor(3000, 2900), 210000];
    expect(await payout(), [fact]);

    await send('revisePlanItem', {
      'itemId': income,
      'data': incomeOf(100, 50),
      'effectiveFrom': '2027-02-15',
      'reason': 'Cut',
    });
    expect(await payout(), [fact]);
    expect(await snapshotOf('2027-01-15'), snapshot);
  });

  test('the period keeps what it did to the date of a goal', () async {
    final trip = await add(goal(2000, contribution: 1000));
    expect((await revise(income, incomeOf(500, 500))).status, 200);
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 500);

    // The balance has not got the 500 of the payout.
    Json both(String date) => {'usual': date, 'cautious': date};
    expect(await rows("SELECT goal_dates FROM periods WHERE status = 'open'"), [
      [
        {
          trip: {'before': both('2027-02-15'), 'after': both('2027-03-15')},
        },
      ],
    ]);
  });

  test('the allocation has what was carried and what is paid', () async {
    final rent = await add(payment(300, 16));
    final party = await add(event(200, '2027-01-25'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    go('2027-02-17 12:00');
    await send('markPayment', {
      'itemId': rent,
      'occurrence': '2027-02-16',
      'mark': 'paid',
    });
    await confirmed(
      '2027-02-15',
      2000,
      actual: '2027-02-17',
      marks: [
        mark(rent, '2027-01-16', 'carried'),
        mark(party, '2027-01-25', 'carried'),
      ],
    );

    final [[allocation]] = await rows(
      "SELECT allocation FROM periods WHERE status = 'open'",
    );
    expect(
      [
        for (final group in allocation! as List<Object?>)
          for (final item in (group! as Json)['items']! as List<Object?>)
            [(item! as Json)['occurrence'], (item as Json)['amount']],
      ],
      [
        ['2027-01-16', _money(-300)],
        ['2027-02-16', _money(-300)],
        ['2027-01-25', _money(-200)],
      ],
    );
    // What is paid is not subtracted again.
    expect(await canSpend(), 1000 - 300 - 200);
  });

  test('an event with an expense is not open', () async {
    final party = await add(event(200, '2027-01-25'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    final expense = await record(-50);
    await rows(
      "UPDATE transactions SET assignment = '{\"type\": \"eventSpend\", "
      "\"itemId\": \"$party\"}' WHERE id = '$expense'",
    );
    go('2027-02-15 12:00');

    await refuses(
      () => confirm(
        '2027-02-15',
        2000,
        marks: [mark(party, '2027-01-25', 'carried')],
      ),
      'invalidPayload',
      'payload.closingMarks[0].item',
    );
    await confirmed('2027-02-15', 2000);
    expect(await marksOf(party), isEmpty);
  });

  test('of a goal that is reached nothing is fixed as well', () async {
    final trip = await add(goal(400, date: '2027-04-15'));
    await deposit(_pot(trip), 400);
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);

    expect((await revise(trip, goal(800, date: '2027-04-15'))).status, 200);

    expect(_eur((await pot(trip)).contribution), 0);
  });

  test('S-10j: the contribution by a date is fixed', () async {
    await deposit(_pot(await add(goal(5000, contribution: 1))), 10);
    final trip = await add(goal(1200, date: '2027-03-15'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    await deposit(_pot(trip), 100);
    Future<(num, num)> contribution() async {
      final SavingsView(:contribution, :left) = await pot(trip);

      return (_eur(contribution), _eur(left));
    }

    expect(await contribution(), (400, 300));

    // A spend.
    final spend = await record(-50, on: savings);
    await send('assign', {
      'transactionId': spend,
      'assignment': {'type': 'fromGoal', 'goalId': trip},
    });
    expect(await contribution(), (400, 300));

    await send('recordBalance', {
      'accountId': savings,
      'amount': _money(77),
      'kind': 'available',
      'at': server.clock.now().toIso8601String(),
    });
    expect(await contribution(), (400, 300));

    // A transfer of the closed period that comes late.
    await deposit(_pot(trip), 300, at: '2027-01-14 12:00');
    expect(await contribution(), (400, 300));

    // Another amount: the next period counts it.
    final reply = await revise(trip, goal(3000, date: '2027-03-15'));
    expect(reply.status, 200, reason: '${reply.json}');
    expect(await contribution(), (400, 300));

    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);
    // (3000 - 350) / 2.
    expect(await contribution(), (1325, 1325));
  });

  test('S-11b: a version of the closed period cannot be undone', () async {
    final rent = await add(payment(300, 20));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    server.clock.advance(const Duration(minutes: 1));

    Future<String> version() async =>
        (await rows(
              "SELECT id::text FROM plan_versions WHERE item_id = '$rent' "
              'ORDER BY seq DESC LIMIT 1',
            )).single.single!
            as String;
    Future<Reply> undo(String version) => server.command(
      token,
      'undoPlanVersion',
      {'itemId': rent, 'versionId': version},
    );

    expect((await revise(rent, payment(400, 20))).status, 200);
    expect((await undo(await version())).status, 200);
    expect(await terms(), containsPair('payments', -300));

    expect((await revise(rent, payment(500, 20))).status, 200);
    final last = await version();
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);
    server.clock.advance(const Duration(minutes: 1));
    await refuses(() => undo(last), 'undoUnavailable');
  });

  test('the inflow of a payout cannot be corrected or deleted', () async {
    go('2027-01-15 12:00');
    final inflow = await record(2000);
    await confirmed('2027-01-15', 2000, transactionId: inflow);

    for (final (type, payload) in [
      ('editTransaction', {'amount': _money(1900)}),
      ('deleteTransaction', <String, Object?>{}),
    ]) {
      await refuses(
        () =>
            server.command(token, type, {'transactionId': inflow, ...payload}),
        'payoutLinked',
      );
    }

    // Nor is it said to be for something else.
    for (final (type, purpose) in [
      ('assign', {'type': 'otherIncome'}),
      (
        'unassign',
        (await rows("SELECT assignment FROM transactions WHERE id = '$inflow'"))
            .single
            .single,
      ),
    ]) {
      await refuses(
        () => server.command(token, type, {
          'transactionId': inflow,
          'assignment': purpose,
        }),
        'invalidPayload',
        'payload.transactionId',
      );
    }
  });

  test('what cannot be a payout is refused', () async {
    go('2027-01-15 12:00');
    final expense = await record(-300);
    final elsewhere = await record(2000, on: savings);
    final transfer = await record(500);
    await send('assign', {
      'transactionId': transfer,
      'assignment': {'type': 'ownTransfer'},
      'otherAccountId': savings,
    });
    const transaction = 'payload.transactionId';

    for (final (send, code, field) in [
      (
        () => confirm('2027-01-14', 2000),
        'invalidPayload',
        'payload.expectedDate',
      ),
      (
        () => confirm('2027-02-15', 2000, actual: '2027-01-15'),
        'invalidPayload',
        'payload.expectedDate',
      ),
      (
        () => confirm('2027-01-15', 2000, actual: '2027-01-16'),
        'futureDate',
        null,
      ),
      (
        () => confirm('2027-01-15', 2000, actual: '2026-12-23'),
        'closedPeriodsNotRewritten',
        null,
      ),
      (() => confirm('2027-01-15', 0), 'invalidPayload', 'payload.amount'),
      (() => confirm('2027-01-15', -5), 'invalidPayload', 'payload.amount'),
      (
        () => server.command(token, 'confirmPayout', {
          'expectedDate': '2027-01-15',
          'actualDate': '2027-01-15',
          'amount': {'minor': 1, 'currency': 'USD'},
          'closingMarks': <Object?>[],
        }),
        'invalidPayload',
        'payload.amount',
      ),
      for (final (id, code, field) in [
        (_unknownId, 'notFound', null),
        (expense, 'invalidPayload', transaction),
        (elsewhere, 'invalidPayload', transaction),
        (transfer, 'alreadyReviewed', null),
      ])
        (() => confirm('2027-01-15', 2000, transactionId: id), code, field),
    ]) {
      await refuses(send, code, field);
    }

    // One that the user has called "other income" can still be the payout.
    final inflow = await record(2000);
    await send('assign', {
      'transactionId': inflow,
      'assignment': {'type': 'otherIncome'},
    });
    await confirmed('2027-01-15', 2000, transactionId: inflow);

    // One payout for each inflow.
    go('2027-02-15 12:00');
    await refuses(
      () => confirm('2027-02-15', 2000, transactionId: inflow),
      'alreadyReviewed',
    );
  });

  test('an inflow of a closed period is not the next payout', () async {
    final refund = await record(30, intent: 'everyday');
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    go('2027-02-15 12:00');

    await refuses(
      () => confirm('2027-02-15', 2000, transactionId: refund),
      'closedPeriodsNotRewritten',
    );
    // Before the payout came, but in the period that it closes.
    final early = await record(1900, at: '2027-01-15 11:00');
    await confirmed('2027-02-15', 1900, transactionId: early);
  });

  test('a small inflow can be the payout, from the payday on', () async {
    go('2027-01-12 12:00');
    final salary = await record(
      150,
      at: '2027-01-11 23:00',
      intent: 'everyday',
    );
    final refund = await record(30, at: '2027-01-12 11:58', intent: 'everyday');
    // The day of the user begins at 23:00 in UTC: this is the 11th.
    await record(500, at: '2027-01-11 22:59', intent: 'everyday');
    Future<List<Json>> offered() async => [
      for (final suggestion in (await feed()).suggestions) suggestion.toJson(),
    ];
    expect(await offered(), isEmpty);

    go('2027-01-15 12:00');
    expect(await offered(), [
      {
        'type': 'payoutToConfirm',
        'expectedDate': '2027-01-15',
        'transactionId': salary,
      },
    ]);
    await confirmed('2027-01-15', 150, transactionId: salary);
    final state = await load();
    expect(_eur(EverydaySpending.actual(state, state.periods.first)), -530);

    // That of the closed period is not offered again.
    go('2027-02-15 12:00');
    expect((await offered()).single, isNot(contains('transactionId')));
    expect(refund, isNot(salary));
  });

  test(
    'a goal that gets a date keeps the contribution of its period',
    () async {
      final trip = await add(goal(3000, contribution: 300));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000, marks: [mark(trip, null, 'carried')]);
      expect(_eur((await pot(trip)).contribution), 600);

      final reply = await revise(trip, goal(3000, date: '2027-12-15'));
      expect(reply.status, 200, reason: '${reply.json}');
      expect(_eur((await pot(trip)).contribution), 600);
    },
  );

  test('a goal by a date that starts later has its contribution', () async {
    final trip = await add(goal(900, date: '2027-03-20'), from: '2027-01-20');
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    expect(_eur((await pot(trip)).contribution), 0);

    go('2027-01-20 12:00');
    expect(_eur((await pot(trip)).contribution), 300);
  });

  test('without a payday there is nothing to confirm', () async {
    await send('deletePlanItem', {
      'itemId': schedule,
      'effectiveFrom': '2026-12-24',
      'reason': 'Left',
    });
    go('2027-01-15 12:00');

    await refuses(
      () => confirm('2027-01-15', 2000),
      'invalidPayload',
      'payload.expectedDate',
    );
  });

  test('a new schedule does not ask for a confirmed payout again', () async {
    go('2027-01-14 12:00');
    await send('deletePlanItem', {
      'itemId': schedule,
      'effectiveFrom': '2027-01-14',
      'reason': 'New job',
    });
    await confirmed('2027-01-15', 2000, actual: '2027-01-13');
    expect((await periods()).last.last, isNull);
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});

    expect((await periods()).last.last, '2027-02-15');
  });

  group('a payment around the payday', () {
    late String rent;

    Future<void> pay(String occurrence, String kind) => send('markPayment', {
      'itemId': rent,
      'occurrence': occurrence,
      'mark': kind,
    });

    test('AC-141: paid while the payout is late', () async {
      rent = await add(payment(200, 16));
      go('2027-01-17 12:00');
      await pay('2027-01-16', 'paid');
      expect(await marksOf(rent), [
        ['2027-01-16', 'paid', null, null],
      ]);

      await confirmed('2027-01-15', 2000, actual: '2027-01-17');

      // The payment of December 16 was before the setup.
      expect(await marksOf(rent), [
        ['2027-01-16', 'paid', '2027-01-17', null],
      ]);
      expect(await terms(), {'balances': 1000});
      // In the open period it can still be changed.
      await pay('2027-01-16', 'unpaid');
      expect(await canSpend(), 800);
    });

    test('AC-141: not paid, the payout is late or early', () async {
      rent = await add(payment(200, 14));
      final gym = await add(payment(30, 16, name: 'Gym'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000, actual: '2027-01-13');

      // Both are after the earlier day.
      expect(await marksOf(rent), isEmpty);
      expect(await terms(), containsPair('payments', -230 - 200));

      // Late: the 14th is of the old period, the 16th of the new one.
      go('2027-02-18 12:00');
      await confirmed('2027-02-15', 2000, actual: '2027-02-18');
      expect((await marksOf(rent)).last, [
        '2027-02-14',
        'not_marked',
        '2027-01-13',
        null,
      ]);
      expect(await marksOf(gym), [
        ['2027-01-16', 'not_marked', '2027-01-13', null],
      ]);
      expect(await terms(), containsPair('payments', -230));
    });

    test('paid two periods ahead waits for its period', () async {
      rent = await add(payment(200, 16));
      go('2027-02-17 12:00');
      await pay('2027-02-16', 'paid');
      await confirmed('2027-01-15', 2000, actual: '2027-02-17');
      expect((await marksOf(rent)).last, ['2027-02-16', 'paid', null, null]);

      await confirmed('2027-02-15', 2000, actual: '2027-02-17');
      expect((await marksOf(rent)).last, [
        '2027-02-16',
        'paid',
        '2027-02-17',
        null,
      ]);
    });

    test('paid before an early payout goes with it', () async {
      rent = await add(payment(200, 14));
      go('2027-01-14 12:00');
      await pay('2027-01-14', 'paid');
      await confirmed('2027-01-15', 2000, actual: '2027-01-13');

      expect(await marksOf(rent), [
        ['2027-01-14', 'paid', '2027-01-13', null],
      ]);
      await pay('2027-01-14', 'unpaid');
      expect(await marksOf(rent), isEmpty);
    });
  });

  test('two late payouts in a row are confirmed on one day', () async {
    final rent = await add(payment(100, 20));
    final bike = await add(goal(3000, contribution: 300));
    go('2027-02-16 12:00');
    await confirmed('2027-01-15', 2000, actual: '2027-02-16');
    // The period of January 15 began on February 16, its payday is over.
    expect((await feed()).canSpend.delayed, isTrue);
    expect(await terms(), {
      'balances': 1000,
      'contributions': -300,
      'payments': -100,
    });

    await confirmed('2027-02-15', 2000, actual: '2027-02-16');

    expect(await periods(), [
      ['initial', '2026-12-24', '2027-02-16', '2027-01-15'],
      ['regular', '2027-02-16', '2027-02-16', '2027-02-15'],
      ['regular', '2027-02-16', null, '2027-03-15'],
    ]);
    expect(await marksOf(rent), [
      ['2027-01-20', 'not_marked', '2027-02-16', null],
    ]);
    // Nothing could be set aside in a period without a day.
    expect(await marksOf(bike), isEmpty);
    await deposit(_pot(bike), 100);
    go('2027-03-15 12:00');
    await confirmed('2027-03-15', 2000);
    expect(await marksOf(bike), [
      ['2027-02-16', 'not_marked', '2027-02-16', null],
    ]);
    expect(_eur((await pot(bike)).accumulated), 100);
  });

  test('a payday on the last day of a month', () async {
    final reply = await revise(schedule, {
      'type': 'incomeSchedule',
      'day': 31,
      'accountId': card,
    });
    expect(reply.status, 200);
    final next = <Object?>[];

    for (final (expected, actual) in [
      ('2027-01-15', '2027-01-15'),
      ('2027-02-28', '2027-03-01'),
      ('2027-03-31', '2027-03-30'),
      ('2027-04-30', '2027-04-30'),
    ]) {
      go('$actual 12:00');
      await confirmed(expected, 2000, actual: actual);
      next.add((await periods()).last.last);
    }

    // One payout a month, also over the end of the year.
    expect(next, ['2027-02-28', '2027-03-31', '2027-04-30', '2027-05-31']);
  });

  test('the day is that of the user', () async {
    // In Berlin it is January 16 already.
    go('2027-01-15 23:30');
    await refuses(
      () => confirm('2027-01-15', 2000, actual: '2027-01-17'),
      'futureDate',
    );
    await record(-10, at: '2027-01-15 22:30', intent: 'everyday');
    await record(-20, at: '2027-01-15 23:20', intent: 'everyday');
    await confirmed('2027-01-15', 2000, actual: '2027-01-16');

    // Only what was spent after midnight.
    expect(_eur((await feed()).current.everydaySpent!), 20);
  });

  test('the payout on the day of a balance is not spending', () async {
    go('2027-01-15 08:00');
    await record(-40, intent: 'everyday');
    final inflow = await record(2000);
    go('2027-01-15 10:00');
    await send('recordBalance', {
      'accountId': card,
      'amount': _money(2960),
      'kind': 'available',
      'at': '2027-01-15T10:00:00Z',
    });
    await confirmed('2027-01-15', 2000, transactionId: inflow);

    expect(await terms(), {'balances': 2960});
    expect(_eur((await feed()).current.everydaySpent!), 40);
  });

  test('the payout comes on the day of the setup', () async {
    await rows("UPDATE periods SET next_expected_date = '2026-12-24'");
    await confirmed('2026-12-24', 2000);

    expect(await periods(), [
      ['initial', '2026-12-24', '2026-12-24', '2026-12-24'],
      ['regular', '2026-12-24', null, '2027-01-15'],
    ]);
    expect(await canSpend(), 1000);
  });

  group('the money of a payout and its plan', () {
    late String rent;
    late String food;
    late String party;
    late String line;
    late String bike;
    late String cushion;

    /// The plan of each period is 1800: rent 300, food 900, the line 100, the
    /// cushion 150, a goal 250, and in January an event of 100.
    setUp(() async {
      rent = await add(payment(300, 20));
      food = await add(amount('everydaySpending', 900));
      party = await add(event(100, '2027-01-25'));
      line = await add(amount('peopleLine', 100));
      cushion = await add(cushionData(150));
      bike = await add(goal(3000, contribution: 250));
      go('2027-01-15 12:00');
    });

    test('S-10d: short by 300, nothing is cut by itself', () async {
      final before = await versions();
      await confirmed('2027-01-15', 1500);

      expect(await free(), -300);
      expect(await cuts(), [(bike, 250, 0), (cushion, 150, 100)]);
      expect(await rows('SELECT 1 FROM deviations'), isEmpty);
      expect(await terms(), {
        'balances': 1000,
        'contributions': -400,
        'payments': -300,
        'events': -100,
        'line': -100,
      });

      // Accepted, each is a deviation of this period, not a version.
      final ahead = (await feed()).payouts.first.toJson()['deductions'];
      for (final AllocationCut(:item, :to) in (await allocation()).cuts) {
        await deviated(item.itemId, _set(_eur(to)));
      }

      expect(await free(), 0);
      expect(await cuts(), isEmpty);
      expect(await terms(), containsPair('contributions', -100));
      expect(await deviationsOf(bike), [
        [null, _set(0), '2027-01-15'],
      ]);
      expect(await versions(), before);
      expect((await feed()).payouts.first.toJson()['deductions'], ahead);
    });

    test('S-10d: the cut is accepted with the payout', () async {
      final before = await versions();
      final cut = [change(bike, _set(0)), change(cushion, _set(100))];
      const id = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
      final first = await confirm('2027-01-15', 1500, deviations: cut, id: id);
      expect(first.status, 200, reason: '${first.json}');
      expect(await free(), 0);
      expect(await terms(), containsPair('contributions', -100));
      expect(await versions(), before);

      // The answer was lost, and another device had other cuts.
      final other = await server.token('anna', _password, deviceId: deviceB);
      for (final again in [
        () => confirm('2027-01-15', 1500, deviations: cut, id: id),
        () => confirm(
          '2027-01-15',
          1500,
          deviations: [change(food, _skip)],
          by: other,
        ),
      ]) {
        expect((await again()).json!['result'], first.json!['result']);
      }
      expect(await rows('SELECT 1 FROM deviations'), hasLength(2));

      // Once: the next period has the plan again. The snapshot has the cut.
      final [[snapshot]] = await rows(
        "SELECT allocation FROM periods WHERE status = 'open'",
      );
      expect(
        (snapshot! as List<Object?>).last,
        containsPair('amount', _money(-100)),
      );
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 1700);
      expect(await free(), 0);
      expect(await terms(), containsPair('contributions', -400));
    });

    test('S-10d: the order is that of the user', () async {
      await add({
        'type': 'priorities',
        'order': [
          {'type': 'goal', 'itemId': bike},
          {'type': 'cushion'},
          {'type': 'everyday'},
          {'type': 'line'},
          {'type': 'events'},
          {'type': 'payments'},
        ],
      });
      await confirmed('2027-01-15', 1550);
      expect(await cuts(), [(party, 100, 0), (line, 100, 0), (food, 900, 850)]);

      // The rent is last in the order, and all the same it is not offered.
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 100);
      expect(await free(), -1600);
      expect(await cuts(), [
        (line, 100, 0),
        (food, 900, 0),
        (cushion, 150, 0),
        (bike, 250, 0),
      ]);
    });

    test('S-10d: what is spent already is not cut', () async {
      await deposit(_pot(bike), 200, at: '2027-01-15 09:00');
      await confirmed('2027-01-15', 1500);

      expect(await cuts(), [
        (bike, 250, 200),
        (cushion, 150, 0),
        (line, 100, 0),
      ]);
    });

    test('S-10e: 200 are not allocated and can go to the cushion', () async {
      final before = await versions();
      await confirmed('2027-01-15', 2000);
      final can = await canSpend();
      expect(await free(), 200);
      expect(await cuts(), isEmpty);

      // Another device accepts the same offer: the money is there once.
      final other = await server.token('anna', _password, deviceId: deviceB);
      late List<Reply> replies;
      await server.overtake(
        () async => replies = await Future.wait([
          deviate(cushion, _extra(200)),
          deviate(cushion, _extra(200), by: other),
        ]),
        [],
        requests: 2,
      );
      expect([
        for (final reply in replies) reply.status,
      ], unorderedEquals([200, 422]));

      expect(await free(), 0);
      expect(await canSpend(), can - 200);
      var view = await pot(cushion);
      expect((_eur(view.contribution), _eur(view.accumulated)), (350, 0));
      expect(await versions(), before);

      await deposit(_cushion, 200);
      view = await pot(cushion);
      expect((_eur(view.left), _eur(view.accumulated)), (150, 200));

      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      expect(_eur((await pot(cushion)).contribution), 150);
    });

    test('S-10e: a part of it goes with the payout', () async {
      await refuses(
        () => confirm('2027-01-15', 2000, surplusTo: part(_cushion, 200.01)),
        'invalidPayload',
        'payload.surplusTo.amount',
      );
      await refuses(
        () => confirm('2027-01-15', 1800, surplusTo: part(_cushion, 1)),
        'invalidPayload',
        'payload.surplusTo.amount',
      );
      await refuses(
        () => confirm('2027-01-15', 2000, surplusTo: part(_pot(rent), 1)),
        'notFound',
      );
      await confirmed('2027-01-15', 2000, surplusTo: part(_pot(bike), 50));
      expect(await free(), 150);
      expect(_eur((await pot(bike)).contribution), 300);
      expect(await deviationsOf(bike), [
        [null, _extra(50), '2027-01-15'],
      ]);

      // With what is carried over it is one contribution.
      go('2027-02-15 12:00');
      await confirmed(
        '2027-02-15',
        2100,
        marks: [mark(bike, null, 'carried')],
        surplusTo: part(_pot(bike), 100),
      );
      expect(await free(), 0);
      expect(_eur((await pot(bike)).contribution), 250 + 300 + 100);

      // A cut makes room for it.
      go('2027-03-15 12:00');
      await confirmed(
        '2027-03-15',
        1700,
        deviations: [change(food, _set(800)), change(cushion, _skip)],
        surplusTo: part(_cushion, 250),
      );
      expect(await free(), 0);
      expect(_eur((await pot(cushion)).contribution), 250);
    });

    test('S-10e: a goal gets no more than it misses', () async {
      final book = await add(goal(100, contribution: 30));
      await confirmed('2027-01-15', 2100);
      await deposit(_pot(book), 10);
      await refuses(
        () => deviate(book, _extra(70.01)),
        'invalidPayload',
        'payload.change.amount',
      );

      await deviated(book, _extra(70));
      expect(_eur((await pot(book)).left), 90);
      expect(await free(), 200);
    });

    test('S-10e: a goal by a date gets it once', () async {
      final trip = await add(goal(900, date: '2027-03-15'));
      await confirmed('2027-01-15', 2200, surplusTo: part(_pot(trip), 90));

      expect(_eur((await pot(trip)).contribution), 390);
      expect(await free(), 10);
      await deviated(trip, _set(100));
      expect(_eur((await pot(trip)).contribution), 100);
      expect(await free(), 300);

      // 800 of 900 are left for two payouts: the goal catches up by itself.
      await deposit(_pot(trip), 100);
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2200);
      expect(_eur((await pot(trip)).contribution), 400);
    });

    test('the everyday spending and the line change once', () async {
      await confirmed(
        '2027-01-15',
        1500,
        deviations: [change(food, _set(700)), change(line, _set(0))],
      );
      await record(-50, intent: 'everyday');

      final view = await feed();
      expect(await free(), 0);
      expect(_eur(view.current.everydayLeft!), 650);
      expect(_eur(view.current.reserve!.line!), 0);
      expect(_eur(view.payouts.first.deductions[1].amount), -900);
      // The advice is about the plan, not about one period.
      final all = _eur(view.hints.cushionSize!);
      await deviated(food, _set(1));
      expect(_eur((await feed()).hints.cushionSize!), all);

      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 1700);
      expect(await rows('SELECT 1 FROM reserve_entries'), isEmpty);
      expect(await terms(), containsPair('line', -100));
    });
  });

  group('what is set aside above a contribution', () {
    late String bike;
    late String cushion;

    setUp(() async {
      bike = await add(goal(5000, contribution: 100));
      cushion = await add(cushionData(100));
      go('2027-01-15 12:00');
    });

    test('S-10e: is not free any more', () async {
      await confirmed('2027-01-15', 1000);
      await deposit(_pot(bike), 900);

      expect(await free(), 0);
      expect(_eur((await pot(bike)).contribution), 100);
      await refuses(
        () => deviate(cushion, _extra(1)),
        'invalidPayload',
        'payload.change.amount',
      );

      // The money has gone, whatever becomes of the contribution and the goal.
      await deviated(bike, _skip);
      expect(await free(), 0);
      await send('deletePlanItem', {
        'itemId': bike,
        'effectiveFrom': '${today()}',
        'reason': 'x',
        'moveTo': {'kind': 'cushion'},
      });
      expect(await free(), 0);

      // That of the last period has nothing to do with the next payout.
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 1000);
      expect(await free(), 900);
    });

    test('S-10d: makes the payout short, and is not cut', () async {
      await confirmed('2027-01-15', 1000);
      await deposit(_pot(bike), 950);
      expect(await free(), -50);
      expect(await cuts(), [(cushion, 100, 50)]);

      await deviated(cushion, _set(50));
      expect(await free(), 0);
      expect(await cuts(), isEmpty);
    });

    test('S-10e: more can be given to the same pot', () async {
      await confirmed('2027-01-15', 1000);
      await deposit(_pot(bike), 300);
      expect(await free(), 600);
      final before = await canSpend();

      await deviated(bike, _extra(200));
      final SavingsView(:contribution, :left) = await pot(bike);
      expect((_eur(contribution), _eur(left)), (500, 200));
      expect((await free(), await canSpend()), (400, before - 200));
    });

    group('S-10e: more than that is set aside, and then', () {
      /// The contribution and what is left of it.
      Future<(num, num)> state(String item) async {
        final SavingsView(:contribution, :left) = await pot(item);

        return (_eur(contribution), _eur(left));
      }

      Future<void> undone(String transfer, Json target, num euros) =>
          send('unassign', {
            'transactionId': transfer,
            'assignment': {
              'type': 'toSavings',
              'splits': [part(target, euros)],
            },
          });

      setUp(() => confirmed('2027-01-15', 1500));

      test('the transfer is undone, deleted or entered again', () async {
        for (final euros in [900, 500]) {
          final saved = await deposit(_pot(bike), euros);
          await deviated(bike, _extra(50));
          expect(await state(bike), (euros + 50, 50));
          expect(await free(), 1500 - euros - 50 - 100);

          await undone(saved, _pot(bike), euros);
          expect(await state(bike), (150, 150));
          expect(await free(), 1500 - 150 - 100);

          // The same transfer after all.
          await send('assign', {
            'transactionId': saved,
            'assignment': {
              'type': 'toSavings',
              'splits': [part(_pot(bike), euros)],
            },
          });
          expect(await state(bike), (euros + 50, 50));

          await send('deleteTransaction', {'transactionId': saved});
          expect(await state(bike), (150, 150));
          // Nothing else is planned.
          expect(await canSpend(), 1000 - 150 - 100);

          // Entered again with another amount: it is of the whole contribution.
          final other = await deposit(_pot(bike), 120);
          expect(await state(bike), (150, 30));
          await send('deleteTransaction', {'transactionId': other});
          await deviated(bike, _set(100));
        }
      });

      test('the extra money is transferred too', () async {
        final first = await deposit(_pot(bike), 900);
        await deviated(bike, _extra(50));
        final second = await deposit(_pot(bike), 50);
        expect(await state(bike), (950, 0));
        expect(await free(), 450);

        // More than that asks for nothing more.
        final third = await deposit(_pot(bike), 10);
        expect(await state(bike), (950, 0));
        expect(await free(), 440);

        await undone(first, _pot(bike), 900);
        expect(await state(bike), (150, 90));
        await undone(second, _pot(bike), 50);
        await undone(third, _pot(bike), 10);
        expect(await state(bike), (150, 150));
      });

      test('a part of the transfers is undone', () async {
        await deposit(_pot(bike), 500);
        final second = await deposit(_pot(bike), 400);
        await deviated(bike, _extra(50));
        await undone(second, _pot(bike), 400);
        expect(await state(bike), (550, 50));
      });

      test('two extra contributions are added', () async {
        final first = await deposit(_pot(bike), 500);
        await deviated(bike, _extra(50));
        await deviated(bike, _extra(30));
        expect(await state(bike), (580, 80));

        final second = await deposit(_pot(bike), 100);
        expect(await state(bike), (580, 0));
        await deviated(bike, _extra(7));
        // On top of the 600 that are there.
        expect(await state(bike), (607, 7));
        expect(await free(), 1500 - 607 - 100);

        await undone(first, _pot(bike), 500);
        expect(await state(bike), (187, 87));
        await undone(second, _pot(bike), 100);
        expect(await state(bike), (187, 187));

        await deviated(bike, _skip);
        expect(await state(bike), (0, 0));
      });

      test('it was a skipped contribution', () async {
        await deviated(bike, _skip);
        final saved = await deposit(_pot(bike), 300);
        await deviated(bike, _extra(50));
        expect(await state(bike), (350, 50));
        await undone(saved, _pot(bike), 300);
        expect(await state(bike), (50, 50));
      });

      test('the transfer of a rule is undone', () async {
        await send('saveTransferRule', {
          'toAccountId': savings,
          'fromAccountId': card,
          'amount': _money(900),
          'target': _pot(bike),
        });
        final debit = await record(-900);
        await record(900, on: savings);
        expect(await state(bike), (100, 0));

        await deviated(bike, _extra(50));
        expect(await state(bike), (950, 50));
        await undone(debit, _pot(bike), 900);
        expect(await state(bike), (150, 150));
      });

      test('it is carried over, the next period has only that', () async {
        final saved = await deposit(_pot(bike), 900);
        await deviated(bike, _extra(50));
        go('2027-02-15 12:00');
        await confirmed(
          '2027-02-15',
          1500,
          marks: [mark(bike, null, 'carried')],
        );
        expect(await state(bike), (150, 150));
        await undone(saved, _pot(bike), 900);
        expect(await state(bike), (150, 150));
      });
    });
  });

  group('S-5d: paid before the payout came', () {
    late String rent;

    setUp(() async {
      rent = await add(payment(200, 16));
      await add(amount('everydaySpending', 900));
    });

    Future<void> pay(String mark, [String? transaction]) =>
        send('markPayment', {
          'itemId': rent,
          'occurrence': '2027-01-16',
          'mark': mark,
          'transactionId': ?transaction,
        });

    test('it is paid, not everyday spending and not short', () async {
      go('2027-01-16 12:00');
      await pay('paid', await record(-200));
      go('2027-01-17 12:00');
      await confirmed('2027-01-15', 900, actual: '2027-01-17');

      final view = await feed();
      expect(view.current.payments.first.mark, PaymentMark.paid);
      expect(_eur(view.current.everydaySpent!), 0);
      expect(await terms(), {'balances': 800});
      // The old money has paid it: the new one is enough.
      expect(await free(), 0);
      expect((await allocation()).deductions.first.toJson(), {
        'kind': 'payments',
        'amount': _money(-200),
        'items': [
          {
            'id': rent,
            'amount': _money(-200),
            'occurrence': '2027-01-16',
            'spent': _money(200),
          },
        ],
      });

      // Not paid after all: the new money has to pay it.
      await pay('unpaid');
      expect(await free(), -200);
    });

    test('also when no transaction says when', () async {
      go('2027-01-17 12:00');
      await pay('paid');
      await confirmed('2027-01-15', 900, actual: '2027-01-15');
      expect(await free(), 0);

      // Its transaction does say it.
      await pay('paid', await record(-200, at: '2027-01-15 12:00'));
      expect(await free(), -200);
    });

    test('marked again after the payout, it is from the new money', () async {
      go('2027-01-17 12:00');
      await pay('paid');
      await confirmed('2027-01-15', 900, actual: '2027-01-15');
      server.clock.advance(const Duration(minutes: 1));
      expect(await free(), 0);

      await pay('skipped');
      await pay('paid');
      expect(await free(), -200);
      await pay('unpaid');
      expect(await free(), -200);
      await pay('paid');
      expect(await free(), -200);

      // Paid in advance for the next period, it is from the money of this one.
      go('2027-02-17 12:00');
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2027-02-16',
        'mark': 'paid',
      });
      await confirmed('2027-02-15', 900, actual: '2027-02-17');
      expect(await free(), 0);
    });

    test('with the new money it counts', () async {
      go('2027-01-17 12:00');
      await pay('paid', await record(-200, at: '2027-01-16 12:00'));
      await confirmed('2027-01-15', 900, actual: '2027-01-15');
      expect(await free(), -200);

      server.clock.advance(const Duration(minutes: 1));
      await pay('unpaid');
      await pay('paid');
      expect(await free(), -200);
    });

    test('one that is not paid is not left open', () async {
      final gym = await add(payment(30, 14, name: 'Gym'));
      go('2027-01-17 12:00');
      await confirmed('2027-01-15', 2000, actual: '2027-01-17');

      // Late: the 16th is of the new period. Early: so is the 14th.
      go('2027-02-14 12:00');
      for (final (item, date) in [(rent, '2027-02-16'), (gym, '2027-02-14')]) {
        await refuses(
          () => confirm(
            '2027-02-15',
            2000,
            actual: '2027-02-13',
            marks: [mark(item, date, 'skipped')],
          ),
          'invalidPayload',
          'payload.closingMarks[0].item',
        );
      }
    });

    test('money spent before on an event is not short', () async {
      final party = await add(event(300, '2027-01-20'));
      Future<void> spend(num euros) async {
        final expense = await record(-euros);
        await rows(
          "UPDATE transactions SET assignment = '{\"type\": \"eventSpend\", "
          "\"itemId\": \"$party\"}' WHERE id = '$expense'",
        );
      }

      await spend(120);
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 200 + 900 + 180);
      expect(await free(), 0);

      // From the new money: it is in the plan already, and cannot be cut.
      await spend(50);
      await deviated(rent, _set(1000), on: '2027-01-16');
      expect(await free(), -800);
      expect((await cuts()).first, (party, 300, 170));
    });
  });

  group('S-5e: a skipped payment', () {
    late String rent;

    Future<Reply> pay(String mark, [String on = '2027-01-20']) =>
        server.command(token, 'markPayment', {
          'itemId': rent,
          'occurrence': on,
          'mark': mark,
        });

    Future<String> shown() async =>
        (await feed()).current.payments.first.mark.name;

    setUp(() async {
      rent = await add(payment(24, 20));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
    });

    test('is brought back, not in a closed period', () async {
      // Skipped with a mark, with a deviation and with both.
      for (final skip in [
        [() => pay('skipped')],
        [() => deviate(rent, _skip, on: '2027-01-20')],
        [() => deviate(rent, _skip, on: '2027-01-20'), () => pay('skipped')],
      ]) {
        for (final command in skip) {
          expect((await command()).status, 200);
        }
        expect((await shown(), await canSpend()), ('skipped', 1000));

        expect((await pay('unpaid')).status, 200);
        expect((await shown(), await canSpend()), ('unpaid', 976));
        expect(await deviationsOf(rent), isEmpty);
      }

      await deviated(rent, _skip, on: '2027-01-20');
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      await refuses(() => pay('unpaid'), 'closedPeriodsNotRewritten');
      expect(await deviationsOf(rent), [
        ['2027-01-20', _skip, '2027-01-15'],
      ]);
      expect(await marksOf(rent), isEmpty);
    });

    test('that is paid after all does not become skipped again', () async {
      await deviated(rent, _skip, on: '2027-01-20');
      final expense = await record(-24);
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2027-01-20',
        'mark': 'paid',
        'transactionId': expense,
      });
      expect(await shown(), 'paid');
      await send('unassign', {
        'transactionId': expense,
        'assignment': {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2027-01-20',
        },
      });

      expect(await shown(), 'unpaid');
    });

    test('keeps another amount when it is brought back', () async {
      await deviated(rent, _set(10), on: '2027-01-20');
      expect((await pay('skipped')).status, 200);
      expect((await pay('unpaid')).status, 200);

      expect(await canSpend(), 990);
    });
  });

  group('S-11d: a contribution is skipped once', () {
    test('of a goal without a date: the date moves by a payout', () async {
      final bike = await add(goal(1200, contribution: 300));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000, transactionId: await record(2000));
      Future<LocalDate?> reached() async => (await pot(bike)).forecast!.usual;
      final before = await versions();
      expect(await reached(), LocalDate(2027, 4, 15));

      await deviated(bike, _skip);
      expect(await reached(), LocalDate(2027, 5, 15));
      expect(await terms(), isNot(contains('contributions')));
      expect(await versions(), before);

      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000, transactionId: await record(2000));
      expect(_eur((await pot(bike)).contribution), 300);
      expect(await marksOf(bike), isEmpty);
    });

    test('of a goal by a date: the next contributions grow', () async {
      final trip = await add(goal(900, date: '2027-03-15'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      expect(_eur((await pot(trip)).contribution), 300);
      final before = await versions();

      await deviated(trip, _skip);
      expect(_eur((await pot(trip)).contribution), 0);
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);

      // 300 were skipped, two payouts are left.
      expect(_eur((await pot(trip)).contribution), 300 + 150);
      expect(await versions(), before);
    });
  });

  group('a deviation', () {
    late String rent;

    setUp(() async => rent = await add(payment(300, 8)));

    test('is one for a payment, also when its day changes', () async {
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      go('2027-02-01 12:00');
      final before = await versions();
      await deviated(rent, _skip, on: '2027-02-08');
      expect(await canSpend(), 1000);
      expect((await revise(rent, payment(300, 12))).status, 200);
      expect(await canSpend(), 1000);

      await deviated(rent, _set(120), on: '2027-02-12');

      expect(await deviationsOf(rent), [
        ['2027-02-12', _set(120), '2027-01-15'],
      ]);
      expect(await canSpend(), 880);
      // The day by which the user knew it is still that payment.
      await deviated(rent, _set(130), on: '2027-02-08');
      expect(await deviationsOf(rent), hasLength(1));
      expect(await canSpend(), 870);
      expect(await versions(), (before! as int) + 1);
    });

    test('is one in the initial period too', () async {
      rent = await add(payment(50, 28, name: 'Gym'));
      await deviated(rent, _set(20), on: '2026-12-28');
      expect(await canSpend(), 1000 - 300 - 20);
      expect((await feed()).current.allocation, isNull);
    });

    test('goes with a payment to the period of an early payout', () async {
      final gym = await add(payment(50, 14, name: 'Gym'));
      go('2027-01-14 12:00');
      await deviated(gym, _set(10), on: '2027-01-14');
      await deviated(rent, _set(200), on: '2027-01-08');
      await confirmed('2027-01-15', 2000, actual: '2027-01-13');

      expect(await deviationsOf(gym), [
        ['2027-01-14', _set(10), '2027-01-13'],
      ]);
      expect(await deviationsOf(rent), [
        ['2027-01-08', _set(200), '2026-12-24'],
      ]);
      // The 14th of January and of February, the 8th of February.
      expect(await terms(), containsPair('payments', -10 - 50 - 300));
    });

    test('goes with a payment whose day has changed', () async {
      go('2027-01-05 12:00');
      await deviated(rent, _set(200), on: '2027-01-08');
      expect((await revise(rent, payment(300, 20))).status, 200);
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);

      expect(await terms(), containsPair('payments', -200));
    });

    test('goes with a payment that is carried over', () async {
      final party = await add(event(100, '2027-02-01'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      await deviated(rent, _set(120), on: '2027-02-08');
      await deviated(party, _set(40), on: '2027-02-01');
      go('2027-02-15 12:00');
      await confirmed(
        '2027-02-15',
        2000,
        marks: [
          mark(rent, '2027-02-08', 'carried'),
          mark(party, '2027-02-01', 'carried'),
        ],
      );

      expect(await terms(), {
        'balances': 1000,
        'payments': -120 - 300,
        'events': -40,
      });
      // The closed period still has its own.
      expect(await deviationsOf(rent), [
        ['2027-02-08', _set(120), '2027-01-15'],
        ['2027-02-08', _set(120), '2027-02-15'],
      ]);
      // In the new period it can be changed again.
      await deviated(rent, _set(60), on: '2027-02-08');
      expect(await terms(), containsPair('payments', -60 - 300));
      go('2027-03-15 12:00');
      await confirmed('2027-03-15', 2000);
      expect(await terms(), {'balances': 1000, 'payments': -300});
    });

    test('is repeated without a change after a lost answer', () async {
      const id = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      final period = await openPeriod();
      Future<Reply> set({String? by, String? id}) => deviate(
        rent,
        _set(120),
        on: '2027-02-08',
        period: period,
        reason: 'Less this time',
        by: by,
        id: id,
      );

      final first = await set(id: id);
      final state = await deviationsOf(rent);
      expect((await set(id: id)).json, first.json);
      final other = await server.token('anna', _password, deviceId: deviceB);
      expect((await set(by: other)).status, 200);
      expect(await deviationsOf(rent), state);
      expect(await rows('SELECT reason FROM deviations'), [
        ['Less this time'],
      ]);
      // The other device knows of it.
      final replica = SyncBatch.fromJson((await server.sync(other)).json);
      expect(
        replica.changes
            .where((change) => change.entity == 'deviations')
            .where((change) => change.row != null),
        hasLength(1),
      );

      // One that does not know yet that the period is closed.
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      await refuses(() => set(), 'closedPeriodsNotRewritten');
    });

    test('of what cannot have it is refused', () async {
      final party = await add(event(100, '2027-01-25'));
      final line = await add(amount('peopleLine', 100));
      final food = await add(amount('everydaySpending', 100));
      final bike = await add(goal(3000, contribution: 250));
      final later = await add(
        goal(3000, contribution: 250),
        from: '2027-02-15',
      );
      const item = 'payload.item';
      const wrong = 'payload.change';

      // The initial period has neither contributions nor the line.
      for (final id in [bike, line]) {
        await refuses(() => deviate(id, _set(1)), 'invalidPayload', item);
      }
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      final paid = await add(payment(5, 9, name: 'Paid'));
      await send('markPayment', {
        'itemId': paid,
        'occurrence': '2027-02-09',
        'mark': 'paid',
      });

      for (final (id, to, on, code, field)
          in <(String, Json, String?, String, String?)>[
            (_unknownId, _skip, null, 'notFound', null),
            // Without a day, before the period and after it.
            (rent, _skip, null, 'invalidPayload', item),
            (rent, _skip, '2027-01-08', 'closedPeriodsNotRewritten', null),
            (rent, _skip, '2027-03-08', 'invalidPayload', item),
            (paid, _skip, '2027-02-09', 'invalidPayload', item),
            (party, _skip, '2027-01-24', 'invalidPayload', item),
            (food, _skip, '2027-01-25', 'invalidPayload', item),
            (bike, _skip, '2027-01-25', 'invalidPayload', item),
            (later, _skip, null, 'invalidPayload', item),
            (income, _skip, null, 'invalidPayload', item),
            (schedule, _skip, null, 'invalidPayload', item),
            // A change of another kind of item.
            (rent, _move('2027-02-10'), '2027-02-08', 'invalidPayload', wrong),
            (rent, _extra(1), '2027-02-08', 'invalidPayload', wrong),
            (party, _extra(1), '2027-01-25', 'invalidPayload', wrong),
            (food, _extra(1), null, 'invalidPayload', wrong),
            (line, _move('2027-02-10'), null, 'invalidPayload', wrong),
            (bike, _move('2027-02-10'), null, 'invalidPayload', wrong),
            (
              party,
              _move('2027-01-14'),
              '2027-01-25',
              'closedPeriodsNotRewritten',
              null,
            ),
            (
              rent,
              {
                'type': 'setAmount',
                'amount': {'minor': 1, 'currency': 'USD'},
              },
              '2027-02-08',
              'invalidPayload',
              '$wrong.amount',
            ),
          ]) {
        await refuses(() => deviate(id, to, on: on), code, field);
      }
      await refuses(
        () => deviate(rent, _skip, on: '2027-02-08', period: _unknownId),
        'notFound',
      );

      // The same with a payout: nothing of it is recorded.
      go('2027-02-15 12:00');
      for (final (deviations, code, field) in [
        ([change(_unknownId, _skip)], 'notFound', null),
        (
          [change(food, _skip), change(rent, _skip, on: '2027-02-08')],
          'closedPeriodsNotRewritten',
          null,
        ),
        (
          [change(food, _skip), change(food, _set(5))],
          'invalidPayload',
          'payload.deviations[1].item',
        ),
        (
          [change(bike, _extra(1))],
          'invalidPayload',
          'payload.deviations[0].change',
        ),
      ]) {
        await refuses(
          () => confirm('2027-02-15', 2000, deviations: deviations),
          code,
          field,
        );
      }
    });
  });

  test('the changes of a payout are as if made one after another', () async {
    const day = '2027-01-25';
    final pairs = [
      [_skip, _move('2027-01-28')],
      [_move('2027-01-28'), _skip],
      [_set(7), _move('2027-01-28')],
      [_move('2027-01-28'), _set(7)],
    ];
    final together = [for (final _ in pairs) await add(event(100, day))];
    final apart = [for (final _ in pairs) await add(event(100, day))];
    go('2027-01-15 12:00');
    await confirmed(
      '2027-01-15',
      2000,
      deviations: [
        for (final (i, pair) in pairs.indexed)
          for (final to in pair) change(together[i], to, on: day),
      ],
    );

    for (final (i, pair) in pairs.indexed) {
      for (final to in pair) {
        await deviated(apart[i], to, on: day);
      }

      expect(
        await deviationsOf(together[i]),
        await deviationsOf(apart[i]),
        reason: '$pair',
      );
    }

    // A skipped event with a new day is expected again.
    expect(await deviationsOf(together.first), [
      [day, _move('2027-01-28'), '2027-01-15'],
    ]);
  });

  test('S-10d: the latest event is cut first, by the day it has now', () async {
    final party = await add(event(100, '2027-01-20'));
    await add(event(100, '2027-01-25'));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 150);
    await deviated(party, _move('2027-01-28'), on: '2027-01-20');

    expect(await cuts(), [(party, 100, 50)]);
  });

  group('an event is moved', () {
    late String party;

    setUp(() async {
      party = await add(event(200, '2027-01-25'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
    });

    Future<num> ahead(int payout) async => _eur(
      (await feed()).payouts[payout].deductions
          .where((d) => d.kind == PayoutDeductionKind.events)
          .fold(Money(0, currencies['EUR']!), (sum, d) => sum + d.amount),
    );

    test('within the period and to another one', () async {
      await deviated(party, _move('2027-02-05'), on: '2027-01-25');
      expect(await terms(), containsPair('events', -200));

      await deviated(party, _move('2027-03-20'), on: '2027-01-25');
      expect(await terms(), {'balances': 1000});
      expect((await ahead(0), await ahead(1)), (0, -200));
      expect(await free(), 2000);

      // Another amount does not move it back.
      await deviated(party, _set(80), on: '2027-01-25');
      expect((await ahead(0), await ahead(1)), (0, -80));

      // It is not left open, and waits for its period.
      go('2027-02-15 12:00');
      await refuses(
        () => confirm(
          '2027-02-15',
          2000,
          marks: [mark(party, '2027-01-25', 'skipped')],
        ),
        'invalidPayload',
        'payload.closingMarks[0].item',
      );
      await confirmed('2027-02-15', 2000);
      expect(await terms(), {'balances': 1000});
      expect(await ahead(0), -80);
      go('2027-03-15 12:00');
      await confirmed('2027-03-15', 2000);
      expect(await terms(), containsPair('events', -80));
      expect(await marksOf(party), isEmpty);

      go('2027-04-15 12:00');
      await confirmed('2027-04-15', 2000);
      expect(await marksOf(party), [
        ['2027-01-25', 'not_marked', '2027-03-15', null],
      ]);
      expect(await terms(), {'balances': 1000});
    });

    test('back, and a skipped one is expected again', () async {
      await deviated(party, _skip, on: '2027-01-25');
      expect(await terms(), {'balances': 1000});
      await deviated(party, _move('2027-02-20'), on: '2027-01-25');
      expect(await ahead(0), -200);
      await deviated(party, _move('2027-01-25'), on: '2027-01-25');

      expect(await terms(), containsPair('events', -200));
      expect(await deviationsOf(party), hasLength(1));

      // It keeps its amount on another day.
      await deviated(party, _set(50), on: '2027-01-25');
      await deviated(party, _move('2027-01-28'), on: '2027-01-25');
      expect(await terms(), containsPair('events', -50));
    });

    test('and is not expected on its old day as well', () async {
      final trip = await add(event(70, '2027-02-14'));
      await deviated(trip, _move('2027-01-20'), on: '2027-02-14');
      go('2027-02-14 12:00');
      // The payout is early: the 14th is of the new period, the 20th is not.
      await confirmed(
        '2027-02-15',
        2000,
        actual: '2027-02-13',
        marks: [mark(party, '2027-01-25', 'skipped')],
      );

      expect(await terms(), {'balances': 1000});
      expect(await marksOf(trip), [
        ['2027-02-14', 'not_marked', '2027-01-15', null],
      ]);
      // It is over, although its old day is in the new period.
      await refuses(
        () => deviate(trip, _move('2027-03-01'), on: '2027-02-14'),
        'invalidPayload',
        'payload.item',
      );
    });

    test('only once: next year it is on its day', () async {
      final yearly = await add({...event(30, '2027-01-26'), 'repeats': true});
      await deviated(yearly, _move('2027-02-20'), on: '2027-01-26');
      expect((await ahead(0), await ahead(11)), (-30, -30));
    });

    test('a carried one has no other day', () async {
      go('2027-02-15 12:00');
      await confirmed(
        '2027-02-15',
        2000,
        marks: [mark(party, '2027-01-25', 'carried')],
      );
      await refuses(
        () => deviate(party, _move('2027-03-20'), on: '2027-01-25'),
        'invalidPayload',
        'payload.change',
      );
      await deviated(party, _skip, on: '2027-01-25');
      expect(await terms(), {'balances': 1000});
    });
  });

  test('S-3e: another time zone does not move what is closed', () async {
    go('2027-01-15 23:30');
    await record(-10, at: '2027-01-14 23:30', intent: 'everyday');
    await record(-20, at: '2027-01-14 12:00', intent: 'everyday');
    await confirmed('2027-01-15', 2000);
    server.clock.advance(const Duration(minutes: 1));
    final days = await rows(
      'SELECT id, occurred_on::text FROM transactions ORDER BY id',
    );
    final closed = await snapshotOf('2026-12-24');
    // In Berlin it is January 16.
    expect((await feed()).computedFor, LocalDate(2027, 1, 16));

    await send('updateSettings', {'timeZone': 'America/New_York'});

    expect(
      await rows('SELECT id, occurred_on::text FROM transactions ORDER BY id'),
      days,
    );
    expect(await snapshotOf('2026-12-24'), closed);
    final view = await feed();
    final next = view.canSpend.nextExpectedPayout!;
    expect(view.computedFor.daysUntil(next), 31);
    expect(
      view.canSpend.perDay(view.computedFor),
      view.canSpend.untilPayout.divFloor(31),
    );
  });

  test('S-4a: the income of a late payout changes', () async {
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    go('2027-02-17 12:00');
    final before = await rows('SELECT o::text FROM payouts o');
    Future<Reply> raise(String from) =>
        revise(income, incomeOf(3000, 2900), from: from);

    await refuses(() => raise('2027-01-05'), 'closedPeriodsNotRewritten');
    expect((await raise('2027-02-01')).status, 200);

    final view = await feed();
    expect(view.canSpend.delayed, isTrue);
    expect(view.payouts.first.expectedDate, LocalDate(2027, 2, 15));
    for (final payout in view.payouts) {
      expect(payout.income.toJson(), _corridor(3000, 2900));
    }
    expect(await rows('SELECT o::text FROM payouts o'), before);
  });

  test('S-16b: a record of a closed period changes its spending', () async {
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    await record(-30, intent: 'everyday');
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);
    final snapshot = await snapshotOf('2027-01-15');
    Future<List<num>> spent() async {
      final state = await load();

      return [
        for (final period in state.periods)
          _eur(EverydaySpending.actual(state, period)),
      ];
    }

    Future<Reply> spend(num euros, String at) =>
        server.command(token, 'recordTransaction', {
          'accountId': card,
          'amount': _money(euros),
          'occurredAt': '${at}T12:00:00Z',
          'intent': 'everyday',
        });

    expect(await spent(), [0, 30, 0]);
    await refuses(() => spend(0, '2027-01-20'), 'zeroAmount');
    await refuses(() => spend(-45, '2027-02-16'), 'futureDate');
    expect((await spend(-45, '2027-01-20')).status, 200);

    expect(await spent(), [0, 75, 0]);
    expect(await snapshotOf('2027-01-15'), snapshot);
  });

  group('S-10f: no payout', () {
    late String rent;
    late String payout;

    setUp(() async {
      rent = await add(payment(300, 20));
      await add(amount('everydaySpending', 900));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      go('2027-02-18 12:00');
    });

    test('AC-91: it closes the period and opens the next one, once', () async {
      final before = await canSpend();
      final marks = [mark(rent, '2027-01-20', 'carried')];
      payout = await missed('2027-02-15', marks: marks);
      expect(await missed('2027-02-15'), payout);

      expect(await payoutOf(payout), [0, null, true, isEmpty]);
      expect(await periods(), [
        ['initial', '2026-12-24', '2027-01-15', '2027-01-15'],
        ['regular', '2027-01-15', '2027-02-15', '2027-02-15'],
        ['regular', '2027-02-15', null, '2027-03-15'],
      ]);
      expect(await marksOf(rent), [
        ['2027-01-20', 'carried', '2027-01-15', '2027-02-15'],
      ]);
      // The rent of January was subtracted before too, now also the next one.
      expect(await canSpend(), before - 300);
      expect(await free(), -(300 + 300 + 900));
      expect((await cuts()).single.$2, 900);
    });

    test('has the date and the amount of no payout', () async {
      const amountField = 'payload.amount';
      const dateField = 'payload.actualDate';
      final inflow = await record(500);

      for (final (changes, field) in <(Json, String)>[
        ({'amount': _money(1)}, amountField),
        ({'noPayout': false}, amountField),
        ({'transactionId': inflow}, 'payload.transactionId'),
        ({'actualDate': '2027-02-16'}, dateField),
        ({'actualDate': '2027-02-14'}, dateField),
      ]) {
        await refuses(
          () => server.command(token, 'confirmPayout', {
            'expectedDate': '2027-02-15',
            'amount': _money(0),
            'actualDate': '2027-02-15',
            'noPayout': true,
            'closingMarks': <Object?>[],
            ...changes,
          }),
          'invalidPayload',
          field,
        );
      }

      await missed('2027-02-15');
      // Its day has not come yet.
      await refuses(() => noPayout('2027-03-15'), 'futureDate');
    });

    test('after a very late one it has the first day of the period', () async {
      go('2027-03-16 12:00');
      await confirmed('2027-02-15', 2000, actual: '2027-03-16');
      await refuses(
        () => noPayout('2027-03-15'),
        'invalidPayload',
        'payload.actualDate',
      );
      final reply = await noPayout('2027-03-15', actual: '2027-03-16');
      expect(reply.status, 200, reason: '${reply.json}');
      expect((await periods()).last, [
        'regular',
        '2027-03-16',
        null,
        '2027-04-15',
      ]);
    });

    test('AC-129: only a large inflow there can be the payout', () async {
      final old = await record(700, at: '2027-02-14 12:00');
      await missed('2027-02-15');
      await record(150, intent: 'everyday');
      await record(1000, on: savings);
      await record(-1000);
      // A transfer from another own account.
      final wallet = await account('Wallet', 'everyday', 5000);
      await record(-800, on: wallet);
      await record(800);
      // One from the savings waits in the review, but it is a transfer too.
      final waiting = (await feed()).current.reviewCount;
      await record(900);
      await record(-900, on: savings);
      expect((await feed()).current.reviewCount, waiting + 1);
      expect(await delayed(), isEmpty);
      // Of the closed period.
      expect(await purposeOf(old), isNull);

      final late = await record(1900, at: '2027-02-16 12:00');
      expect(await delayed(), [late]);
      // It is not the next payout.
      expect(await toConfirm(), isNull);

      // The first one first.
      final larger = await record(2500);
      expect(await delayed(), [late, larger]);
    });

    test('AC-116: yes, it is the payout', () async {
      payout = await missed('2027-02-15');
      final late = await record(1900);
      final snapshot = await snapshotOf('2027-01-15');
      final other = await record(400);
      expect(await delayed(), [late, other]);
      final before = await periods();
      final can = await canSpend();
      final everyday = (await feed()).current.everydaySpent!;

      expect((await answer(late)).status, 200);
      expect(await payoutOf(payout), [
        1900,
        late,
        false,
        [
          [0, 1900, null],
        ],
      ]);
      expect(await purposeOf(late), 'payout');
      expect(await periods(), before);
      expect(await snapshotOf('2027-01-15'), snapshot);
      expect(await free(), 1900 - 300 - 900);
      // The money was there already.
      expect(await canSpend(), can);
      expect(
        _eur((await feed()).current.everydaySpent! - everyday),
        1900,
        reason: 'the inflow does not make up for spending any more',
      );
      expect(await delayed(), isEmpty);

      // Again, by another device, and a late "no".
      expect((await answer(late)).status, 200);
      expect(
        await answer(late, isPayout: false),
        isError(422, 'alreadyReviewed'),
      );
      expect(await answer(other), isError(422, 'alreadyReviewed'));
      expect((await missed('2027-02-15')), payout);
      expect(await payoutOf(payout), [
        1900,
        late,
        false,
        [
          [0, 1900, null],
        ],
      ]);
      await refuses(
        () =>
            server.command(token, 'deleteTransaction', {'transactionId': late}),
        'payoutLinked',
      );
    });

    test('AC-116: no, it is other income', () async {
      payout = await missed('2027-02-15');
      final bonus = await record(1900);
      expect((await answer(bonus, isPayout: false)).status, 200);
      expect((await answer(bonus, isPayout: false)).status, 200);

      expect(await purposeOf(bonus), 'otherIncome');
      expect(await payoutOf(payout), [0, null, true, isEmpty]);
      expect(await free(), -1200);
      expect(await delayed(), isEmpty);
      expect((await feed()).current.reviewCount, 0);
      await refuses(() => answer(bonus), 'alreadyReviewed');

      // The user takes it back, and is asked again.
      await send('unassign', {
        'transactionId': bonus,
        'assignment': {'type': 'otherIncome'},
      });
      expect(await delayed(), [bonus]);
      expect((await answer(bonus)).status, 200);
    });

    test('two devices answer at the same time', () async {
      payout = await missed('2027-02-15');
      final [first, second] = [await record(1900), await record(400)];
      final other = await server.token('anna', _password, deviceId: deviceB);
      late List<Reply> replies;
      await server.overtake(
        () async => replies = await Future.wait([
          answer(first),
          answer(second, by: other),
        ]),
        [],
        requests: 2,
      );
      expect([
        for (final reply in replies) reply.status,
      ], unorderedEquals([200, 422]));

      final [amount, inflow, _, history] = await payoutOf(payout);
      expect(history, [
        [0, amount, null],
      ]);
      expect([(1900, first), (400, second)], contains((amount, inflow)));
      expect([
        await purposeOf(first),
        await purposeOf(second),
      ], unorderedEquals(['payout', null]));
    });

    test('another device confirms the payout after it, and is told', () async {
      payout = await missed('2027-02-15');
      final salary = await record(150, intent: 'everyday');
      for (final inflow in [salary, null]) {
        await refuses(
          () => confirm('2027-02-15', 150, transactionId: inflow),
          'alreadyReviewed',
          'payload.expectedDate',
        );
      }
      expect(await payoutOf(payout), [0, null, true, isEmpty]);
      expect(await purposeOf(salary), isNull);
      expect(await missed('2027-02-15'), payout);

      // Once it has an amount, "no payout" gets it as before.
      expect((await correct(payout, 150)).status, 200);
      expect(await missed('2027-02-15'), payout);
      expect((await confirm('2027-02-15', 160)).json!['result'], {
        'payoutId': payout,
      });
      expect((await payoutOf(payout)).first, 150);
    });

    group('AC-116: after "no" it is offered from the payday on', () {
      setUp(() => missed('2027-02-15'));

      Future<String> other(num euros, String at) async {
        go(at);
        final inflow = await record(euros);
        expect((await answer(inflow, isPayout: false)).status, 200);

        return inflow;
      }

      for (final (day, isOffered) in [
        ('2027-03-14', true),
        ('2027-03-08', true),
        ('2027-03-07', false),
      ]) {
        test('one of $day', () async {
          final salary = await other(1900, '$day 12:00');
          go('2027-03-14 13:00');
          expect(await toConfirm(), isNull);

          go('2027-03-15 12:00');
          expect(
            (await toConfirm())!.transactionId,
            isOffered ? salary : isNull,
          );

          if (isOffered) {
            await confirmed(
              '2027-03-15',
              1900,
              actual: day,
              transactionId: salary,
            );
            expect(await purposeOf(salary), 'payout');
          }
        });
      }

      test('a new large one is before it, a small one is not', () async {
        final bonus = await other(2500, '2027-03-13 12:00');
        go('2027-03-15 12:00');
        await record(30, intent: 'everyday');
        expect((await toConfirm())!.transactionId, bonus);
        final salary = await record(2100);
        expect((await toConfirm())!.transactionId, salary);
      });

      test('not in a period that has a payout', () async {
        go('2027-03-15 12:00');
        await confirmed('2027-03-15', 2000);
        go('2027-04-14 12:00');
        final gift = await record(900);
        await send('assign', {
          'transactionId': gift,
          'assignment': {'type': 'otherIncome'},
        });
        go('2027-04-15 12:00');
        expect((await toConfirm())!.transactionId, isNull);
      });
    });

    test('what is not asked about is refused', () async {
      payout = await missed('2027-02-15');
      final small = await record(150, intent: 'everyday');
      final expense = await record(-500);
      final elsewhere = await record(900, on: savings);
      final old = await record(700, at: '2027-02-14 12:00');
      const field = 'payload.transactionId';

      for (final (inflow, code, at) in [
        (_unknownId, 'notFound', null),
        (small, 'invalidPayload', field),
        (expense, 'invalidPayload', field),
        (elsewhere, 'invalidPayload', field),
        (old, 'closedPeriodsNotRewritten', null),
      ]) {
        for (final isPayout in [true, false]) {
          await refuses(() => answer(inflow, isPayout: isPayout), code, at);
        }
      }
    });

    test('the next payday asks for the next payout', () async {
      await missed('2027-02-15');
      final late = await record(1900);
      go('2027-03-15 12:00');
      final salary = await record(2100);
      expect((await toConfirm())!.transactionId, salary);
      expect(await delayed(), [late]);

      await confirmed('2027-03-15', 2100, transactionId: salary);
      expect(await delayed(), isEmpty);
      await refuses(() => answer(late), 'closedPeriodsNotRewritten');
    });
  });

  test('S-10 AC-20: a payout says which command has confirmed it', () async {
    go('2027-01-15 12:00');
    final other = await server.token('anna', _password, deviceId: deviceB);
    final [first, second] = [server.random.uuid(), server.random.uuid()];
    final reply = await confirm('2027-01-15', 2000, id: first);
    expect((await confirm('2027-01-15', 2000, id: first)).json, reply.json);
    expect(
      (await confirm(
        '2027-01-15',
        2000,
        by: other,
        id: second,
      )).json!['result'],
      reply.json!['result'],
    );

    final batch = SyncBatch.fromJson((await server.sync(other)).json);
    expect(
      batch.changes
          .where((change) => change.entity == 'payouts')
          .single
          .row!['command_id'],
      first,
    );
  });

  group('S-10f: the cuts of "no payout"', () {
    late String rent;
    late String food;
    late String trip;
    late String birthday;
    late String payout;
    late String snapshot;
    const day = '2027-03-20';
    const start = '2027-02-15';

    setUp(() async {
      rent = await add(payment(300, 20));
      food = await add(amount('everydaySpending', 900));
      trip = await add(goal(5000, contribution: 300));
      birthday = await add(event(100, '2027-02-20'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      go('2027-02-18 12:00');
      final reply = await noPayout(
        '2027-02-15',
        marks: [mark(trip, null, 'carried')],
        deviations: [
          change(food, _set(0)),
          // More than in the plan: it is not a cut.
          change(rent, _set(350), on: '2027-02-20'),
          change(birthday, _set(20), on: '2027-02-20'),
          change(trip, _skip),
        ],
      );
      expect(reply.status, 200, reason: '${reply.json}');
      payout = (reply.json!['result']! as Json)['payoutId']! as String;
      snapshot = '${await snapshotOf('2027-01-15')}';
      expect(await free(), -(350 + 20));
    });

    Future<void> areGone(num amount) async {
      expect(await deviationsOf(food), isEmpty);
      expect(await deviationsOf(birthday), isEmpty);
      // What the closed period left of the contribution was there before.
      expect(await deviationsOf(trip), [
        [null, _extra(300), start],
      ]);
      expect(await deviationsOf(rent), [
        ['2027-02-20', _set(350), start],
      ]);
      expect(await free(), amount - 350 - 900 - 100 - 600);
      expect('${await snapshotOf('2027-01-15')}', snapshot);
    }

    test('AC-116: they are gone when it came after all', () async {
      final late = await record(1900);
      expect((await answer(late)).status, 200);
      await areGone(1900);
      expect((await payoutOf(payout))[3], [
        [0, 1900, null],
      ]);

      // A cut from now on is one of the user, also for a late second answer.
      await deviated(food, _set(500));
      final other = await server.token('anna', _password, deviceId: deviceB);
      expect((await answer(late, by: other)).status, 200);
      expect(await deviationsOf(food), [
        [null, _set(500), start],
      ]);
    });

    test('AC-93: and when its amount is corrected, once', () async {
      final id = server.random.uuid();
      expect((await correct(payout, 1900, id: id)).status, 200);
      await areGone(1900);
      await deviated(food, _set(500));
      expect((await correct(payout, 1900, id: id)).status, 200);
      expect((await correct(payout, 1800)).status, 200);
      expect((await correct(payout, 0)).status, 200);
      expect((await correct(payout, 1700)).status, 200);
      expect(await deviationsOf(food), [
        [null, _set(500), start],
      ]);
    });

    test('AC-117: and when it gets a transaction', () async {
      final late = await record(1900);
      expect((await replace(payout, late, reason: 'Late')).status, 200);
      await areGone(1900);
    });

    test('AC-116: two devices answer, they are taken back once', () async {
      final late = await record(1900);
      final other = await server.token('anna', _password, deviceId: deviceB);
      late List<Reply> replies;
      await server.overtake(
        () async => replies = await Future.wait([
          answer(late),
          answer(late, by: other),
        ]),
        [],
        requests: 2,
      );
      expect([for (final reply in replies) reply.status], [200, 200]);
      await areGone(1900);
    });

    test('they stay with another income', () async {
      final before = await rows('SELECT * FROM deviations ORDER BY id');
      final bonus = await record(1900);
      expect((await answer(bonus, isPayout: false)).status, 200);
      expect(await rows('SELECT * FROM deviations ORDER BY id'), before);
    });

    test('what was changed since stays, also to the same amount', () async {
      await deviated(food, _set(0));
      await deviated(trip, _set(50));
      final late = await record(1900);
      expect((await answer(late)).status, 200);
      expect(await deviationsOf(food), [
        [null, _set(0), start],
      ]);
      expect(await deviationsOf(trip), [
        [null, _set(50), start],
      ]);
      expect(await deviationsOf(birthday), isEmpty);
    });

    test('one that has moved to the next period stays there', () async {
      await deviated(birthday, _move(day), on: '2027-02-20');
      go('2027-03-16 12:00');
      final next = await missed('2027-03-15');
      final moved = await deviationsOf(birthday);
      expect(moved, hasLength(2));
      expect((await correct(next, 1900)).status, 200);
      expect(await deviationsOf(birthday), moved);
    });
  });

  group('S-10g: a payout is corrected', () {
    late String payout;
    late String inflow;

    setUp(() async {
      await add(amount('everydaySpending', 1700));
      await add(goal(5000, contribution: 300));
      go('2027-01-15 12:00');
      inflow = await record(2000);
      payout = await confirmed('2027-01-15', 2000, transactionId: inflow);
      server.clock.advance(const Duration(minutes: 1));
    });

    test('AC-93: from 2,000 to 1,800, with a reason', () async {
      final [[allocation]] = await rows(
        'SELECT allocation FROM periods WHERE allocation IS NOT NULL',
      );
      final before = await periods();
      final can = await canSpend();

      for (final reason in [null, ' ']) {
        await refuses(
          () => correct(payout, 1800, reason: reason),
          'reasonRequired',
        );
      }
      final id = server.random.uuid();
      expect((await correct(payout, 1800, id: id)).status, 200);
      expect((await correct(payout, 1800, id: id)).status, 200);

      expect(await payoutOf(payout), [
        1800,
        inflow,
        false,
        [
          [2000, 1800, 'Counted again'],
        ],
      ]);
      expect(await free(), -200);
      expect((await cuts()).single.$3, 100);
      expect(await periods(), before);
      expect(
        (await rows(
          'SELECT allocation FROM periods WHERE allocation IS NOT NULL',
        )).single.single,
        allocation,
      );
      // No money has moved.
      expect(await canSpend(), can);

      // The same amount says nothing new, an old confirmation neither.
      expect((await correct(payout, 1800)).status, 200);
      expect((await confirm('2027-01-15', 2000)).json!['result'], {
        'payoutId': payout,
      });
      expect((await payoutOf(payout))[3], hasLength(1));
      expect((await payoutOf(payout))[0], 1800);

      expect((await correct(payout, 2100, reason: 'Bonus')).status, 200);
      expect((await payoutOf(payout))[3], [
        [2000, 1800, 'Counted again'],
        [1800, 2100, 'Bonus'],
      ]);
      expect(await free(), 100);
    });

    test('AC-117: another inflow of the same amount', () async {
      final right = await record(2000);
      final snapshot = await rows('SELECT * FROM periods ORDER BY start_date');
      final can = await canSpend();
      expect((await replace(payout, right)).status, 200);
      expect((await replace(payout, right)).status, 200);

      expect(await payoutOf(payout), [2000, right, false, isEmpty]);
      expect(
        [await purposeOf(right), await purposeOf(inflow)],
        ['payout', null],
      );
      // Large as it is, the user has to say what it was.
      expect((await feed()).current.reviewCount, 1);
      expect(await rows('SELECT * FROM periods ORDER BY start_date'), snapshot);
      expect(await canSpend(), can);

      await refuses(
        () => server.command(token, 'deleteTransaction', {
          'transactionId': right,
        }),
        'payoutLinked',
      );
      await send('deleteTransaction', {'transactionId': inflow});
      expect(await canSpend(), can - 2000);
      expect(_eur((await feed()).current.everydaySpent!), 0);
      expect(await free(), 0);
    });

    test('AC-117: another amount needs a reason', () async {
      final right = await record(1800);
      await refuses(() => replace(payout, right), 'reasonRequired');
      expect((await replace(payout, right, reason: 'Wrong one')).status, 200);
      expect(await payoutOf(payout), [
        1800,
        right,
        false,
        [
          [2000, 1800, 'Wrong one'],
        ],
      ]);
      expect(await free(), -200);
    });

    test('the old inflow is again what it was', () async {
      final income = await record(500);
      await send('assign', {
        'transactionId': income,
        'assignment': {'type': 'otherIncome'},
      });
      final small = await record(100, intent: 'everyday');

      for (final (id, purpose) in [
        (income, 'otherIncome'),
        (small, 'everyday'),
      ]) {
        final was = await purposeOf(id);
        final spent = (await feed()).current.everydaySpent;
        expect((await replace(payout, id, reason: 'x')).status, 200);
        expect(await purposeOf(id), 'payout');
        expect((await replace(payout, inflow, reason: 'x')).status, 200);
        expect(await purposeOf(id), was, reason: purpose);
        expect((await feed()).current.everydaySpent, spent);
      }
    });

    test('a payout without an inflow gets it later', () async {
      go('2027-02-15 12:00');
      final next = await confirmed('2027-02-15', 2000);
      final salary = await record(2000);
      final spent = (await feed()).current.everydaySpent!;
      expect((await replace(next, salary)).status, 200);
      expect(await payoutOf(next), [2000, salary, false, isEmpty]);
      expect(_eur((await feed()).current.everydaySpent! - spent), 2000);
    });

    test('it did not come after all, and came later', () async {
      await refuses(
        () => correct(payout, 0),
        'invalidPayload',
        'payload.amount',
      );
      go('2027-02-15 12:00');
      final next = await confirmed('2027-02-15', 2000);
      expect((await correct(next, 0)).status, 200);
      expect(await payoutOf(next), [
        0,
        null,
        true,
        [
          [2000, 0, 'Counted again'],
        ],
      ]);
      final late = await record(1700);
      expect(await delayed(), [late]);
      expect((await answer(late)).status, 200);
      expect((await payoutOf(next))[3], [
        [2000, 0, 'Counted again'],
        [0, 1700, null],
      ]);
    });

    test('what cannot be corrected is refused', () async {
      const field = 'payload.transactionId';
      final early = await record(1800, at: '2027-01-14 12:00');
      final expense = await record(-1700);
      final elsewhere = await record(1800, on: savings);
      await refuses(
        () => server.command(token, 'correctPayout', {
          'payoutId': payout,
          'amount': {'minor': 1, 'currency': 'USD'},
          'reason': 'x',
        }),
        'invalidPayload',
        'payload.amount',
      );
      await refuses(() => correct(_unknownId, 5), 'notFound');
      await refuses(() => replace(_unknownId, inflow), 'notFound');

      for (final (id, code, at) in [
        (_unknownId, 'notFound', null),
        (early, 'closedPeriodsNotRewritten', null),
        (expense, 'invalidPayload', field),
        (elsewhere, 'invalidPayload', field),
      ]) {
        await refuses(() => replace(payout, id, reason: 'x'), code, at);
      }

      final right = await record(1800);
      go('2027-02-15 12:00');
      final next = await confirmed('2027-02-15', 2000);
      // The inflow of another payout.
      await refuses(() => replace(next, inflow), 'alreadyReviewed');
      await refuses(() => correct(payout, 1800), 'closedPeriodsNotRewritten');
      await refuses(
        () => replace(payout, right, reason: 'x'),
        'closedPeriodsNotRewritten',
      );
    });
  });

  group('S-7: what is there at the start of a pot', () {
    setUp(() => haveSavings(2000));

    Future<(num, num, num)> stateOf(String item) async {
      final SavingsView(:accumulated, :contribution, :left) = await pot(item);

      return (_eur(accumulated), _eur(contribution), _eur(left));
    }

    test('does not change a closed period', () async {
      final trip = await add(goal(1200, date: '2027-04-15'));
      final bike = await add(goal(3000, contribution: 100));
      await add(amount('peopleLine', 50));
      await add(payment(300, 20));
      // Its last payout is that of the period, nothing is set aside.
      await add(goal(700, date: '2027-02-10'));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      await deviated(bike, _set(90));
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      final snapshot = await snapshotOf('2027-01-15');
      expect(snapshot, everyElement(isNotEmpty));
      expect(await stateOf(trip), (0, 400, 400));

      server.clock.advance(const Duration(minutes: 1));
      final car = await add(goal(900, date: '2027-04-15'), opening: 600);
      await add(cushionData(120), opening: 500);
      expect(await snapshotOf('2027-01-15'), snapshot);
      expect(await stateOf(trip), (0, 400, 400));

      expect((await undo(car)).status, 200);
      expect(await snapshotOf('2027-01-15'), snapshot);
    });

    test('is not in a period that ended before it', () async {
      final bike = await add(goal(3000, contribution: 100));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);

      // The payout of the 15th is confirmed two days later.
      go('2027-02-17 12:00');
      final car = await add(goal(900, date: '2027-04-15'), opening: 600);
      await refuses(
        () => confirm('2027-02-15', 2000, marks: [mark(car, null, 'skipped')]),
        'invalidPayload',
        'payload.closingMarks[0].item',
      );
      await confirmed('2027-02-15', 2000);

      expect(await marksOf(car), isEmpty);
      expect(await marksOf(bike), [
        ['2027-01-15', 'not_marked', '2027-01-15', null],
      ]);
      expect(await stateOf(car), (600, 100, 100));
      await refuses(() => undo(car), 'undoUnavailable');
    });

    test('is not in the contribution, which is fixed then', () async {
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      go('2027-01-20 12:00');
      final before = await canSpend();
      final car = await add(goal(1200, date: '2027-04-15'), opening: 300);

      // (1200 - 300) / 4, and the opening amount is no contribution.
      expect(await stateOf(car), (300, 225, 225));
      expect(await canSpend(), before - 225);
      expect(await free(), 2000 - 225);

      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      expect(await stateOf(car), (300, 300, 300));

      await deposit(_pot(car), 100);
      expect(await stateOf(car), (400, 300, 200));
      await add(cushionData(120), opening: 500);
      final reply = await revise(car, goal(1500, date: '2027-04-15'));
      expect(reply.status, 200, reason: '${reply.json}');
      expect(await stateOf(car), (400, 300, 200));

      go('2027-03-15 12:00');
      await confirmed('2027-03-15', 2000);
      expect(await stateOf(car), (400, 550, 550));
    });

    test('goes away with the creation, and so does its contribution', () async {
      final bike = await add(goal(3000, contribution: 100));
      go('2027-01-15 12:00');
      await confirmed('2027-01-15', 2000);
      server.clock.advance(const Duration(minutes: 1));
      final before = (await canSpend(), await free());
      final car = await add(goal(1200, date: '2027-04-15'), opening: 1000);

      // No more than it misses, 200 without its contribution.
      await refuses(
        () => deviate(car, _extra(151)),
        'invalidPayload',
        'payload.change.amount',
      );
      await deviated(car, _extra(150));
      expect(await stateOf(car), (1000, 200, 200));
      expect((await canSpend(), await free()), (before.$1 - 200, 1700));

      expect((await undo(car)).status, 200);
      expect((await canSpend(), await free()), before);
      expect((await feed()).savings.map((view) => view.itemId), [bike]);

      // Another cushion has nothing of the first one.
      expect((await undo(await add(cushionData(5), opening: 500))).status, 200);
      final cushion = await add(cushionData(5), opening: 40);
      expect(await stateOf(cushion), (40, 5, 5));
      expect((await undo(cushion)).status, 200);

      // All 2000 are free again.
      final boat = await add(goal(5000, contribution: 10), opening: 2000);
      expect(await stateOf(boat), (2000, 10, 10));
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 2000);
      expect(await marksOf(car), isEmpty);
      expect(await free(), 2000 - 100 - 10);
    });
  });

  test('S-10 AC-58 what a purchase of the new period took can be set aside '
      'again', () async {
    final bike = await add(goal(500, contribution: 100));
    await deposit(_pot(bike), 500);
    go('2027-01-15 12:00');
    final spent = await record(-200, on: savings);
    await send('assign', {
      'transactionId': spent,
      'assignment': {'type': 'fromGoal', 'goalId': bike},
    });
    await refuses(
      () => confirm('2027-01-15', 2000, surplusTo: part(_pot(bike), 200.01)),
      'invalidPayload',
      'payload.surplusTo.amount',
    );
    await confirmed('2027-01-15', 2000, surplusTo: part(_pot(bike), 150));

    // The goal was full when the period began: nothing was planned for it.
    expect(await free(), 1850);
    final view = (await feed()).savings.single;
    expect(
      (view.contribution, view.left),
      (
        Money(150 * 100, currencies['EUR']!),
        Money(150 * 100, currencies['EUR']!),
      ),
    );

    // The money comes back, and the contribution of the user stays.
    await send('cancelWithdrawal', {'transactionId': spent});
    expect(
      (await feed()).savings.single.accumulated,
      Money(500 * 100, currencies['EUR']!),
    );
    expect(
      (await feed()).savings.single.left,
      Money(0 * 100, currencies['EUR']!),
    );
  });

  test('a goal that is closed takes no contributions any more', () async {
    final bike = await add(goal(3000, contribution: 100));
    go('2027-01-15 12:00');
    await confirmed('2027-01-15', 2000);
    go('2027-02-15 12:00');
    await confirmed('2027-02-15', 2000);
    final closed = await snapshotOf('2027-01-15');
    await deposit(_pot(bike), 40);
    await send('recordTransaction', {
      'accountId': savings,
      'amount': _money(-40),
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': 'everyday',
      'assignment': {'type': 'fromGoal', 'goalId': bike},
    });
    final before = await canSpend();
    await send('archiveGoal', {'goalId': bike});

    expect(await canSpend(), before + 60);
    expect(await snapshotOf('2027-01-15'), closed);

    go('2027-03-15 12:00');
    await confirmed('2027-03-15', 2000);
    expect(await free(), 2000);
    expect((await feed()).savings, isEmpty);
  });

  group('a duplicate', () {
    late String rent;

    setUp(() async {
      rent = await add(payment(300, 20));
      go('2027-01-15 12:00');
    });

    test('of the inflow of a payout changes nothing of the payout', () async {
      final inflow = await record(2000);
      final payout = await confirmed('2027-01-15', 2000, transactionId: inflow);
      final before = await payoutOf(payout);
      Future<Object?> stored() =>
          rows("SELECT to_jsonb(p) - 'rev' FROM payouts p");
      final all = await stored();
      final later = await notified(2000);
      expect((await pairs()).single.skip(1), [later, inflow]);
      expect(await delayed(), isEmpty);
      expect(await toConfirm(), isNull);

      await decided(later, 'merge');
      expect((await onCard(), await purposeOf(inflow)), (3000, 'payout'));
      expect(await payoutOf(payout), before);

      await send('unmerge', {'transactionId': later});
      expect((await onCard(), await purposeOf(inflow)), (5000, 'payout'));
      expect(await purposeOf(later), null);
      expect(await payoutOf(payout), before);
      expect(await stored(), all);
    });

    test('that waits cannot be the payout', () async {
      final inflow = await record(2000);
      final later = await notified(2000);
      expect((await toConfirm())!.transactionId, inflow);
      await refuses(
        () => confirm('2027-01-15', 2000, transactionId: later),
        'notFound',
      );

      final payout = await confirmed('2027-01-15', 2000, transactionId: inflow);
      await refuses(() => replace(payout, later), 'notFound');
      // Now it is another inflow.
      await decided(later, 'different');
      expect((await replace(payout, later)).status, 200);
      expect(
        (await purposeOf(inflow), await purposeOf(later)),
        (null, 'payout'),
      );
      expect(await onCard(), 5000);
    });

    test('of the inflow that replaces another one', () async {
      final wrong = await record(1500);
      final payout = await confirmed('2027-01-15', 1500, transactionId: wrong);
      final right = await notified(2000);
      final later = await record(2000);
      expect((await replace(payout, right, reason: 'x')).status, 200);

      await decided(later, 'merge');

      expect((await payoutOf(payout)).take(2), [2000, right]);
      expect(await purposeOf(right), 'payout');
      expect(await onCard(), 4500);
    });

    for (final isClosed in [false, true]) {
      final name = isClosed ? 'closed' : 'open';

      test('with another amount of the bank, $name period', () async {
        final sourceRef = server.random.uuid();
        final item = await notified(0, sourceRef: sourceRef, isParsed: false);
        await send('recordTransaction', {
          'accountId': card,
          'amount': _money(2000),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': 'review',
          'replacesReviewItemId': item,
        });
        final [[inflow as String]] = await rows(
          'SELECT id::text FROM transactions',
        );
        final payout = await confirmed(
          '2027-01-15',
          2000,
          transactionId: inflow,
        );

        if (isClosed) {
          go('2027-02-15 12:00');
          await confirmed('2027-02-15', 100);
        }

        final before = await payoutOf(payout);
        final snapshot = await snapshotOf('2027-01-15');
        final later = await notified(2010, sourceRef: sourceRef);

        await decided(later, 'merge');

        // The balance is that of the bank, the payout is what the user said.
        expect(await onCard(), 3010);
        expect(await payoutOf(payout), before);
        expect(await snapshotOf('2027-01-15'), snapshot);
        if (!isClosed) expect((await correct(payout, 2010)).status, 200);
      });
    }

    test('of a delayed payout is asked about once', () async {
      await missed('2027-01-15');
      final inflow = await notified(1800);
      final later = await record(1800);
      expect(await delayed(), [inflow]);
      await refuses(() => answer(later), 'notFound');

      expect((await answer(inflow)).status, 200);
      await decided(later, 'merge');

      expect(await delayed(), isEmpty);
      expect((await allocation()).payout, Money(180000, currencies['EUR']!));
      expect(await onCard(), 2800);
    });

    test('of a transfer keeps an extra contribution on top of it', () async {
      final bike = await add(goal(5000, contribution: 100));
      await confirmed('2027-01-15', 1500);
      final transfer = await deposit(_pot(bike), 300);
      await deviated(bike, _extra(200));
      Future<(num, num, num)> state() async {
        final SavingsView(:contribution, :left, :accumulated) = await pot(bike);

        return (_eur(contribution), _eur(left), _eur(accumulated));
      }

      expect(await state(), (500, 200, 300));
      final later = await notified(-300);
      expect((await pairs()).single.skip(1), [later, transfer]);
      expect(await state(), (500, 200, 300));
      final spendable = await canSpend();

      await decided(later, 'merge');
      expect(await state(), (500, 200, 300));
      expect(await canSpend(), spendable);

      await send('unmerge', {'transactionId': later});
      expect(await state(), (500, 200, 300));
      expect(await canSpend(), spendable - 300);
    });

    test('a cancelled hold pays nothing, but in a closed period', () async {
      final inflow = await notified(2000, isHold: true);
      await confirmed('2027-01-15', 2000, transactionId: inflow);
      final hold = await notified(-300, isHold: true);
      Future<void> pay() => send('markPayment', {
        'itemId': rent,
        'occurrence': '2027-01-20',
        'mark': 'paid',
        'transactionId': hold,
      });
      Future<Reply> cancel(String id) => server.command(token, 'resolveHold', {
        'transactionId': id,
        'decision': 'cancelled',
      });
      await refuses(() => cancel(inflow), 'payoutLinked');
      await pay();
      final second = await notified(-250, isHold: true);
      go('2027-02-15 12:00');
      await confirmed('2027-02-15', 100);
      final snapshot = await snapshotOf('2027-01-15');

      await refuses(() => cancel(hold), 'closedPeriodsNotRewritten');
      expect((await cancel(second)).status, 200);
      expect(await snapshotOf('2027-01-15'), snapshot);
      expect(await onCard(), 2700);
    });

    test('a cancelled hold opens its payment again', () async {
      await confirmed('2027-01-15', 2000);
      final before = await canSpend();
      final hold = await notified(-300, isHold: true);
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2027-01-20',
        'mark': 'paid',
        'transactionId': hold,
      });
      expect(await marksOf(rent), hasLength(1));

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await marksOf(rent), isEmpty);
      expect(await canSpend(), before);
    });
  });

  test('no command changes a closed period', () async {
    final rent = await add(payment(300, 20));
    final gym = await add(payment(50, 21, name: 'Gym'));
    await add(amount('everydaySpending', 900));
    final line = await add(amount('peopleLine', 100));
    final bike = await add(goal(3000, contribution: 300));
    final trip = await add(goal(1200, date: '2027-02-10'));
    final boat = await add(goal(900, contribution: 50));
    go('2027-01-15 12:00');
    final inflow = await record(2000);
    final payout = await confirmed('2027-01-15', 2000, transactionId: inflow);
    final waiting = await record(2000);
    final paid = await record(-300);
    await send('markPayment', {
      'itemId': rent,
      'occurrence': '2027-01-20',
      'mark': 'paid',
      'transactionId': paid,
    });
    final large = await record(-250);
    final saved = await deposit(_pot(bike), 100);
    final debit = await record(-40, intent: 'everyday');
    final credit = await record(40, on: savings, intent: 'everyday');
    await send('assign', {
      'transactionId': debit,
      'assignment': {
        'type': 'toSavings',
        'splits': [
          {'target': _pot(bike), 'amount': _money(40)},
        ],
      },
    });
    final spent = await record(-30, on: savings);
    final fromBike = {'type': 'fromGoal', 'goalId': bike};
    await send('assign', {'transactionId': spent, 'assignment': fromBike});
    final spentLater = await record(-20, on: savings);
    server.clock.advance(const Duration(minutes: 1));
    expect((await revise(gym, payment(60, 21, name: 'Gym'))).status, 200);
    final version = (await rows(
      "SELECT id::text FROM plan_versions WHERE item_id = '$gym' "
      'ORDER BY seq DESC LIMIT 1',
    )).single.single!;
    await deviated(gym, _set(55), on: '2027-01-21');
    // Unknown in its balance, then confirmed.
    final cash = await account('Cash', 'everyday', 1000);
    server.clock.advance(const Duration(minutes: 5));
    await send('recordBalance', {
      'accountId': cash,
      'amount': _money(700),
      'kind': 'available',
      'at': server.clock.now().toIso8601String(),
    });
    final beforeBalance = server.clock.now().subtract(
      const Duration(minutes: 2),
    );
    final [[unknown]] = await rows(
      'SELECT id::text FROM transactions '
      "WHERE account_id = '$cash'",
    );
    await send('assign', {
      'transactionId': unknown,
      'assignment': {'type': 'largeOther'},
    });
    Future<List<List<Object?>>> unknownNow() => rows(
      'SELECT amount, remaining, assignment::text FROM transactions '
      "WHERE id = '$unknown'",
    );
    final unknownBefore = await unknownNow();
    // Said to be the same or not only when the period is closed.
    final merged = await record(-81);
    final mergedItem = await record(-82).then((_) => notified(-82));
    final alsoMerged = await notified(-81);
    final hold = await notified(-83, isHold: true);
    final itemsOf = {for (final [item, later, _] in await pairs()) later: item};
    expect(itemsOf, hasLength(2));
    final closed = await openPeriod();
    final before = await canSpend();

    go('2027-02-15 12:00');
    final next = await missed('2027-02-15');
    final late = await record(900);
    await send('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'accountId': card,
      'silenceDays': 3,
      'warningHidden': false,
    });
    expect(before, isNot(await canSpend()));
    server.clock.advance(const Duration(minutes: 1));
    final snapshot = await snapshotOf('2027-01-15');
    expect(snapshot, everyElement(isNotEmpty));
    final opened = await openPeriod();

    final payingFor = {
      'type': 'paymentPaid',
      'itemId': rent,
      'occurrence': '2027-01-20',
    };
    const refused = 'closedPeriodsNotRewritten';
    // What is refused, and what is taken without a change of the snapshot.
    for (final (type, payload, code) in <(String, Json, String?)>[
      (
        'markPayment',
        {'itemId': rent, 'occurrence': '2027-01-20', 'mark': 'unpaid'},
        refused,
      ),
      (
        'markPayment',
        {'itemId': gym, 'occurrence': '2027-01-21', 'mark': 'paid'},
        refused,
      ),
      ('unassign', {'transactionId': paid, 'assignment': payingFor}, refused),
      ('assign', {'transactionId': spentLater, 'assignment': fromBike}, null),
      for (final id in [spent, spentLater])
        ('cancelWithdrawal', {'transactionId': id}, null),
      for (final (period, code) in [(closed, refused), (opened, null)])
        for (final item in [line, bike])
          (
            'setDeviation',
            {'periodId': period, ...change(item, _set(7))},
            code,
          ),
      (
        'setDeviation',
        {'periodId': opened, ...change(gym, _skip, on: '2027-01-21')},
        refused,
      ),
      (
        'assign',
        {
          'transactionId': paid,
          'assignment': {'type': 'largeOther'},
        },
        refused,
      ),
      (
        'assign',
        {
          'transactionId': paid,
          'assignment': {'type': 'ownTransfer'},
          'otherAccountId': savings,
        },
        refused,
      ),
      (
        'undoPlanVersion',
        {'itemId': gym, 'versionId': version},
        'undoUnavailable',
      ),
      for (final (item, data) in [
        (line, amount('peopleLine', 500)),
        (gym, payment(1, 21, name: 'Gym')),
        (trip, goal(9999, date: '2027-02-10')),
      ])
        for (final (from, code) in [
          ('2027-02-14', refused),
          ('2027-02-15', null),
        ])
          (
            'revisePlanItem',
            {
              'itemId': item,
              'data': data,
              'effectiveFrom': from,
              'reason': 'x',
            },
            code,
          ),
      (
        'addPlanItem',
        {
          'kind': 'mandatoryPayment',
          'data': payment(5, 1, name: 'New'),
          'effectiveFrom': '2027-01-16',
        },
        refused,
      ),
      (
        'deletePlanItem',
        {'itemId': gym, 'effectiveFrom': '2027-01-16', 'reason': 'x'},
        refused,
      ),
      (
        'deletePlanItem',
        {'itemId': gym, 'effectiveFrom': '2027-02-15', 'reason': 'x'},
        null,
      ),
      (
        'editTransaction',
        {'transactionId': inflow, 'amount': _money(1)},
        'payoutLinked',
      ),
      ('deleteTransaction', {'transactionId': inflow}, 'payoutLinked'),
      (
        'editTransaction',
        {'transactionId': paid, 'amount': _money(-1)},
        'invalidPayload',
      ),
      ('deleteTransaction', {'transactionId': paid}, 'invalidPayload'),
      ('editTransaction', {'transactionId': large, 'amount': _money(-1)}, null),
      (
        'assign',
        {
          'transactionId': large,
          'assignment': {'type': 'largeOther'},
        },
        null,
      ),
      ('deleteTransaction', {'transactionId': large}, null),
      (
        'resolveDuplicate',
        {'reviewItemId': itemsOf[mergedItem], 'decision': 'different'},
        null,
      ),
      (
        'resolveDuplicate',
        {'reviewItemId': itemsOf[alsoMerged], 'decision': 'merge'},
        null,
      ),
      ('unmerge', {'transactionId': merged}, 'alreadyReviewed'),
      ('unmerge', {'transactionId': alsoMerged}, null),
      for (final decision in ['keep', 'cancelled'])
        ('resolveHold', {'transactionId': hold, 'decision': decision}, null),
      ('deleteTransaction', {'transactionId': saved}, null),
      // Kept apart by this, and then one transfer again by the rule.
      (
        'deleteTransaction',
        {'transactionId': debit, 'otherSideId': credit},
        null,
      ),
      (
        'saveTransferRule',
        {
          'toAccountId': savings,
          'fromAccountId': card,
          'amount': _money(40),
          'target': _pot(bike),
        },
        null,
      ),
      for (final (account, euros) in [(savings, 40), (card, -40)])
        (
          'recordTransaction',
          {
            'accountId': account,
            'amount': _money(euros),
            'occurredAt': '2027-01-15T15:00:00Z',
            'intent': 'review',
          },
          null,
        ),
      (
        'recordTransaction',
        {
          'accountId': card,
          'amount': _money(-70),
          'occurredAt': '2027-01-25T12:00:00Z',
          'intent': 'everyday',
        },
        null,
      ),
      for (final intent in ['everyday', 'review'])
        (
          'recordTransaction',
          {
            'accountId': cash,
            'amount': _money(intent == 'review' ? -260 : -250),
            'occurredAt': beforeBalance.toIso8601String(),
            'intent': intent,
          },
          null,
        ),
      (
        'recordBalance',
        {
          'accountId': card,
          'amount': _money(5),
          'kind': 'available',
          'at': '2027-01-30T12:00:00Z',
        },
        null,
      ),
      ('archiveGoal', {'goalId': boat}, null),
      (
        'archiveGoal',
        {
          'goalId': bike,
          'moveTo': {'kind': 'goal', 'goalId': trip},
        },
        null,
      ),
      for (final isPayout in [true, false])
        (
          'answerDelayedPayout',
          {'transactionId': waiting, 'isPayout': isPayout},
          refused,
        ),
      (
        'correctPayout',
        {'payoutId': payout, 'amount': _money(1), 'reason': 'x'},
        refused,
      ),
      (
        'replacePayoutTransaction',
        {'payoutId': payout, 'transactionId': waiting, 'reason': 'x'},
        refused,
      ),
      (
        'replacePayoutTransaction',
        {'payoutId': next, 'transactionId': waiting, 'reason': 'x'},
        refused,
      ),
      ('answerDelayedPayout', {'transactionId': late, 'isPayout': true}, null),
      (
        'correctPayout',
        {'payoutId': next, 'amount': _money(1), 'reason': 'x'},
        null,
      ),
      // A phone that was offline, with the balance of that day.
      (
        'recordNotification',
        {
          'sourceRef': server.random.uuid(),
          'notificationKey': 'a1' * 32,
          'package': 'com.example.bank',
          'postedAt': '2027-01-28T12:00:00.000Z',
          'parsed': {
            'amount': _money(-60),
            'isHold': false,
            'balance': _money(400),
            'balanceKind': 'available',
          },
        },
        null,
      ),
      ('updateSettings', {'timeZone': 'Asia/Tokyo', 'setupStep': 'done'}, null),
      (
        'confirmPayout',
        {
          'expectedDate': '2027-01-15',
          'amount': _money(0),
          'actualDate': '2027-01-15',
          'noPayout': true,
          'closingMarks': <Object?>[],
        },
        null,
      ),
      (
        'confirmPayout',
        {
          'expectedDate': '2027-01-15',
          'amount': _money(1),
          'actualDate': '2027-01-15',
          'closingMarks': <Object?>[],
          'deviations': [change(line, _skip)],
          'surplusTo': part(_cushion, 1),
        },
        null,
      ),
    ]) {
      final reply = await server.command(token, type, payload);
      expect(
        (reply.status, reply.json?['code']),
        (code == null ? 200 : 422, code),
        reason: '$type $payload ${reply.json}',
      );
      expect(
        await snapshotOf('2027-01-15'),
        snapshot,
        reason: '$type $payload',
      );
      expect(await unknownNow(), unknownBefore, reason: '$type $payload');
    }

    expect(
      await rows(
        'SELECT count(*)::int FROM transactions t JOIN transfers r '
        'ON r.id = t.transfer_id WHERE r.by_rule AND t.deleted_at IS NULL',
      ),
      [
        [2],
      ],
    );
  });

  /// Six payouts in a row, early and late, with all that can be between them.
  /// What is left, and how the payout covers the plan with its one-off changes,
  /// is counted here once more, from what was entered.
  for (final seed in [1, 2, 3, 4]) {
    test('no money is lost or counted twice (seed $seed)', () async {
      final random = Random(seed);
      bool chance(int percent) => random.nextInt(100) < percent;
      const line = 300;
      final plans = {
        await add(goal(100000, contribution: 300)): 300,
        await add(cushionData(120)): 120,
      };
      final [bike, cushion] = plans.keys.toList();
      // The pots that were added on the way, with what was in them. Those of the
      // open period can be undone.
      await haveSavings(20000);
      final openings = <String, int>{};
      final undoable = <String, LocalDate>{};
      final lineId = await add(amount('peopleLine', line));
      const food = 500;
      final foodId = await add(amount('everydaySpending', food));
      final payments = <String, (int, int)>{};

      for (var i = 0; i < 4; i++) {
        final (day, euros) = (1 + random.nextInt(28), 40 + (1 << i));
        payments[await add(payment(euros, day, name: 'Payment $i'))] = (
          day,
          euros,
        );
      }

      final dates = <(String, LocalDate), int>{
        for (final MapEntry(key: id, value: (day, euros)) in payments.entries)
          for (var month = 11; month < 23; month++)
            if (LocalDate(2026 + month ~/ 12, month % 12 + 1, day)
                case final date
                when date.compareTo(LocalDate(2026, 12, 24)) >= 0)
              (id, date): euros,
      };
      // By the planned date: the day and the amount as they are now.
      final events = <(String, LocalDate), (LocalDate, int)>{};

      for (var i = 0; i < 5; i++) {
        final day = LocalDate(2027, 1 + i, 1 + random.nextInt(28));
        final euros = 21 + (1 << i);
        events[(await add(event(euros, '$day')), day)] = (day, euros);
      }

      final marks = <(String, LocalDate), String>{};
      // Skipped with a deviation, these have no mark.
      final unmarked = <(String, LocalDate)>{};
      // When the payments were paid, and which ones before their payout.
      final paidOn = <(String, LocalDate), LocalDate>{};
      final paidAhead = <(String, LocalDate)>{};
      final everyday = <(LocalDate, int)>[];
      var carried = <(String, LocalDate)>{};
      // Of this period, with its changes.
      var contributions = {...plans};
      var lineNow = line;
      var foodNow = food;
      var income = 0;
      final deposits = <(String, LocalDate, int, String)>[];
      // Of this period, in their order: the transfers before each and its
      // amount.
      final extras = <(String, Set<String>, int)>[];
      final people = <(LocalDate, int)>[];
      var balance = 1000;
      var spent = 0;
      var reserve = 0;
      var start = LocalDate(2026, 12, 24);
      var first = start;
      var next = LocalDate(2027, 1, 15);
      var isInitial = true;

      bool isBefore(LocalDate date, LocalDate? end) =>
          end == null || date.compareTo(end) < 0;
      int peopleUntil([LocalDate? end]) => people
          .where((p) => p.$1.compareTo(start) >= 0 && isBefore(p.$1, end))
          .fold(0, (sum, p) => sum + p.$2);
      int depositedTo(String pot) => deposits
          .where((d) => d.$1 == pot && d.$2.compareTo(start) >= 0)
          .fold(0, (sum, d) => sum + d.$3);
      int contributionOf(String pot) => extras
          .where((extra) => extra.$1 == pot)
          .fold(
            contributions[pot] ?? 0,
            (sum, extra) =>
                extra.$3 +
                max(
                  sum,
                  deposits
                      .where((d) => d.$1 == pot && extra.$2.contains(d.$4))
                      .fold(0, (sum, d) => sum + d.$3),
                ),
          );
      void addExtra(String pot, int euros) => extras.add((
        pot,
        {
          for (final (other, day, _, id) in deposits)
            if (other == pot && day.compareTo(start) >= 0) id,
        },
        euros,
      ));
      void setContribution(String pot, int euros) {
        contributions[pot] = euros;
        extras.removeWhere((extra) => extra.$1 == pot);
      }

      int leftOf(String pot, [LocalDate? end]) => isInitial
          ? 0
          : max(
              0,
              contributionOf(pot) -
                  deposits
                      .where(
                        (d) =>
                            d.$1 == pot &&
                            d.$2.compareTo(start) >= 0 &&
                            isBefore(d.$2, end),
                      )
                      .fold(0, (sum, d) => sum + d.$3),
            );
      List<(String, LocalDate)> openPayments(LocalDate end) => [
        for (final key in carried)
          if (marks[key] == 'carried' && dates.containsKey(key)) key,
        for (final key in dates.keys)
          if (key.$2.compareTo(first) >= 0 &&
              isBefore(key.$2, end) &&
              marks[key] == null)
            key,
      ];
      List<(String, LocalDate)> openEvents(LocalDate end) => [
        for (final MapEntry(:key, value: (day, _)) in events.entries)
          if (marks[key] == 'carried'
              ? carried.contains(key)
              : marks[key] == null &&
                    day.compareTo(first) >= 0 &&
                    isBefore(day, end))
            key,
      ];
      bool isAhead((String, LocalDate) key) => switch (paidOn[key]) {
        final day? => isBefore(day, start),
        _ => paidAhead.contains(key),
      };

      /// The payout without all that its period needs from it.
      int left() =>
          income -
          foodNow -
          lineNow -
          {...contributions.keys, bike, cushion}.fold<int>(
            0,
            (sum, pot) => sum + max(contributionOf(pot), depositedTo(pot)),
          ) -
          openEvents(next).fold<int>(0, (sum, key) => sum + events[key]!.$2) -
          openPayments(next).fold<int>(0, (sum, key) => sum + dates[key]!) -
          dates.keys
              .where(
                (key) =>
                    marks[key] == 'paid' &&
                    (carried.contains(key) ||
                        key.$2.compareTo(first) >= 0 &&
                            isBefore(key.$2, next)) &&
                    !isAhead(key),
              )
              .fold<int>(0, (sum, key) => sum + dates[key]!);
      (int, int) reserveAndLine([LocalDate? end]) {
        final all = peopleUntil(end);
        final byLine = min(all, isInitial ? 0 : lineNow);

        return (
          reserve - min(all - byLine, reserve),
          (isInitial ? 0 : lineNow) - byLine,
        );
      }

      Future<void> check(String when) async {
        final (reserveLeft, lineLeft) = reserveAndLine();
        expect(
          await canSpend(),
          balance -
              reserveLeft -
              lineLeft -
              plans.keys.fold(0, (sum, pot) => sum + leftOf(pot)) -
              openEvents(next).fold(0, (sum, key) => sum + events[key]!.$2) -
              openPayments(next).fold(0, (sum, key) => sum + dates[key]!),
          reason: '$when, seed $seed',
        );
        final view = await feed();
        final free = view.current.allocation?.free;
        expect(
          free == null ? null : _eur(free),
          isInitial ? null : left(),
          reason: 'not allocated, $when, seed $seed',
        );
        expect(_eur(view.current.balances.first.available), balance);

        for (final pot in plans.keys) {
          expect(
            _eur(view.savings.singleWhere((v) => v.itemId == pot).accumulated),
            deposits
                .where((d) => d.$1 == pot)
                .fold(openings[pot] ?? 0, (sum, d) => sum + d.$3),
          );
        }
      }

      LocalDate later(LocalDate date, int days) {
        final to = DateTime.utc(date.year, date.month, date.day + days);

        return LocalDate(to.year, to.month, to.day);
      }

      /// Changes some items of the period once.
      Future<void> changeSome() async {
        for (final key in openPayments(next)) {
          if (!chance(25)) continue;

          final euros = random.nextInt(60);
          final isSkip = chance(40);
          await deviated(key.$1, isSkip ? _skip : _set(euros), on: '${key.$2}');

          if (isSkip) {
            if (marks[key] == null) unmarked.add(key);
            marks[key] = 'skipped';
          } else {
            dates[key] = euros;
          }
        }

        for (final key in openEvents(next)) {
          if (!chance(40)) continue;

          final (day, euros) = events[key]!;

          switch (random.nextInt(3)) {
            case 0:
              await deviated(key.$1, _skip, on: '${key.$2}');
              marks[key] = 'skipped';
            case 1:
              final other = random.nextInt(80);
              await deviated(key.$1, _set(other), on: '${key.$2}');
              events[key] = (day, other);
            case _ when marks[key] == null:
              final to = later(first, random.nextInt(70));
              await deviated(key.$1, _move('$to'), on: '${key.$2}');
              events[key] = (to, euros);
          }
        }

        if (chance(20)) {
          foodNow = random.nextInt(700);
          await deviated(foodId, _set(foodNow));
        }

        if (isInitial) return;

        if (chance(20)) {
          lineNow = random.nextInt(400);
          await deviated(lineId, _set(lineNow));
        }

        for (final pot in contributions.keys) {
          if (!chance(25)) continue;

          final free = left();
          final euros = free > 0 && chance(60)
              ? 1 + random.nextInt(free)
              : null;
          await deviated(pot, euros == null ? _set(33) : _extra(euros));

          if (euros == null) {
            setContribution(pot, 33);
          } else {
            addExtra(pot, euros);
          }
        }
      }

      /// The bank also shows the transaction [id], and sometimes another one of
      /// the same amount.
      final doubles = Random(seed + 100);
      Future<void> double(String id, int euros, {bool isSame = true}) async {
        if (doubles.nextInt(2) == 0) return;

        final later = await notified(euros);
        final isMerged = isSame || doubles.nextInt(2) == 0;

        for (
          var found = await pairs();
          found.isNotEmpty;
          found = await pairs()
        ) {
          final isIt = found.single.last == id && isMerged;
          await decided(later, isIt ? 'merge' : 'different');
          if (!isIt) continue;

          // Not the same after all.
          if (isSame || doubles.nextInt(3) > 0) return;

          await send('unmerge', {'transactionId': later});
        }

        expect(isSame, isFalse);
        balance += euros;
        spent -= euros;
        everyday.add((today(), -euros));
      }

      /// An expense of its own, also when the bank has shown one like it.
      Future<String> paid(int euros) async {
        final id = await record(-euros);

        while ((await pairs()).isNotEmpty) {
          await decided(id, 'different');
        }

        return id;
      }

      Future<void> live() async {
        if (chance(60)) {
          final euros = 1 + random.nextInt(90);
          final id = await record(-euros, intent: 'everyday');
          balance -= euros;
          spent += euros;
          everyday.add((today(), euros));
          await double(id, -euros, isSame: false);
        }

        if (chance(50)) {
          final euros = 100 + random.nextInt(300);
          final id = await record(-euros);
          await rows(
            "UPDATE transactions SET assignment = '{\"type\": "
            "\"peopleUnexpected\"}' WHERE id = '$id'",
          );
          balance -= euros;
          people.add((today(), euros));
        }

        if (chance(60)) {
          final pot = chance(50) ? bike : cushion;
          final euros = 50 + random.nextInt(300);
          final id = await deposit(pot == bike ? _pot(bike) : _cushion, euros);
          balance -= euros;
          deposits.add((pot, today(), euros, id));
        }

        final recent = [
          for (final deposit in deposits)
            if (deposit.$2.compareTo(start) >= 0) deposit,
        ];

        if (recent.isNotEmpty && chance(40)) {
          final undone = recent[random.nextInt(recent.length)];
          final (pot, day, euros, id) = undone;
          deposits.remove(undone);

          if (chance(50)) {
            await send('deleteTransaction', {'transactionId': id});
            balance += euros;
          } else {
            await send('unassign', {
              'transactionId': id,
              'assignment': {
                'type': 'toSavings',
                'splits': [part(pot == bike ? _pot(bike) : _cushion, euros)],
              },
            });
            spent += euros;
            everyday.add((day, euros));
          }
        }

        for (final view in (await feed()).current.payments) {
          final key = (view.itemId, view.occurrence);
          if (view.mark != PaymentMark.unpaid || !chance(30)) continue;

          final isPaid = chance(60) || view.occurrence.compareTo(next) >= 0;
          final expense = isPaid && dates[key]! > 0 && chance(60)
              ? await paid(dates[key]!)
              : null;
          if (expense != null) {
            balance -= dates[key]!;
            paidOn[key] = today();
          }

          await send('markPayment', {
            'itemId': key.$1,
            'occurrence': '${key.$2}',
            'mark': isPaid ? 'paid' : 'skipped',
            'transactionId': ?expense,
          });
          marks[key] = isPaid ? 'paid' : 'skipped';
          if (expense != null) {
            await double(expense, -dates[key]!, isSame: false);
          }
        }

        if (chance(50)) {
          final opening = 100 + random.nextInt(900);
          final id = await add(
            goal(100000, contribution: 60),
            opening: opening,
          );
          plans[id] = 60;
          openings[id] = opening;
          undoable[id] = today();

          // The plan of a period ends before its payday, also of a late payout.
          if (today().compareTo(next) < 0) contributions[id] = 60;
        }

        await changeSome();

        if (undoable.isNotEmpty && chance(40)) {
          final id = undoable.keys.last;
          expect((await undo(id)).status, 200);

          extras.removeWhere((extra) => extra.$1 == id);

          for (final byPot in [plans, contributions, openings, undoable]) {
            byPot.remove(id);
          }
        }
      }

      for (var i = 0; i < 6; i++) {
        final expected = next;
        final isMissed = chance(25);
        final actual = isMissed
            ? expected
            : later(expected, random.nextInt(15) - 6);
        final now = later(actual, random.nextInt(4));
        final middle = later(today(), 5);

        if (middle.compareTo(actual) < 0) {
          go('$middle 08:00');
          await live();
        }

        go('$actual 09:00');
        final payout = isMissed ? 0 : 300 + random.nextInt(2400);
        var inflow = isMissed ? null : await record(payout);
        balance += payout;
        await live();

        if (now != actual) {
          go('$now 09:00');
          await live();
        }

        await check('before $expected');

        final firstOfNext = actual.compareTo(expected) < 0 ? actual : expected;
        final closing = <Json>[];
        final carriedNow = <(String, LocalDate)>{};
        final nextContributions = {...plans};

        for (final key in openPayments(firstOfNext)) {
          final kind = isInitial
              ? null
              : [
                  null,
                  'skipped',
                  'outside',
                  if (marks[key] == null) 'carried',
                ][random.nextInt(marks[key] == null ? 4 : 3)];
          if (kind != null) closing.add(mark(key.$1, '${key.$2}', kind));
          marks[key] = kind ?? 'not_marked';
          if (kind == 'carried') carriedNow.add(key);
        }

        for (final key in openEvents(firstOfNext)) {
          final kind = isInitial
              ? null
              : [null, 'skipped', 'outside', 'carried'][random.nextInt(
                  marks[key] == null ? 4 : 3,
                )];
          if (kind != null) closing.add(mark(key.$1, '${key.$2}', kind));
          if (kind == 'carried') carriedNow.add(key);
          marks[key] = kind ?? 'not_marked';
        }

        for (final pot in plans.keys) {
          final left = leftOf(pot, actual);
          final added = undoable[pot];
          final isPlanned =
              added == null ||
              added.compareTo(firstOfNext) < 0 ||
              added.compareTo(start) <= 0;
          if (left == 0 || !isPlanned || !chance(60)) continue;

          final kind = chance(70) ? 'carried' : 'skipped';
          closing.add(mark(pot, null, kind));
          if (kind == 'carried') {
            nextContributions[pot] = nextContributions[pot]! + left;
          }
        }

        final (reserveLeft, lineLeft) = reserveAndLine(actual);
        reserve = reserveLeft + lineLeft;
        (carried, contributions) = (carriedNow, nextContributions);
        extras.clear();
        (lineNow, foodNow, income) = (line, food, payout);
        (start, first) = (actual, firstOfNext);
        next = LocalDate(expected.year, expected.month + 1, 15);
        isInitial = false;
        undoable.clear();
        paidAhead.addAll([
          for (final MapEntry(:key, :value) in marks.entries)
            if (value == 'paid' && paidOn[key] == null) key,
        ]);

        final changes = <Json>[];
        // The amounts before the cuts of "no payout".
        final cutOf = <String, int>{};
        if (chance(isMissed ? 80 : 40)) {
          foodNow = 100 + random.nextInt(500);
          changes.add(change(foodId, _set(foodNow)));
          if (isMissed && foodNow < food) cutOf[foodId] = food;
        }
        if (chance(isMissed ? 60 : 30)) {
          if (isMissed) cutOf[bike] = contributions[bike]!;
          contributions[bike] = 0;
          changes.add(change(bike, _skip));
        }
        final surplus = left() > 0 && chance(50)
            ? 1 + random.nextInt(left())
            : null;
        if (surplus != null) {
          addExtra(cushion, surplus);
        }

        final String payoutId;

        if (isMissed) {
          final reply = await noPayout(
            '$expected',
            marks: closing,
            deviations: changes,
          );
          expect(reply.status, 200, reason: '${reply.json}');
          payoutId = (reply.json!['result']! as Json)['payoutId']! as String;
        } else {
          payoutId = await confirmed(
            '$expected',
            payout,
            actual: '$actual',
            transactionId: inflow,
            marks: closing,
            deviations: changes,
            surplusTo: surplus == null ? null : part(_cushion, surplus),
          );
        }
        await check('after $expected');

        // What can be cut, without what is used already.
        int usedOf(Iterable<(LocalDate, int)> all) => all
            .where((entry) => entry.$1.compareTo(start) >= 0)
            .fold(0, (sum, entry) => sum + entry.$2);
        final short = max(0, -left());
        final possible =
            max(0, foodNow - usedOf(everyday)) +
            max(0, lineNow - usedOf(people)) +
            plans.keys.fold(0, (sum, pot) => sum + leftOf(pot)) +
            openEvents(next).fold(0, (sum, key) => sum + events[key]!.$2);
        final offered = (await allocation()).cuts;
        expect(
          offered.fold<num>(0, (sum, cut) => sum + _eur(cut.from - cut.to)),
          min(short, possible),
          reason: 'cuts of $expected, seed $seed',
        );

        if (chance(isMissed ? 30 : 60)) {
          for (final AllocationCut(:item, :to) in offered) {
            await deviated(
              item.itemId,
              _set(_eur(to)),
              on: item.occurrence?.toString(),
            );
          }

          expect(await free(), short == 0 ? left() : min(0, possible - short));

          for (final AllocationCut(:item, :to) in offered) {
            final euros = to.minor ~/ 100;
            cutOf.remove(item.itemId);

            if (item.itemId == foodId) {
              foodNow = euros;
            } else if (item.itemId == lineId) {
              lineNow = euros;
            } else if (item.occurrence case final planned?) {
              final key = (item.itemId, planned);
              events[key] = (events[key]!.$1, euros);
            } else {
              setContribution(item.itemId, euros);
            }
          }

          await check('after the cuts of $expected');
        }

        void takeCutsBack() {
          foodNow = cutOf.remove(foodId) ?? foodNow;
          contributions[bike] = cutOf.remove(bike) ?? contributions[bike]!;
        }

        // What comes late, or was wrong, is of this payout only.
        final closed = await rows(
          "SELECT p::text FROM periods p WHERE status = 'closed' ORDER BY id",
        );

        if (isMissed && chance(70)) {
          final late = 300 + random.nextInt(2000);
          inflow = await record(late);
          balance += late;
          expect(await delayed(), [inflow]);
          final isPayout = chance(60);
          expect((await answer(inflow, isPayout: isPayout)).status, 200);

          if (isPayout) {
            income = late;
            takeCutsBack();
          }
        }

        if (inflow != null && income > 0 && chance(40)) {
          final other = chance(30) ? income : 300 + random.nextInt(2000);
          final right = await record(other);
          expect((await replace(payoutId, right, reason: 'x')).status, 200);
          await send('deleteTransaction', {'transactionId': inflow});
          inflow = right;
          balance += other - income;
          income = other;
        }

        if (chance(30)) {
          if (income == 0) takeCutsBack();
          income = 1 + random.nextInt(2500);
          expect((await correct(payoutId, income)).status, 200);
        }

        if (inflow != null) {
          final [[amount]] = await rows(
            "SELECT amount FROM transactions WHERE id = '$inflow'",
          );
          await double(inflow, (amount! as int) ~/ 100);
        }

        await check('after the corrections of $expected');
        expect(
          await rows(
            "SELECT p::text FROM periods p WHERE status = 'closed' ORDER BY id",
          ),
          closed,
        );

        final state = await load();
        expect(
          state.periods.fold<num>(
            0,
            (sum, p) => sum + _eur(EverydaySpending.actual(state, p)),
          ),
          spent,
        );
        expect(
          _eur(
            state.reserveEntries.fold(
              Money(0, state.currency),
              (sum, entry) => sum + entry,
            ),
          ),
          reserve,
        );
        // Each payment before the period has one mark, whatever happened.
        expect(
          {
            for (final mark in state.itemMarks)
              if (payments.containsKey(mark.item.itemId))
                (mark.item.itemId, mark.item.occurrence!),
          },
          {
            for (final key in dates.keys)
              if (!unmarked.contains(key) &&
                  (key.$2.compareTo(first) < 0 || marks[key] != null))
                key,
          },
        );
      }
    });
  }
}
