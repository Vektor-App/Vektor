import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _unknownId = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
const _period = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _payout = '5a1d9c3e-2b4f-4e6a-9c8d-7f6e5d4c3b2a';

typedef Json = Map<String, Object?>;

Json _money(int minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

Json _amount(int euros, [String currency = 'EUR']) => {
  'type': 'incomeAmount',
  'value': _money(euros * 100, currency),
};

Json _income(int usual, int cautious) => {
  'type': 'expectedIncome',
  'usual': _amount(usual),
  'cautious': _amount(cautious),
};

Json _line(String type, int euros) => {
  'type': type,
  'amount': _money(euros * 100),
};

Json _everyMonth(int day) => {'type': 'everyPeriod', 'day': day};

void main() {
  late AuthHarness server;
  late String token;

  /// An everyday account with 1000.00 and a savings account.
  late String card;
  late String savings;

  Future<Reply> settings(Json payload) =>
      server.command(token, 'updateSettings', payload);

  Future<String> createAccount(
    String type,
    int euros, {
    String role = 'primary',
    String currency = 'EUR',
  }) async {
    final reply = await server.command(token, 'createAccount', {
      'name': type,
      'type': type,
      'currencyRole': role,
      'balance': _money(euros * 100, currency),
    });
    expect(reply.status, 200);

    return (reply.json!['result']! as Json)['accountId']! as String;
  }

  /// Everything before the income. The clock is at 2026-12-24 00:00 UTC.
  Future<void> prepare() async {
    final reply = await settings({
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
    expect(reply.status, 200);
    card = await createAccount('everyday', 1000);
    savings = await createAccount('savings', 0);
  }

  Future<void> finishSetup() async =>
      expect((await settings({'setupStep': 'done'})).status, 200);

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await prepare();
  });

  Json rent(int euros, Json frequency, {String? from}) => {
    'type': 'mandatoryPayment',
    'name': 'Rent',
    'amount': _money(euros * 100),
    'frequency': frequency,
    'accountId': card,
    'from': ?from,
  };

  Json schedule(int day) => {
    'type': 'incomeSchedule',
    'day': day,
    'accountId': card,
  };

  Json goal() => {
    'type': 'goal',
    'name': 'Trip',
    'accountId': savings,
    'kind': 'asap',
    'target': _money(100000),
    'contribution': _money(10000),
  };

  Json cushion() => {
    'type': 'cushion',
    'accountId': savings,
    'size': _money(300000),
    'contribution': _money(10000),
  };

  Future<Reply> add(Json data, String from, {String? reason, String? kind}) =>
      server.command(token, 'addPlanItem', {
        'kind': kind ?? data['type'],
        'data': data,
        'effectiveFrom': from,
        'reason': ?reason,
      });

  Future<String> added(Json data, String from) async {
    final reply = await add(data, from);
    expect(reply.status, 200, reason: '${reply.json}');

    return (reply.json!['result']! as Json)['itemId']! as String;
  }

  Future<Reply> revise(
    String item,
    Json data,
    String from, {
    String? reason = 'New terms',
    String? id,
  }) => server.command(token, 'revisePlanItem', {
    'itemId': item,
    'data': data,
    'effectiveFrom': from,
    'reason': ?reason,
  }, id: id);

  Future<Reply> delete(
    String item,
    String from, {
    String? reason = 'No longer needed',
  }) => server.command(token, 'deletePlanItem', {
    'itemId': item,
    'effectiveFrom': from,
    'reason': ?reason,
  });

  Future<void> ok(Future<Reply> reply) async {
    final answer = await reply;
    expect(answer.status, 200, reason: '${answer.json}');
  }

  /// Expects that [send] is refused and changes no row.
  Future<void> refuses(
    Future<Reply> Function() send,
    String code, {
    String? field,
    String? reason,
  }) async {
    // Any request moves the last use of the session.
    await server.sync(token);
    final before = await server.dump();
    expect(
      await send(),
      isError(422, code, field == null ? isEmpty : {'field': field}),
      reason: reason ?? field,
    );
    expect(await server.dump(), before, reason: reason ?? field);
  }

  Future<SyncBatch> sync({String? of, int since = 0}) async {
    final reply = await server.sync(
      of ?? token,
      since: since,
      feedFor: '2026-12-24',
    );
    expect(reply.status, 200);

    return SyncBatch.fromJson(reply.json);
  }

  /// "Can spend" until the payout, in cents.
  Future<int> canSpend() async =>
      (await sync()).feed!.canSpend.untilPayout.minor;

  Future<String?> nextPayout() async =>
      (await sync()).feed!.canSpend.nextExpectedPayout?.toString();

  /// The versions of [item] as the replica of a new device gets them.
  Future<List<Json>> history(String item) async => [
    for (final change in (await sync()).changes)
      if (change.entity == 'plan_versions' && change.row!['item_id'] == item)
        change.row!,
  ]..sort((a, b) => (a['seq']! as int).compareTo(b['seq']! as int));

  /// Without [version] the last one that is not cancelled, as the app offers it.
  Future<Reply> undo(String item, {String? version, String? of}) async {
    final left = <Json>[];

    for (final row in await history(item)) {
      if (row['kind'] != 'undo') {
        left.add(row);
      } else {
        left.removeLast();
      }
    }

    return server.command(of ?? token, 'undoPlanVersion', {
      'itemId': item,
      'versionId': version ?? left.lastOrNull?['id'] ?? _unknownId,
    });
  }

  Future<Object?> status(String item) async =>
      (await server.rows("SELECT status FROM plan_items WHERE id = '$item'"))
          .single
          .single;

  /// The payout of [start] closes the open period and opens the next one, as
  /// ConfirmPayout will do (phase 38).
  Future<void> openNextPeriod(String start, String next) async {
    final at = server.clock.now().toIso8601String();
    await server.rows('''
      INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
        no_payout)
      SELECT id, '$_payout', '$start', '$start', 0, true FROM users
    ''');
    await server.rows('''
      UPDATE periods SET status = 'closed', end_date = '$start',
        closed_at = '$at'
    ''');
    await server.rows('''
      INSERT INTO periods (user_id, id, kind, status, start_date, payout_id,
        next_expected_date)
      SELECT id, '$_period', 'regular', 'open', '$start', '$_payout', '$next'
      FROM users
    ''');
    await server.rows('UPDATE users SET rev = rev + 1');
    server.clock.advance(const Duration(minutes: 1));
  }

  test('S-11e: new item created', () async {
    await finishSetup();
    final other = await server.token('anna', _password, deviceId: deviceB);
    final since = (await sync(of: other)).rev;
    final data = rent(300, _everyMonth(28));

    final item = await added(data, '2026-12-24');

    // On the second device, with the new number.
    final batch = await sync(of: other, since: since);
    final rows = {for (final c in batch.changes) c.entity: c.row};
    expect(rows, {
      'plan_items': {
        'id': item,
        'kind': 'mandatoryPayment',
        'status': 'active',
        'archived_at': null,
      },
      'plan_versions': {
        'id': isA<String>(),
        'item_id': item,
        'seq': 1,
        'kind': 'added',
        'effective_from': '2026-12-24',
        'reason': null,
        'data': data,
        'was': null,
        'goal_dates': null,
        'created_at': '2026-12-24T00:00:00.000Z',
      },
    });
    // 1000 - 300 of December 28.
    expect(batch.feed!.canSpend.untilPayout.toJson(), _money(70000));

    // A reason is kept, an empty one is none.
    for (final (reason, stored) in [('Moved', 'Moved'), (' ', null)]) {
      final reply = await add(data, '2026-12-24', reason: reason);
      final id = (reply.json!['result']! as Json)['itemId']! as String;
      expect((await history(id)).single['reason'], stored);
    }
  });

  test('every kind can be added, revised and undone', () async {
    final trip = await added(goal(), '2026-12-24');

    for (final data in [
      schedule(15),
      _income(2400, 1800),
      rent(300, _everyMonth(8)),
      _line('everydaySpending', 900),
      {..._line('yearlyEvent', 300), 'name': 'Holiday', 'month': '2027-12-01'}
        ..['repeats'] = true,
      _line('peopleLine', 200),
      {'type': 'reserveAccount', 'accountId': card},
      goal(),
      cushion(),
      {
        'type': 'priorities',
        'order': [
          {'type': 'payments'},
          {'type': 'goal', 'itemId': trip},
        ],
      },
    ]) {
      final item = await added(data, '2026-12-24');
      await ok(revise(item, data, '2027-01-01'));
      await ok(undo(item));
      expect(
        [
          for (final row in await history(item)) [row['kind'], row['data']],
        ],
        [
          ['added', data],
          ['changed', data],
          ['undo', data],
        ],
        reason: '${data['type']}',
      );
    }
  });

  group('the version of a goal has its dates before and after', () {
    Json asap(int contribution) => {
      ...goal(),
      'contribution': _money(contribution * 100),
    };
    Json dates(String? usual, [String? cautious]) => {
      'usual': ?usual,
      'cautious': ?cautious ?? usual,
    };
    Future<List<Object?>> goalDates(String item) async => [
      for (final row in await history(item)) row['goal_dates'],
    ];

    setUp(() async {
      await added(schedule(15), '2026-12-24');
      await finishSetup();
    });

    test('on every change, in the same transaction', () async {
      await added(_income(2000, 2000), '2026-12-24');
      final other = await added(goal(), '2026-12-24');
      // Of 1000: ten payouts from January 15.
      final trip = await added(asap(100), '2026-12-24');
      final since = (await sync()).rev;

      await ok(revise(trip, asap(250), '2026-12-24'));

      // One number for the version and its dates.
      final batch = await sync(since: since);
      expect(batch.changes.single.row, {
        ...batch.changes.single.row!,
        'kind': 'changed',
        'goal_dates': {
          'before': dates('2027-10-15'),
          'after': dates('2027-04-15'),
        },
      });

      await ok(undo(trip));
      await ok(delete(trip, '2026-12-24'));
      expect(await goalDates(trip), [
        {'after': dates('2027-10-15')},
        {'before': dates('2027-10-15'), 'after': dates('2027-04-15')},
        {'before': dates('2027-04-15'), 'after': dates('2027-10-15')},
        {'before': dates('2027-10-15')},
      ]);
      // The history of the other goal is not touched.
      expect(await goalDates(other), hasLength(1));
    });

    test('usual and cautious, not earlier than in 12 payouts', () async {
      await added(_income(2000, 50), '2026-12-24');
      await added(_line('everydaySpending', 1000), '2026-12-24');
      final trip = await added(asap(100), '2026-12-24');
      await ok(revise(trip, asap(50), '2026-12-24'));

      expect(await goalDates(trip), [
        {
          'after': {'usual': '2027-10-15'},
        },
        {
          'before': {'usual': '2027-10-15'},
          'after': <String, Object?>{},
        },
      ]);
    });

    test('a refused change leaves nothing', () async {
      await added(_income(2000, 2000), '2026-12-24');
      final trip = await added(asap(100), '2026-12-24');
      final before = await server.dump();

      await refuses(
        () => revise(trip, asap(250), '2026-12-24', reason: null),
        'reasonRequired',
      );
      expect(await server.dump(), before);
    });

    test('none without payouts and for another item', () async {
      final trip = await added(asap(100), '2026-12-24');
      final food = await added(_line('everydaySpending', 100), '2026-12-24');

      expect(await goalDates(trip), [null]);
      expect(await goalDates(food), [null]);
    });

    test('amounts too large for the forecast do not stop the plan', () async {
      await added(_income(2000, 2000), '2026-12-24');
      final trip = await added({
        ...cushion(),
        'size': _money(1000000000000000),
        'contribution': _money(1000000000000000),
      }, '2026-12-24');

      expect(await goalDates(trip), [null]);
    });
  });

  test('S-11f: change without a reason', () async {
    final item = await added(rent(300, _everyMonth(28)), '2026-12-24');
    final data = rent(350, _everyMonth(28));

    for (final reason in [null, '', ' \n']) {
      await refuses(
        () => revise(item, data, '2026-12-24', reason: reason),
        'reasonRequired',
      );
      await refuses(
        () => delete(item, '2026-12-24', reason: reason),
        'reasonRequired',
      );
    }
  });

  test('S-11a: effective date before the current period', () async {
    // AC-76: the period of the payout of January 15, today is February 17.
    final income = await added(_income(2400, 1800), '2026-12-24');
    final payment = await added(rent(300, _everyMonth(20)), '2026-12-24');
    await finishSetup();
    server.clock.advance(const Duration(days: 22));
    await openNextPeriod('2027-01-15', '2027-02-15');
    server.clock.advance(const Duration(days: 33));

    for (final from in ['2027-01-05', '2027-01-14']) {
      for (final send in [
        () => revise(income, _income(1500, 1000), from),
        () => revise(payment, rent(350, _everyMonth(20)), from),
        () => delete(payment, from),
        () => add(rent(50, _everyMonth(20)), from),
      ]) {
        await refuses(send, 'closedPeriodsNotRewritten', reason: from);
      }
    }

    // In the current period also in the past, and from its first day.
    await ok(revise(income, _income(1500, 1000), '2027-02-01'));
    expect((await history(income)).last, {
      ...(await history(income)).last,
      'effective_from': '2027-02-01',
      'reason': 'New terms',
      'was': _income(2400, 1800),
      'data': _income(1500, 1000),
    });
    // The payment of January 20: 1000 - 300, then 1000 - 350.
    expect(await canSpend(), 70000);
    await ok(revise(payment, rent(350, _everyMonth(20)), '2027-01-15'));
    expect(await canSpend(), 65000);
  });

  test('was and became stay true after planned versions and undos', () async {
    // Until the payout of January 15 there is the payment of January 8.
    await added(schedule(15), '2026-12-24');
    await finishSetup();
    Json eighth(int euros) => rent(euros, _everyMonth(8));
    final item = await added(eighth(300), '2026-12-24');
    expect(await canSpend(), 70000);

    await ok(revise(item, eighth(350), '2027-01-01'));
    expect(await canSpend(), 65000);
    await ok(revise(item, eighth(400), '2027-04-01'));
    expect(await canSpend(), 65000);
    // Made after the one of April, in force before it.
    await ok(revise(item, eighth(320), '2027-01-05'));
    expect(await canSpend(), 68000);

    final made = <List<Object?>>[
      ['added', '2026-12-24', null, eighth(300)],
      ['changed', '2027-01-01', eighth(300), eighth(350)],
      ['changed', '2027-04-01', eighth(350), eighth(400)],
      ['changed', '2027-01-05', eighth(350), eighth(320)],
    ];
    Future<List<Object?>> events() async => [
      for (final row in await history(item))
        [row['kind'], row['effective_from'], row['was'], row['data']],
    ];
    expect(await events(), made);

    // Each undo cancels the last one made that is still there.
    final undone = [
      (['undo', '2027-01-05', eighth(320), eighth(350)], 65000),
      (['undo', '2027-04-01', eighth(400), eighth(350)], 65000),
      (['undo', '2027-01-01', eighth(350), eighth(300)], 70000),
      (['undo', '2026-12-24', eighth(300), null], 100000),
    ];
    for (final (event, left) in undone) {
      await ok(undo(item));
      made.add(event);
      expect(await events(), made);
      expect(await canSpend(), left);
    }

    // Nothing is left of the item.
    expect(await status(item), 'deleted');
    await refuses(() => undo(item), 'undoUnavailable');
    await refuses(() => revise(item, eighth(1), '2027-01-01'), 'notFound');
    await refuses(() => delete(item, '2027-01-01'), 'notFound');
  });

  test('an undo is available until the next period opens', () async {
    await added(schedule(15), '2026-12-24');
    await finishSetup();
    Json twentieth(int euros) => rent(euros, _everyMonth(20));
    final item = await added(twentieth(300), '2026-12-24');
    // Planned in this period for the next one.
    await ok(revise(item, twentieth(350), '2027-01-18'));

    server.clock.advance(const Duration(days: 22));
    await openNextPeriod('2027-01-15', '2027-02-15');
    await refuses(() => undo(item), 'undoUnavailable');
    // January 20.
    expect(await canSpend(), 65000);

    await ok(revise(item, twentieth(400), '2027-01-16'));
    await ok(revise(item, twentieth(500), '2027-01-19'));
    expect(await canSpend(), 50000);
    await ok(undo(item));
    // The one of January 18 is later than that of January 16.
    expect(await canSpend(), 65000);
    await ok(undo(item));
    await refuses(() => undo(item), 'undoUnavailable');
    expect(await canSpend(), 65000);
  });

  test('a deletion is final from its date', () async {
    await added(schedule(15), '2026-12-24');
    await finishSetup();
    // December 28 and January 8.
    final item = await added(rent(300, _everyMonth(8)), '2026-12-24');
    final other = await added(rent(100, _everyMonth(28)), '2026-12-24');
    expect(await canSpend(), 60000);

    await ok(delete(item, '2027-01-05'));
    expect(await canSpend(), 90000);
    expect(await status(item), 'deleted');
    final event = (await history(item)).last;
    expect(event['kind'], 'deleted');
    expect(event['reason'], 'No longer needed');
    expect(event['was'], rent(300, _everyMonth(8)));
    expect(event['data'], isNull);

    for (final from in ['2027-01-05', '2027-06-01']) {
      await refuses(
        () => revise(item, rent(1, _everyMonth(8)), from),
        'notFound',
      );
      await refuses(() => delete(item, from), 'notFound');
    }

    // Before it the item is still in the plan: January 3 instead of 8.
    await ok(revise(item, rent(200, _everyMonth(3)), '2026-12-30'));
    expect(await canSpend(), 70000);
    await ok(undo(item));
    expect(await status(item), 'deleted');

    await ok(undo(item));
    expect(await status(item), 'active');
    expect((await history(item)).last['data'], rent(300, _everyMonth(8)));
    expect(await canSpend(), 60000);

    // A payment planned for later can be deleted before it starts.
    final planned = await added(rent(50, _everyMonth(8)), '2027-01-02');
    expect(await canSpend(), 55000);
    await ok(delete(planned, '2026-12-24'));
    expect(await canSpend(), 60000);
    expect(await status(other), 'active');
  });

  test('the cushion, the line and the reserve are not deleted', () async {
    for (final data in [
      cushion(),
      _line('peopleLine', 200),
      {'type': 'reserveAccount', 'accountId': card},
    ]) {
      final item = await added(data, '2026-12-24');
      await refuses(
        () => delete(item, '2026-12-24'),
        'itemNotDeletable',
        reason: '${data['type']}',
      );
    }
  });

  group('the payout schedule', () {
    test('the first one applies at once, a change after the next', () async {
      // AC-156 on March 3, with payments of the 10th and the 25th.
      server.clock.advance(const Duration(days: 69));
      await added(rent(300, _everyMonth(10)), '2027-03-03');
      await added(rent(100, _everyMonth(25)), '2027-03-03');
      await finishSetup();
      // Without a schedule those of the month ahead.
      expect(await nextPayout(), isNull);
      expect(await canSpend(), 60000);
      final since = (await sync()).rev;

      final item = await added(schedule(20), '2027-03-03');

      final batch = await sync(since: since);
      final view = batch.feed!.canSpend;
      expect('${view.nextExpectedPayout}', '2027-03-20');
      expect(view.untilPayout.toJson(), _money(70000));
      // 700.00 for 17 days.
      expect(view.perDay(LocalDate(2027, 3, 3))!.toJson(), _money(4117));
      expect(
        batch.changes.singleWhere((c) => c.entity == 'periods').row,
        containsPair('next_expected_date', '2027-03-20'),
      );

      await ok(revise(item, schedule(15), '2027-03-03'));
      expect(await nextPayout(), '2027-03-20');
      await ok(undo(item));
      expect(await nextPayout(), '2027-03-20');

      // Without the only schedule there is no payout, a new one is the first.
      await ok(undo(item));
      expect(await nextPayout(), isNull);
      expect(await canSpend(), 60000);
      await added(schedule(5), '2027-03-03');
      expect(await nextPayout(), '2027-03-05');
      expect(await canSpend(), 100000);
    });

    test('S-4c a new day works from the payout after the next', () async {
      // AC-156 on March 3.
      server.clock.advance(const Duration(days: 69));
      await finishSetup();
      await added(_income(2400, 1800), '2027-03-03');
      Future<List<String>> payouts() async => [
        for (final payout in (await sync()).feed!.payouts.take(3))
          '${payout.expectedDate}',
      ];
      expect(await payouts(), isEmpty);

      // The first schedule applies at once.
      final item = await added(schedule(15), '2027-03-03');
      expect(await payouts(), ['2027-03-15', '2027-04-15', '2027-05-15']);

      await ok(revise(item, schedule(20), '2027-03-03'));
      expect(await payouts(), ['2027-03-15', '2027-04-20', '2027-05-20']);
    });

    test('a deleted one leaves the next payout', () async {
      await finishSetup();
      final first = await added(schedule(15), '2026-12-24');
      await ok(delete(first, '2026-12-28'));
      expect(await nextPayout(), '2027-01-15');

      await refuses(
        () => add(schedule(20), '2026-12-27'),
        'invalidPayload',
        field: 'payload.kind',
      );
      final second = await added(schedule(20), '2026-12-28');
      expect(await nextPayout(), '2027-01-15');

      // There would be two schedules.
      await refuses(() => undo(first), 'undoUnavailable');
      await ok(undo(second));
      expect(await nextPayout(), '2027-01-15');
      await ok(undo(first));
      expect(await status(first), 'active');
    });

    test('in the setup it waits for its end', () async {
      final item = await added(schedule(20), '2026-01-01');
      await ok(revise(item, schedule(15), '2026-02-01'));
      expect(await nextPayout(), isNull);
      await finishSetup();
      expect(await nextPayout(), '2027-01-15');

      await ok(undo(item));
      expect(await nextPayout(), '2027-01-15');
      // Only a schedule moves it.
      await ok(undo(await added(rent(300, _everyMonth(28)), '2026-12-24')));
      expect(await nextPayout(), '2027-01-15');
      await ok(undo(item));
      expect(await nextPayout(), isNull);
    });

    test('a planned one starts with its date', () async {
      await finishSetup();
      final item = await added(schedule(10), '2027-01-12');
      expect(await nextPayout(), '2027-02-10');
      await ok(undo(item));
      expect(await nextPayout(), isNull);
    });

    test('a change of a planned one moves it until the start', () async {
      await finishSetup();
      final item = await added(schedule(10), '2027-01-12');
      expect(await nextPayout(), '2027-02-10');
      await ok(revise(item, schedule(10), '2026-12-24'));
      expect(await nextPayout(), '2027-01-10');
      await ok(undo(item));
      expect(await nextPayout(), '2027-02-10');

      await ok(revise(item, schedule(20), '2027-01-12'));
      expect(await nextPayout(), '2027-01-20');

      // On the day of the start.
      server.clock.advance(const Duration(days: 19));
      await ok(revise(item, schedule(25), '2027-01-12'));
      expect(await nextPayout(), '2027-01-20');
      await ok(undo(item));
      expect(await nextPayout(), '2027-01-20');
    });

    test('a change of a planned one leaves that of a started one', () async {
      await finishSetup();
      final first = await added(schedule(15), '2026-12-24');
      await ok(delete(first, '2026-12-28'));
      final second = await added(schedule(20), '2026-12-28');
      await ok(revise(second, schedule(5), '2026-12-28'));
      expect(await nextPayout(), '2027-01-15');
      await ok(undo(second));
      expect(await nextPayout(), '2027-01-15');
    });

    test('a started one keeps the payout of an undone change', () async {
      final first = await added(schedule(20), '2026-12-24');
      await ok(revise(first, schedule(15), '2026-12-24'));
      await finishSetup();
      await ok(undo(first));
      await ok(delete(first, '2026-12-28'));

      final second = await added(schedule(5), '2026-12-28');
      expect(await nextPayout(), '2027-01-15');
      await ok(undo(second));
      expect(await nextPayout(), '2027-01-15');
    });

    test('a payment does not keep the payout of an undone one', () async {
      await added(rent(300, _everyMonth(28)), '2026-12-24');
      final first = await added(schedule(25), '2026-12-24');
      await ok(revise(first, schedule(28), '2026-12-24'));
      await finishSetup();
      expect(await nextPayout(), '2026-12-28');

      await ok(undo(first));
      await ok(undo(first));
      expect(await nextPayout(), isNull);
      await added(schedule(5), '2026-12-24');
      expect(await nextPayout(), '2027-01-05');
    });

    test('of two planned ones only the first counts', () async {
      await finishSetup();
      final first = await added(schedule(10), '2027-01-05');
      await ok(delete(first, '2027-01-20'));
      await added(schedule(10), '2027-01-20');
      expect(await nextPayout(), '2027-01-10');

      await ok(revise(first, schedule(15), '2027-01-05'));
      expect(await nextPayout(), '2027-01-15');
    });

    test('a planned one is known at the end of the setup', () async {
      await added(schedule(10), '2027-01-12');
      await finishSetup();
      expect(await nextPayout(), '2027-02-10');
    });

    test('a payout after the deletion does not count', () async {
      final first = await added(schedule(15), '2026-12-24');
      await ok(delete(first, '2026-12-28'));
      final second = await added(schedule(20), '2026-12-28');
      await finishSetup();
      expect(await nextPayout(), '2027-01-20');

      // It was the payout of the second one.
      await ok(undo(second));
      expect(await nextPayout(), isNull);
    });

    test('a payout on the day of the deletion does not count', () async {
      final item = await added(schedule(28), '2026-12-24');
      await ok(delete(item, '2026-12-28'));
      await finishSetup();
      expect(await nextPayout(), isNull);
    });

    test('one deleted before its start has no payout', () async {
      await finishSetup();
      // On the day of the start it is not in force for a day either.
      for (final date in ['2027-01-05', '2027-01-12']) {
        final item = await added(schedule(10), '2027-01-12');
        expect(await nextPayout(), '2027-02-10');
        await ok(delete(item, date));
        expect(await nextPayout(), isNull, reason: date);
        await ok(undo(item));
        expect(await nextPayout(), '2027-02-10', reason: date);
        await ok(delete(item, date));
      }

      await added(schedule(20), '2026-12-24');
      expect(await nextPayout(), '2027-01-20');
    });

    test('one deleted before its start gives way to the next', () async {
      await finishSetup();
      final first = await added(schedule(10), '2027-01-05');
      await ok(delete(first, '2027-01-20'));
      await added(schedule(25), '2027-01-20');
      expect(await nextPayout(), '2027-01-10');

      await ok(delete(first, '2027-01-05'));
      expect(await nextPayout(), '2027-01-25');
    });

    test('one deleted before its start leaves that of another', () async {
      await finishSetup();
      final first = await added(schedule(15), '2026-12-24');
      await ok(revise(first, schedule(17), '2026-12-24'));
      await ok(delete(first, '2026-12-28'));
      final second = await added(schedule(20), '2027-01-12');
      await ok(delete(second, '2027-01-05'));
      expect(await nextPayout(), '2027-01-15');
    });

    test('today is that of the user', () async {
      // Already the 24th in UTC, still the 23rd in New York.
      await settings({'timeZone': 'America/New_York'});
      await finishSetup();
      await added(schedule(23), '2026-12-23');
      expect(await nextPayout(), '2026-12-23');
    });
  });

  group('a new day of a payment (D-20)', () {
    // Until the payout of January 15.
    setUp(() async {
      await added(schedule(15), '2026-12-24');
      await finishSetup();
    });

    test('keeps one payment a month', () async {
      final item = await added(rent(300, _everyMonth(28)), '2026-12-24');
      // December 28.
      expect(await canSpend(), 70000);

      // December 28 for 300 and January 5 for 400.
      await ok(revise(item, rent(400, _everyMonth(5)), '2027-01-01'));
      expect(await canSpend(), 30000);
      await ok(undo(item));

      // The 5th of December is over: December 28 and January 5, 400 each.
      await ok(revise(item, rent(400, _everyMonth(5)), '2026-12-25'));
      expect(await canSpend(), 20000);
    });

    test('keeps the cycle of every N periods', () async {
      Json every(int periods, int day, int euros) => rent(euros, {
        'type': 'everyNPeriods',
        'periods': periods,
        'day': day,
      }, from: '2026-12-20');
      // December 28, March 28, …
      final item = await added(every(3, 28, 300), '2026-12-24');
      expect(await canSpend(), 70000);

      // Then March 5: nothing in January.
      await ok(revise(item, every(3, 5, 400), '2027-01-01'));
      expect(await canSpend(), 70000);
      await ok(undo(item));

      // Another N is a new cycle, from January 5.
      await ok(revise(item, every(2, 5, 400), '2027-01-01'));
      expect(await canSpend(), 30000);
    });
  });

  test('ids that the user cannot use are refused', () async {
    final data = rent(300, _everyMonth(28));
    final own = (token, card, savings);
    await server.createUser('boris', _password);
    token = await server.token('boris', _password);
    await prepare();
    final foreignCard = card;
    final foreignItem = await added(rent(1, _everyMonth(1)), '2026-12-24');
    final foreignGoal = await added(goal(), '2026-12-24');
    (token, card, savings) = own;

    final item = await added(data, '2026-12-24');
    final archived = await added(data, '2026-12-24');
    await server.rows(
      "UPDATE plan_items SET status = 'archived', archived_at = now() "
      "WHERE id = '$archived'",
    );
    await server.rows('''
      INSERT INTO accounts (user_id, id, name, type, currency_role, status)
      SELECT id, '$_unknownId', 'Old', 'everyday', 'primary', 'archived'
      FROM users WHERE login = 'anna'
    ''');

    for (final id in [foreignItem, archived, _unknownId]) {
      await refuses(() => revise(id, data, '2026-12-24'), 'notFound');
      await refuses(() => delete(id, '2026-12-24'), 'notFound');
      await refuses(() => undo(id), 'notFound');
    }

    for (final id in [foreignCard, _unknownId]) {
      final other = {...data, 'accountId': id};
      await refuses(() => add(other, '2026-12-24'), 'notFound');
      await refuses(() => revise(item, other, '2026-12-24'), 'notFound');
    }

    final deleted = await added(goal(), '2026-12-24');
    await ok(delete(deleted, '2027-06-01'));

    // A payment is no goal.
    for (final id in [foreignGoal, item, deleted, _unknownId]) {
      await refuses(
        () => add({
          'type': 'priorities',
          'order': [
            {'type': 'goal', 'itemId': id},
          ],
        }, '2026-12-24'),
        'notFound',
      );
    }
  });

  test('wrong data is refused', () async {
    await settings({
      'modules': ['secondCurrency'],
      'secondCurrency': 'USD',
    });
    final dollars = await createAccount(
      'everyday',
      1,
      role: 'second',
      currency: 'USD',
    );
    final data = rent(300, _everyMonth(28));
    final item = await added(data, '2026-12-24');
    final usd = _money(100, 'USD');
    final event = {
      ..._line('yearlyEvent', 300),
      'name': 'Holiday',
      'date': '2027-07-15',
      'repeats': false,
    };

    // Amounts in another currency and accounts of another type.
    for (final (data, field) in <(Json, String)>[
      ({..._income(2, 1), 'usual': _amount(2, 'USD')}, 'cautious'),
      (
        {
          'type': 'expectedIncome',
          'usual': _amount(2, 'USD'),
          'cautious': _amount(1, 'USD'),
        },
        'usual',
      ),
      ({...data, 'amount': usd}, 'amount'),
      ({..._line('everydaySpending', 1), 'amount': usd}, 'amount'),
      ({..._line('peopleLine', 1), 'amount': usd}, 'amount'),
      ({...event, 'amount': usd}, 'amount'),
      ({...goal(), 'target': usd}, 'target'),
      ({...goal(), 'contribution': usd}, 'contribution'),
      ({...cushion(), 'size': usd}, 'size'),
      ({...cushion(), 'contribution': usd}, 'contribution'),
      ({...goal(), 'accountId': card}, 'accountId'),
      ({...cushion(), 'accountId': card}, 'accountId'),
      ({'type': 'reserveAccount', 'accountId': savings}, 'accountId'),
      ({...data, 'name': 'a' * 201}, 'name'),
      ({...data, 'amount': _money(maxAmountMinor + 1)}, 'amount.minor'),
      ({...data, 'amount': _money(-1)}, 'amount'),
      ({...data, 'frequency': _everyMonth(32)}, 'frequency.day'),
      ({...data, 'x': 1}, 'x'),
    ]) {
      await refuses(
        () => add(data, '2026-12-24'),
        'invalidPayload',
        field: 'payload.data.$field',
        reason: '${data['type']} $field',
      );
    }
    await refuses(
      () => revise(item, {...data, 'amount': usd}, '2026-12-24'),
      'invalidPayload',
      field: 'payload.data.amount',
    );
    await refuses(
      () => add({...data, 'accountId': dollars}, '2026-12-24'),
      'notFound',
    );

    // AC-6.
    await refuses(
      () => add(_income(2400, 2500), '2026-12-24'),
      'cautiousAboveUsual',
    );

    await refuses(
      () => revise(item, event, '2026-12-24'),
      'invalidPayload',
      field: 'payload.data.type',
    );
    await refuses(
      () => add(data, '2026-12-24', kind: 'goal'),
      'invalidPayload',
      field: 'payload.kind',
    );
    await refuses(
      () => revise(item, data, '2026-12-24', reason: 'a' * 1001),
      'invalidPayload',
      field: 'payload.reason',
    );
    await refuses(
      () => revise(item, data, '2026-12-32'),
      'invalidPayload',
      field: 'payload.effectiveFrom',
    );

    await ok(
      revise(
        item,
        {...data, 'name': 'a' * 200, 'amount': _money(maxAmountMinor)},
        '2026-12-24',
        reason: 'a' * 1000,
      ),
    );
  });

  test('two items of one kind are never in force on one day', () async {
    for (final data in [
      schedule(15),
      _income(2400, 1800),
      _line('everydaySpending', 900),
      {'type': 'priorities', 'order': <Object?>[]},
    ]) {
      final reason = '${data['type']}';
      final first = await added(data, '2026-12-24');
      await ok(delete(first, '2026-12-28'));
      final second = await added(data, '2026-12-28');

      // The first one is in force until the 28th.
      for (final from in ['2026-12-24', '2026-12-27']) {
        await refuses(
          () => revise(second, data, from),
          'invalidPayload',
          field: 'payload.effectiveFrom',
          reason: reason,
        );
      }
      await ok(revise(second, data, '2026-12-28'));
      await ok(revise(first, data, '2026-12-27'));

      // Neither undo brings a day with both.
      await ok(undo(first));
      await refuses(() => undo(first), 'undoUnavailable', reason: reason);
      await ok(undo(second));
      await ok(undo(second));
      await ok(undo(first));
      await ok(undo(first));
    }
  });

  test('an undone deletion may leave an earlier one', () async {
    final first = await added(schedule(15), '2026-12-24');
    await ok(delete(first, '2027-01-20'));
    final second = await added(schedule(20), '2027-01-20');
    await ok(delete(first, '2027-01-05'));

    // Until January 20 again, when the second one starts.
    await ok(undo(first));
    await ok(delete(first, '2027-01-05'));
    await ok(revise(second, schedule(20), '2027-01-05'));
    await refuses(() => undo(first), 'undoUnavailable');
  });

  test('a user has one of the items that are not a list', () async {
    for (final data in [
      schedule(15),
      _income(2400, 1800),
      _line('everydaySpending', 900),
      _line('peopleLine', 200),
      {'type': 'reserveAccount', 'accountId': card},
      cushion(),
      {'type': 'priorities', 'order': <Object?>[]},
    ]) {
      final item = await added(data, '2027-01-01');
      // Whichever starts first.
      for (final from in ['2026-12-24', '2027-02-01']) {
        await refuses(
          () => add(data, from),
          'invalidPayload',
          field: 'payload.kind',
          reason: '${data['type']}',
        );
      }
      await ok(undo(item));
      await added(data, '2026-12-24');
    }
  });

  test('nothing is planned before the currency and the time zone', () async {
    await server.createUser('boris', _password);
    token = await server.token('boris', _password);
    await settings({'primaryCurrency': 'EUR'});

    await refuses(
      () => add(_income(2400, 1800), '2026-12-24'),
      'invalidPayload',
      field: 'payload.data',
    );
    await refuses(() => undo(_unknownId), 'notFound');
  });

  test('a plan fixes the primary currency', () async {
    await server.createUser('boris', _password);
    token = await server.token('boris', _password);
    await settings({'primaryCurrency': 'EUR', 'timeZone': 'Europe/Berlin'});
    await added(_line('everydaySpending', 900), '2026-12-24');

    await refuses(
      () => settings({'primaryCurrency': 'JPY'}),
      'invalidPayload',
      field: 'payload.primaryCurrency',
    );
    expect((await settings({'primaryCurrency': 'EUR'})).status, 200);
  });

  group('an account of the plan', () {
    late String cash;
    late String pot;

    setUp(() async {
      await added(schedule(15), '2026-12-24');
      await finishSetup();
      cash = await createAccount('everyday', 0);
      pot = await createAccount('savings', 0);
    });

    Future<Reply> deleteAccount(String id) =>
        server.command(token, 'deleteAccount', {'accountId': id});

    /// Expects that [account] is not deleted because of [items].
    Future<void> isTied(String account, String code, List<String> items) async {
      await server.sync(token);
      final before = await server.dump();
      expect(
        await deleteAccount(account),
        isError(422, code, {'list': unorderedEquals(items)}),
      );
      expect(await server.dump(), before);
    }

    Json rentFrom(String account) => {
      ...rent(300, _everyMonth(28)),
      'accountId': account,
    };

    test('is not deleted, the refusal lists the items', () async {
      final first = await added(rentFrom(cash), '2026-12-24');
      final second = await added(rentFrom(cash), '2026-12-24');
      // Of another account.
      final other = await added(rentFrom(card), '2026-12-24');
      await isTied(cash, 'accountInUse', [first, second]);
      await ok(delete(first, '2026-12-24'));
      await ok(delete(second, '2026-12-24'));

      final trip = await added({...goal(), 'accountId': pot}, '2026-12-24');
      final safety = await added({
        ...cushion(),
        'accountId': pot,
      }, '2026-12-24');
      await isTied(pot, 'accountHasSavings', [trip, safety]);

      // The savings come first.
      final reserve = await added({
        'type': 'reserveAccount',
        'accountId': cash,
      }, '2026-12-24');
      final third = await added(rentFrom(cash), '2026-12-24');
      await isTied(cash, 'accountHasSavings', [reserve]);
      await ok(undo(reserve));
      await isTied(cash, 'accountInUse', [third]);
      await ok(undo(third));
      await ok(deleteAccount(cash));

      expect(await status(other), 'active');
    });

    test('of the payout schedule is not deleted', () async {
      final [[id]] = await server.rows(
        "SELECT id::text FROM plan_items WHERE kind = 'incomeSchedule'",
      );
      await isTied(card, 'accountInUse', [id! as String]);
    });

    test('counts what is planned for later, not what is over', () async {
      final planned = await added(rentFrom(card), '2026-12-24');
      await ok(revise(planned, rentFrom(cash), '2027-06-01'));
      await isTied(cash, 'accountInUse', [planned]);
      await ok(undo(planned));

      // On another account from January 20. The payout of January 15 makes this
      // final.
      final moved = await added(rentFrom(cash), '2026-12-24');
      await ok(revise(moved, rentFrom(card), '2027-01-20'));
      server.clock.advance(const Duration(days: 22));
      await openNextPeriod('2027-01-15', '2027-02-15');
      await isTied(cash, 'accountInUse', [moved]);
      server.clock.advance(const Duration(days: 4));
      await isTied(cash, 'accountInUse', [moved]);
      server.clock.advance(const Duration(days: 1));
      await ok(deleteAccount(cash));
    });

    test('is free once the payment is moved to another one', () async {
      final item = await added(rentFrom(cash), '2026-12-24');
      await isTied(cash, 'accountInUse', [item]);
      await ok(revise(item, rentFrom(card), '2026-12-24'));
      await ok(deleteAccount(cash));
    });

    test('a restored version needs its account', () async {
      final item = await added(rentFrom(cash), '2026-12-24');
      await ok(revise(item, rentFrom(card), '2026-12-24'));
      await ok(revise(item, rent(350, _everyMonth(28)), '2026-12-24'));
      await ok(deleteAccount(cash));

      // Back to 300 on the card, but not to the deleted account.
      await ok(undo(item));
      expect(await canSpend(), 70000);
      await refuses(() => undo(item), 'undoUnavailable');
      expect(await canSpend(), 70000);
    });

    test('an undone deletion needs the accounts planned after it', () async {
      final item = await added(rentFrom(card), '2026-12-24');
      await ok(revise(item, rentFrom(cash), '2027-06-01'));
      await ok(delete(item, '2027-03-01'));
      await ok(deleteAccount(cash));

      await refuses(() => undo(item), 'undoUnavailable');
    });

    test('does not count deleted and archived items', () async {
      final payment = await added(rentFrom(cash), '2026-12-24');
      await ok(delete(payment, '2026-12-25'));
      // Tomorrow, still in the plan today.
      await isTied(cash, 'accountInUse', [payment]);
      await ok(undo(payment));
      await ok(delete(payment, '2026-12-24'));
      await ok(deleteAccount(cash));

      // The deleted account cannot come back with the payment.
      await refuses(() => undo(payment), 'undoUnavailable');

      final trip = await added({...goal(), 'accountId': pot}, '2026-12-24');
      await server.rows(
        "UPDATE plan_items SET status = 'archived', archived_at = now() "
        "WHERE id = '$trip'",
      );
      await ok(deleteAccount(pot));
    });
  });

  test('a repeated command makes one version', () async {
    final item = await added(rent(300, _everyMonth(28)), '2026-12-24');
    Future<Reply> send() =>
        revise(item, rent(350, _everyMonth(28)), '2026-12-24', id: _unknownId);

    final first = await send();
    expect(first.status, 200);
    final before = await server.dump();
    expect((await send()).json, first.json);
    expect(await server.dump(), before);
    expect(await history(item), hasLength(2));
  });

  test('two devices change an item one after another', () async {
    await finishSetup();
    final item = await added(rent(300, _everyMonth(28)), '2026-12-24');

    Future<List<int>> both(
      Future<Reply> Function() first,
      Future<Reply> Function() second,
    ) async => [
      for (final reply in await Future.wait([first(), second()])) reply.status,
    ];

    expect(
      await both(
        () => revise(item, rent(350, _everyMonth(28)), '2026-12-24'),
        () => revise(item, rent(400, _everyMonth(28)), '2026-12-24'),
      ),
      [200, 200],
    );
    final rows = await history(item);
    expect([for (final row in rows) row['seq']], [1, 2, 3]);
    // Each knows what it has replaced.
    expect(rows[2]['was'], rows[1]['data']);

    // The second deletion finds nothing.
    expect(
      await both(
        () => delete(item, '2026-12-24'),
        () => delete(item, '2026-12-24'),
      ),
      unorderedEquals([200, 422]),
    );
    expect(await canSpend(), 100000);
  });

  test('two devices undo the same version', () async {
    await finishSetup();
    final other = await server.token('anna', _password, deviceId: deviceB);
    final item = await added(rent(300, _everyMonth(28)), '2026-12-24');
    await ok(revise(item, rent(350, _everyMonth(28)), '2026-12-24'));
    final since = (await sync(of: other)).rev;
    await ok(revise(item, rent(400, _everyMonth(28)), '2026-12-24'));

    // The second device knows the version from its replica.
    final last = (await sync(
      of: other,
      since: since,
    )).changes.singleWhere((change) => change.entity == 'plan_versions').row!;
    expect(last['data'], rent(400, _everyMonth(28)));
    final version = last['id']! as String;
    final replies = await Future.wait([
      undo(item, version: version),
      undo(item, version: version, of: other),
    ]);

    expect(replies.where((reply) => reply.status == 200), hasLength(1));
    expect(
      replies.singleWhere((reply) => reply.status != 200),
      isError(422, 'undoUnavailable', isEmpty),
    );
    expect(await canSpend(), 65000);
    expect(await history(item), hasLength(4));
  });

  test('only the last version left is undone', () async {
    await finishSetup();
    final item = await added(rent(300, _everyMonth(28)), '2026-12-24');
    final another = await added(rent(10, _everyMonth(28)), '2026-12-24');
    await ok(revise(item, rent(350, _everyMonth(28)), '2026-12-24'));
    await ok(revise(item, rent(400, _everyMonth(28)), '2026-12-24'));
    final [first, second, third] = [
      for (final row in await history(item)) row['id']! as String,
    ];
    final foreign = (await history(another)).single['id']! as String;

    for (final version in [first, second, foreign, _unknownId]) {
      await refuses(() => undo(item, version: version), 'undoUnavailable');
    }

    await ok(undo(item, version: third));
    final event = (await history(item)).last['id']! as String;

    for (final version in [first, third, event]) {
      await refuses(() => undo(item, version: version), 'undoUnavailable');
    }

    // 1000 - 350 - 10, then 1000 - 300 - 10.
    expect(await canSpend(), 64000);
    await ok(undo(item, version: second));
    expect(await canSpend(), 69000);
  });

  test('the last year of the calendar does not break the feed', () async {
    await finishSetup();
    final data = rent(300, _everyMonth(28));
    await refuses(
      () => add(data, '9999-01-01'),
      'invalidPayload',
      field: 'payload.effectiveFrom',
    );
    await refuses(
      () => add({
        ...data,
        'frequency': {'type': 'everyNPeriods', 'periods': 2, 'day': 1},
        'from': '9999-12-31',
      }, '2026-12-24'),
      'invalidPayload',
      field: 'payload.data.from',
    );
    await added(schedule(1), '9998-12-31');
    expect(await nextPayout(), '9999-01-01');
  });
}
