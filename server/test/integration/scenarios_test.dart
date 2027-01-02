import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/limits.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _nobody = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';
const _from = '2027-02-01';

typedef Json = Map<String, Object?>;

Json _money(int euros, [String currency = 'EUR']) => {
  'minor': euros * 100,
  'currency': currency,
};

Json _income(int euros) => {
  for (final kind in ['usual', 'cautious'])
    kind: {'type': 'incomeAmount', 'value': _money(euros)},
};

Json _incomeChange(int euros, {String from = _from}) => {
  'from': from,
  'type': 'incomeChange',
  ..._income(euros),
};

Json _expense(String repeat, {String from = _from}) => {
  'from': from,
  'type': 'extraExpense',
  'name': 'Course',
  'amount': _money(100),
  'repeat': repeat,
};

Json _contribution(Json target, int euros) => {
  'from': _from,
  'type': 'contributionChange',
  'target': target,
  'amount': _money(euros),
};

Json _amountOf(String itemId, int euros, {String from = _from}) => {
  'from': from,
  'type': 'planAmountChange',
  'itemId': itemId,
  'amount': _money(euros),
};

/// On December 24 there are 1000 on the card, payouts of 2000 on the 15th and a
/// plan of every kind. The period began on that day.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String savings;
  late String income;
  late String everyday;
  late String rent;
  late String tax;
  late String trip;
  late String cushion;

  Future<Reply> command(String type, Json payload) =>
      server.command(token, type, payload);

  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  Future<String> account(String type, int euros) async =>
      (await send('createAccount', {
            'name': type,
            'type': type,
            'currencyRole': 'primary',
            'balance': _money(euros),
          }))['accountId']!
          as String;

  Future<String> add(Json data) async =>
      (await send('addPlanItem', {
            'kind': data['type'],
            'data': data,
            'effectiveFrom': '2026-12-24',
          }))['itemId']!
          as String;

  Future<void> delete(String itemId) => send('deletePlanItem', {
    'itemId': itemId,
    'effectiveFrom': '2026-12-24',
    'reason': 'Moved out',
  });

  Future<String> save(List<Json> changes, {String name = 'What if'}) async =>
      (await send('saveScenario', {
            'name': name,
            'changes': changes,
          }))['scenarioId']!
          as String;

  Future<void> toggle(String id, {required bool enabled}) =>
      send('toggleScenario', {'id': id, 'enabled': enabled});

  Future<Reply> apply(String id, [String reason = 'New contract']) =>
      command('applyScenario', {'id': id, 'reason': reason});

  Future<void> applied(String id) async {
    final reply = await apply(id);
    expect(reply.status, 200, reason: '${reply.json}');
  }

  Future<void> turn({required bool isOn}) => send('updateSettings', {
    'module': {'name': 'scenarios', 'isOn': isOn},
  });

  Future<FeedView> feed() async =>
      SyncBatch.fromJson((await server.sync(token, feedFor: '2026-12-24')).json)
          .feed!;

  Future<List<Json>> rowsOf(String entity) async => [
    for (final change in SyncBatch.fromJson(
      (await server.sync(token)).json,
    ).changes)
      if (change.entity == entity) ?change.row,
  ];

  /// What "apply" has added to the plan, by the order of the commands.
  Future<List<Json>> versions() async => [
    for (final row in await rowsOf('plan_versions'))
      if (row['reason'] == 'New contract') row,
  ];

  Future<void> refused(
    Future<Reply> Function() send,
    String code, [
    Object params = isEmpty,
  ]) async {
    // Any request moves the last use of the session.
    await server.sync(token);
    final before = await server.dump();
    expect(await send(), isError(422, code, params));
    expect(await server.dump() == before, isTrue, reason: code);
  }

  /// The numbers of the forecast, for the feed and for a layer.
  List<Object?> forecast(FeedView feed) => [
    for (final payout in feed.payouts) payout.freeBalance.toJson(),
    for (final SavingsView(:target, :forecast) in feed.savings)
      {'target': target.toJson(), ...forecast!.toJson()},
  ];

  List<Object?> shown(ScenarioLayer layer) => [
    for (final payout in layer.payouts) payout.freeBalance.toJson(),
    for (final dates in layer.goalDates) dates.toJson(),
  ];

  setUp(() async {
    server = await AuthHarness.start();
    server.clock.advance(const Duration(hours: 12));
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'modules': ['scenarios'],
    });
    card = await account('everyday', 1000);
    savings = await account('savings', 0);
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
    income = await add({'type': 'expectedIncome', ..._income(2000)});
    everyday = await add({'type': 'everydaySpending', 'amount': _money(300)});
    rent = await add({
      'type': 'mandatoryPayment',
      'name': 'Rent',
      'amount': _money(200),
      'frequency': {'type': 'everyPeriod', 'day': 8},
      'accountId': card,
    });
    tax = await add({
      'type': 'yearlyEvent',
      'name': 'Tax',
      'date': '2027-02-20',
      'amount': _money(400),
      'repeats': true,
    });
    trip = await add({
      'type': 'goal',
      'name': 'Trip',
      'accountId': savings,
      'kind': 'asap',
      'target': _money(300),
      'contribution': _money(50),
    });
    cushion = await add({
      'type': 'cushion',
      'accountId': savings,
      'size': _money(1000),
      'contribution': _money(50),
    });
    await send('updateSettings', {'setupStep': 'done'});
  });

  group('S-20a: AC-108', () {
    test('a change of a deleted payment is left out', () async {
      final id = await save([_amountOf(rent, 500), _incomeChange(1500)]);
      await delete(rent);
      await toggle(id, enabled: true);

      final layer = (await feed()).layers.single;
      expect(layer.notApplicable, [0]);

      await applied(id);

      expect((await versions()).map((row) => row['item_id']), [income]);
      final after = await feed();
      expect(after.layers, isEmpty);
      expect(forecast(after), shown(layer));
      expect(await rowsOf('scenarios'), [
        allOf(
          containsPair('id', id),
          containsPair('enabled', false),
          containsPair('changes', hasLength(2)),
        ),
      ]);
    });

    test('a change on an account that is in the archive is left out', () async {
      final old = await account('everyday', 0);
      Json rentOn(String accountId) => {
        'type': 'mandatoryPayment',
        'name': 'Garage',
        'amount': _money(100),
        'frequency': {'type': 'everyPeriod', 'day': 8},
        'accountId': accountId,
      };
      final garage = await add(rentOn(old));
      server.clock.advance(const Duration(days: 2));
      await send('revisePlanItem', {
        'itemId': garage,
        'data': rentOn(card),
        'effectiveFrom': '2026-12-26',
        'reason': 'Another card',
      });
      await send('archiveAccount', {
        'accountId': old,
        'balanceConfirmed': true,
      });

      final id = await save([
        _amountOf(garage, 500, from: '2026-12-25'),
        _incomeChange(1500),
      ]);
      await toggle(id, enabled: true);

      final layer = (await feed()).layers.single;
      await applied(id);

      expect(layer.notApplicable, [0]);
      expect((await versions()).map((row) => row['item_id']), [income]);
      expect(forecast(await feed()), shown(layer));
    });

    test('a change before the current period is refused', () async {
      final id = await save([
        _incomeChange(1500),
        _amountOf(rent, 500, from: '2026-12-23'),
      ]);
      await toggle(id, enabled: true);
      expect((await feed()).layers.single.notApplicable, isEmpty);

      await refused(() => apply(id), 'closedPeriodsNotRewritten');
      expect((await rowsOf('scenarios')).single['enabled'], isTrue);

      // Also of an item that starts only later.
      final move = await send('addPlanItem', {
        'kind': 'yearlyEvent',
        'data': {
          'type': 'yearlyEvent',
          'name': 'Move',
          'date': '2027-04-20',
          'amount': _money(1),
          'repeats': false,
        },
        'effectiveFrom': '2027-04-01',
      });
      final later = await save([
        _amountOf(move['itemId']! as String, 2, from: '2026-12-23'),
      ]);
      await toggle(later, enabled: true);
      await refused(() => apply(later), 'closedPeriodsNotRewritten');
      await send('deleteScenario', {'id': later});

      // One that is not applicable does not hold the others.
      await delete(rent);
      await applied(id);
      expect((await versions()).map((row) => row['item_id']), [income]);
    });
  });

  group('the plan gets', () {
    /// Applies a scenario with [change] and returns its version and the kind of
    /// its item.
    Future<(Json, Object?)> planOf(Json change) async {
      final id = await save([change]);
      await toggle(id, enabled: true);
      final before = await feed();
      final layer = before.layers.single;
      expect(shown(layer), isNot(forecast(before)));

      await applied(id);

      final after = await feed();
      expect(after.layers, isEmpty);
      expect(forecast(after), shown(layer));
      expect((await rowsOf('scenarios')).single['enabled'], isFalse);

      final version = (await versions()).single;
      expect(version['effective_from'], change['from']);
      final item = (await rowsOf('plan_items'))
          .singleWhere((row) => row['id'] == version['item_id']);

      return (version, item['kind']);
    }

    test('an income', () async {
      final (version, _) = await planOf(_incomeChange(1500));

      expect(version, containsPair('item_id', income));
      expect(version, containsPair('kind', 'changed'));
      expect(version['was'], {'type': 'expectedIncome', ..._income(2000)});
      expect(version['data'], {'type': 'expectedIncome', ..._income(1500)});
    });

    test('an extra expense every period', () async {
      final (version, kind) = await planOf(_expense('everyPeriod'));

      expect((version['kind'], kind), ('added', 'mandatoryPayment'));
      expect(version['data'], {
        'type': 'mandatoryPayment',
        'name': 'Course',
        'amount': _money(100),
        'frequency': {'type': 'everyPeriod', 'day': 1},
        'accountId': card,
        'from': _from,
      });
    });

    test('an extra expense once', () async {
      final (version, kind) = await planOf(_expense('once'));

      expect((version['kind'], kind), ('added', 'yearlyEvent'));
      expect(version['data'], {
        'type': 'yearlyEvent',
        'name': 'Course',
        'date': _from,
        'amount': _money(100),
        'repeats': false,
      });
    });

    test('a contribution to a goal, with its dates', () async {
      final (version, _) = await planOf(
        _contribution({'type': 'goal', 'itemId': trip}, 125),
      );

      expect(version, containsPair('item_id', trip));
      expect(version['data'], {
        ...version['was']! as Json,
        'contribution': _money(125),
      });
      expect(version['goal_dates'], {
        'before': {'usual': '2027-06-15', 'cautious': '2027-06-15'},
        'after': {'usual': '2027-03-15', 'cautious': '2027-03-15'},
      });
    });

    test('each contribution after the one before it', () async {
      final id = await save([
        _contribution({'type': 'goal', 'itemId': trip}, 125),
        {
          ..._contribution({'type': 'goal', 'itemId': trip}, 300),
          'from': '2027-01-01',
        },
      ]);
      await toggle(id, enabled: true);
      await applied(id);

      final [first, second] = [
        for (final row in await versions()) row['goal_dates']! as Json,
      ];
      expect(second['before'], first['after']);
      expect(first['after'], isNot(first['before']));
      expect(second['after'], isNot(second['before']));
    });

    test('a contribution to the cushion', () async {
      final (version, _) = await planOf(
        _contribution({'type': 'cushion'}, 100),
      );

      expect(version, containsPair('item_id', cushion));
      expect(version['data'], {
        ...version['was']! as Json,
        'contribution': _money(100),
      });
    });

    for (final name in ['a payment', 'an event', 'the everyday spending']) {
      test('another amount of $name', () async {
        final id = {'a payment': rent, 'an event': tax}[name] ?? everyday;
        final (version, _) = await planOf(_amountOf(id, 0));

        expect(version, containsPair('item_id', id));
        expect(version['data'], {
          ...version['was']! as Json,
          'amount': _money(0),
        });
      });
    }

    test('all changes at once, each with the reason', () async {
      final id = await save([
        _incomeChange(1500),
        _expense('everyPeriod'),
        _expense('once'),
        _amountOf(rent, 250),
        _amountOf(rent, 300, from: '2027-05-01'),
      ]);
      await toggle(id, enabled: true);
      await applied(id);

      expect(await versions(), hasLength(5));
      expect(
        [
          for (final row in await versions())
            if (row['item_id'] == rent) (row['data']! as Json)['amount'],
        ],
        [_money(250), _money(300)],
      );
    });
  });

  test('an apply without a reason is refused', () async {
    final id = await save([_incomeChange(1500)]);

    await refused(() => apply(id, ' '), 'reasonRequired');
  });

  test('only a scenario that is on is applied, and only once', () async {
    final id = await save([_expense('once')]);
    Future<Reply> applyAs(String commandId) => server.command(
      token,
      'applyScenario',
      {'id': id, 'reason': 'New contract'},
      id: commandId,
    );
    const off = {'field': 'payload.id'};
    await refused(() => apply(id), 'invalidPayload', off);

    await toggle(id, enabled: true);
    final commandId = server.random.uuid();
    expect((await applyAs(commandId)).status, 200);
    expect(await versions(), hasLength(1));

    // The answer was lost.
    expect((await applyAs(commandId)).status, 200);
    expect(await versions(), hasLength(1));

    // Another device has not synchronized yet.
    await refused(() => apply(id), 'invalidPayload', off);
  });

  test('a user has no more than $maxScenarios scenarios', () async {
    final ids = [
      for (var i = 0; i < maxScenarios; i++) await save(const [], name: '$i'),
    ];
    Future<Reply> another() =>
        command('saveScenario', {'name': 'x', 'changes': <Object?>[]});

    await refused(another, 'invalidPayload', {'field': 'payload'});

    await send('saveScenario', {
      'id': ids.last,
      'name': 'Last',
      'changes': [_incomeChange(0)],
    });
    expect(
      (await rowsOf('scenarios')).singleWhere((row) => row['id'] == ids.last),
      containsPair('name', 'Last'),
    );

    await send('deleteScenario', {'id': ids.first});
    expect((await another()).status, 200);
  });

  test('a scenario is saved off, edited, turned on and deleted', () async {
    final before = await feed();
    final id = await save([_incomeChange(0)], name: 'No contract');
    expect((await rowsOf('scenarios')).single, {
      'id': id,
      'name': 'No contract',
      'enabled': false,
      'changes': [_incomeChange(0)],
    });
    expect((await feed()).layers, isEmpty);

    await toggle(id, enabled: true);
    await send('saveScenario', {
      'id': id,
      'name': 'Less work',
      'changes': [_incomeChange(900)],
    });
    final row = (await rowsOf('scenarios')).single;
    expect([row['name'], row['enabled']], ['Less work', true]);

    final feedWith = await feed();
    expect(feedWith.layers.single.name, 'Less work');
    expect(
      {...feedWith.toJson(), 'rev': 0, 'layers': <Object?>[]},
      {...before.toJson(), 'rev': 0},
    );

    await send('deleteScenario', {'id': id});
    expect(await rowsOf('scenarios'), isEmpty);
    expect((await feed()).layers, isEmpty);
    for (final type in ['deleteScenario', 'toggleScenario', 'applyScenario']) {
      await refused(
        () => command(type, {
          'id': id,
          if (type == 'toggleScenario') 'enabled': true,
          if (type == 'applyScenario') 'reason': 'x',
        }),
        'notFound',
      );
    }
  });

  test('S-25: a module that is off keeps its scenarios', () async {
    final id = await save([_incomeChange(0)]);
    await toggle(id, enabled: true);
    await turn(isOn: false);

    expect((await feed()).layers, isEmpty);
    const off = {'module': 'scenarios'};
    for (final (type, payload) in <(String, Json)>[
      ('saveScenario', {'name': 'x', 'changes': <Object?>[]}),
      ('toggleScenario', {'id': id, 'enabled': false}),
      ('deleteScenario', {'id': id}),
      ('applyScenario', {'id': id, 'reason': 'x'}),
    ]) {
      await refused(() => command(type, payload), 'moduleDisabled', off);
    }

    await turn(isOn: true);
    expect((await feed()).layers.single.scenarioId, id);
  });

  test('a change that fits nothing of the user is refused', () async {
    for (final (change, code, field) in [
      (_amountOf(_nobody, 1), 'notFound', null),
      (_contribution({'type': 'goal', 'itemId': _nobody}, 1), 'notFound', null),
      (_amountOf(trip, 1), 'invalidPayload', 'itemId'),
      (
        _contribution({'type': 'goal', 'itemId': rent}, 1),
        'invalidPayload',
        'target',
      ),
      (
        {..._amountOf(rent, 1), 'amount': _money(1, 'USD')},
        'invalidPayload',
        'amount',
      ),
      (
        {
          ..._incomeChange(1),
          'cautious': {'type': 'incomeAmount', 'value': _money(1, 'USD')},
          'usual': {'type': 'incomeAmount', 'value': _money(1, 'USD')},
        },
        'invalidPayload',
        'usual',
      ),
    ]) {
      await refused(
        () => command('saveScenario', {
          'name': 'x',
          'changes': [_incomeChange(1), change],
        }),
        code,
        field == null ? isEmpty : {'field': 'payload.changes[1].$field'},
      );
    }

    // Also one that is over can be saved again with its scenario.
    await delete(rent);
    await save([_amountOf(rent, 1)]);
  });

  test('scenarios are in the export and go with the user', () async {
    final id = await save([_incomeChange(0)], name: 'No contract');
    final file = (await server.request(
      'GET',
      '/v1/export',
      token: token,
    )).json!;
    expect(file['scenarios'], [
      {
        'id': id,
        'name': 'No contract',
        'enabled': false,
        'changes': [_incomeChange(0)],
      },
    ]);

    expect((await server.deleteMe(token, _password)).status, 204);
    expect(await server.rows('SELECT 1 FROM scenarios'), isEmpty);
  });

  // The version before this table does not delete from it.
  test('scenarios go with the row of their user', () async {
    await server.rows(
      'INSERT INTO users (id, login, password_hash, password_temporary) '
      "VALUES ('$_nobody', 'boris', '', false)",
    );
    await server.rows(
      'INSERT INTO scenarios (user_id, id, name, enabled, changes) '
      "VALUES ('$_nobody', '$_nobody', 'x', false, '[]')",
    );

    await server.rows("DELETE FROM users WHERE id = '$_nobody'");

    expect(await server.rows('SELECT 1 FROM scenarios'), isEmpty);
  });

  test('a scenario fixes the primary currency', () async {
    await server.createUser('boris', _password);
    token = await server.token('boris', _password);
    await refused(
      () => command('saveScenario', {'name': 'x', 'changes': <Object?>[]}),
      'moduleDisabled',
      {'module': 'scenarios'},
    );
    await turn(isOn: true);
    await refused(
      () => command('saveScenario', {
        'name': 'x',
        'changes': [_expense('once')],
      }),
      'invalidPayload',
      {'field': 'payload.changes'},
    );
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
    final id = await save([_expense('once')]);

    await refused(
      () => command('updateSettings', {'primaryCurrency': 'USD'}),
      'invalidPayload',
      {'field': 'payload.primaryCurrency'},
    );
    await send('deleteScenario', {'id': id});
    await send('updateSettings', {'primaryCurrency': 'USD'});
  });
}
