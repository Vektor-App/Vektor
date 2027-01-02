import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _nobody = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';

typedef Json = Map<String, Object?>;

Json _money(num euros) => {'minor': (euros * 100).round(), 'currency': 'EUR'};

int _eur(Money amount) => amount.minor ~/ 100;

/// A user with 1000 on the card, 500 in cash and payouts of 2000 on the 15th.
/// From 200 a transaction is large.
class _Lender {
  _Lender(this.server, this.login);

  final AuthHarness server;
  final String login;
  late final String token;
  late final String card;
  late final String cash;
  late final String robin;
  late final String kim;

  Future<void> start() async {
    await server.createUser(login, _password);
    token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
      'modules': ['debts'],
    });
    card = await account('Card', 1000);
    cash = await account('Cash', 500);
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
    await add({
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _money(2000)},
    });
    await send('updateSettings', {'setupStep': 'done'});
    robin = await person('Robin');
    kim = await person('Kim');
  }

  Future<Reply> command(String type, Json payload) =>
      server.command(token, type, payload);

  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  Future<String> account(
    String name,
    num euros, {
    String role = 'primary',
    String type = 'everyday',
  }) async =>
      (await send('createAccount', {
            'name': name,
            'type': type,
            'currencyRole': role,
            'balance': {
              ..._money(euros),
              if (role == 'second') 'currency': 'USD',
            },
          }))['accountId']!
          as String;

  /// The module of debts, on or off.
  Future<void> turn({required bool isOn}) => send('updateSettings', {
    'modules': [if (isOn) 'debts'],
  });

  Future<void> add(Json data) => send('addPlanItem', {
    'kind': data['type'],
    'data': data,
    'effectiveFrom': '2026-12-24',
  });

  Future<String> person(String name) async =>
      (await send('saveCounterparty', {'name': name}))['counterpartyId']!
          as String;

  Json debt(String kind, num euros, [Json more = const {}]) => {
    'counterpartyId': robin,
    'kind': kind,
    'amount': _money(euros),
    'date': '2026-12-24',
    ...more,
  };

  /// The id of the record and of its transaction.
  Future<(String, String?)> lend(
    String kind,
    num euros, [
    Json more = const {},
  ]) async {
    // The balance of the account is of before it.
    server.clock.advance(const Duration(minutes: 1));
    final result = await send('recordDebt', debt(kind, euros, more));

    return (result['recordId']! as String, result['transactionId'] as String?);
  }

  /// The id of the new transaction, entered by hand.
  Future<String> record(num euros, {String? on, Json? purpose}) async {
    server.clock.advance(const Duration(minutes: 1));

    return (await send('recordTransaction', {
          'accountId': on ?? card,
          'amount': _money(euros),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': 'review',
          'assignment': ?purpose,
        }))['transactionId']!
        as String;
  }

  Future<Reply> assign(String id, Json purpose) =>
      command('assign', {'transactionId': id, 'assignment': purpose});

  /// The id of a transaction that a phone has caught.
  Future<String> notified(
    num euros, {
    bool isHold = false,
    String key = 'a',
  }) async {
    await send('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'accountId': card,
      'silenceDays': 3,
      'warningHidden': false,
    });
    server.clock.advance(const Duration(minutes: 1));
    final ref = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': key * 64,
      'package': 'com.example.bank',
      'postedAt': server.clock.now().toIso8601String(),
      'parsed': {
        'amount': _money(euros),
        'isHold': isHold,
        'balanceKind': 'available',
      },
    });
    final [[id]] = await server.rows(
      "SELECT id::text FROM transactions WHERE source_ref = '$ref'",
    );

    return id! as String;
  }

  /// One line of a statement of the card.
  Future<void> imported(num euros) async {
    final template = server.random.uuid();
    await server.rows('''
      INSERT INTO templates (user_id, id, kind, body, version)
      SELECT id, '$template', 'statement', '{}', 1 FROM users
    ''');
    await send('importStatement', {
      'accountId': card,
      'fileName': 'statement.csv',
      'fileHash': 'a1' * 32,
      'period': {'from': '2026-12-24', 'to': '2026-12-24'},
      'lines': [
        {
          'lineNo': 1,
          'amount': _money(euros),
          'occurredOn': '2026-12-24',
          'statementLine': 'Transfer',
        },
      ],
      'templateId': template,
      'signatureInvalidAccepted': false,
    });
  }

  Future<void> decide(String decision) async {
    final [[item]] = await server.rows(
      "SELECT id::text FROM review_items WHERE kind = 'duplicate' "
      "AND status = 'waiting'",
    );
    await send('resolveDuplicate', {
      'reviewItemId': item,
      'decision': decision,
    });
  }

  Future<FeedView> feed() async {
    final today = '${server.clock.now()}'.substring(0, 10);

    return _read(await server.sync(token, feedFor: today)).feed!;
  }

  /// All that a new device gets.
  Future<void> syncAll() async {
    for (var since = 0, hasMore = true; hasMore;) {
      final batch = _read(await server.sync(token, since: since));
      since = batch.rev;
      hasMore = batch.hasMore;
    }
  }

  /// A device takes no answer with a change whose row is not there: it would
  /// never sync again.
  static SyncBatch _read(Reply reply) {
    final batch = SyncBatch.fromJson(reply.json);
    expect([
      for (final Change(:entity, :id, :op, :row) in batch.changes)
        if (op == ChangeOp.upsert && row == null) '$entity $id',
    ], isEmpty);

    return batch;
  }

  Future<List<int>> balances() async => [
    for (final balance in (await feed()).current.balances)
      _eur(balance.available),
  ];

  Future<int> reserve() async => _eur((await feed()).current.reserve!.amount);

  /// What the person owes. Null without records.
  Future<int?> owes([String? id]) async {
    final view = (await feed()).debts
        .where((view) => view.counterpartyId == (id ?? robin))
        .firstOrNull;

    return view == null ? null : _eur(view.balance);
  }

  /// The records as "kind, amount, date, whether it has a transaction".
  Future<List<List<Object?>>> records() => server.rows('''
    SELECT kind, amount / 100, date::text, transaction_id IS NOT NULL
    FROM debt_records r JOIN users u ON u.id = r.user_id
    WHERE u.login = '$login' ORDER BY date, kind, amount
  ''');

  Future<Object?> purposeOf(String id) async => (await server.rows(
    "SELECT assignment FROM transactions WHERE id = '$id'",
  )).single.single;

  Future<bool> waits(String id) async => (await server.rows(
    "SELECT 1 FROM review_items WHERE transaction_id = '$id' "
    "AND status = 'waiting'",
  )).isNotEmpty;
}

void main() {
  late AuthHarness server;
  late _Lender anna;

  void days(int count) => server.clock.advance(Duration(days: count));

  Future<void> refused(
    Future<Reply> Function() send,
    String code, [
    Object params = anything,
  ]) async {
    // Moves last_seen_at.
    await server.sync(anna.token);
    final before = await server.dump();

    expect(await send(), isError(422, code, params));
    expect(await server.dump() == before, isTrue, reason: code);
  }

  Json field(String name) => {'field': 'payload.$name'};

  setUp(() async {
    server = await AuthHarness.start();
    server.clock.advance(const Duration(hours: 12));
    anna = _Lender(server, 'anna');
    await anna.start();
    addTearDown(anna.syncAll);
  });

  group('S-21a: AC-43: lent and fully repaid', () {
    test('on an account', () async {
      final before = await anna.feed();
      final (_, lent) = await anna.lend('lent', 200, {
        'accountId': anna.card,
        'expectedDate': '2027-01-10',
      });
      expect(await anna.owes(), 200);
      expect(await anna.balances(), [800, 500]);
      expect(await anna.waits(lent!), isFalse);

      days(3);
      await anna.lend('returnedToMe', 200, {
        'accountId': anna.cash,
        'date': '2026-12-26',
      });
      final after = await anna.feed();

      expect(await anna.balances(), [800, 700]);
      expect(after.debts.single.balance.minor, 0);
      expect(after.debts.single.parts, isEmpty);
      // Neither an expense nor income of the period.
      expect(after.current.everydaySpent, before.current.everydaySpent);
      expect(after.current.reviewCount, 0);
      expect(after.canSpend.untilPayout, before.canSpend.untilPayout);
      expect(
        [for (final payout in after.payouts) payout.toJson()],
        [for (final payout in before.payouts) payout.toJson()],
      );
      expect(await anna.records(), [
        ['lent', 200, '2026-12-24', true],
        ['returnedToMe', 200, '2026-12-26', true],
      ]);
    });

    test('in cash or before the app', () async {
      await anna.lend('lent', 200, {'date': '2024-05-01'});
      await anna.lend('returnedToMe', 200);

      expect(await anna.owes(), 0);
      expect(await anna.balances(), [1000, 500]);
      expect(await server.rows('SELECT 1 FROM transactions'), isEmpty);
    });
  });

  test('S-21b: AC-105: a repayment larger than the debt', () async {
    await anna.lend('lent', 200, {'expectedDate': '2027-01-10'});
    final (record, _) = await anna.lend('returnedToMe', 250);

    expect(await anna.owes(), -50);
    // Without a date it changes nothing yet.
    final before = await anna.feed();
    expect(before.canSpend.untilPayout, Money(150000, currencies['EUR']!));

    await anna.send('editDebtRecord', {
      'recordId': record,
      ...anna.debt('returnedToMe', 250, {'expectedDate': '2027-01-10'}),
    });
    expect((await anna.feed()).canSpend.untilPayout.minor, 145000);
  });

  test('S-21c: AC-106: the expected date has passed', () async {
    Future<List<int>> numbers() async {
      final feed = await anna.feed();

      return [
        _eur(feed.canSpend.untilPayout),
        _eur(feed.payouts.first.freeBalance.usual),
      ];
    }

    await anna.lend('lent', 150, {'expectedDate': '2027-01-05'});
    final (mine, _) = await anna.lend('borrowed', 40, {
      'counterpartyId': anna.kim,
      'expectedDate': '2027-01-05',
    });
    expect(await numbers(), [1460, 3610]);

    days(13);
    expect(await numbers(), [1460, 3460]);

    // A new date.
    await anna.send('editDebtRecord', {
      'recordId': mine,
      ...anna.debt('borrowed', 40, {
        'counterpartyId': anna.kim,
        'expectedDate': '2027-01-20',
      }),
    });
    expect(await numbers(), [1500, 3460]);
  });

  test('S-21d: AC-132: a person with a balance is only archived', () async {
    await anna.lend('lent', 90, {'expectedDate': '2027-01-10'});
    await anna.lend('borrowed', 40, {
      'accountId': anna.card,
      'expectedDate': '2027-01-10',
    });
    await anna.lend('borrowed', 70, {
      'counterpartyId': anna.kim,
      'expectedDate': '2027-01-10',
    });
    final id = {'counterpartyId': anna.robin};
    final kim = {'counterpartyId': anna.kim};
    await refused(
      () => anna.command('deleteCounterparty', kim),
      'counterpartyHasBalance',
    );

    final before = await anna.feed();
    final records = await anna.records();
    expect(_eur(before.canSpend.untilPayout), 1470);

    await anna.send('archiveCounterparty', kim);
    await anna.send('archiveCounterparty', id);
    final archived = await anna.feed();
    expect(_eur(archived.canSpend.untilPayout), 1540);
    expect(_eur(archived.payouts.first.freeBalance.usual), 3540);
    // The list of the archive shows them.
    expect(await anna.owes(), 50);
    expect(await anna.owes(anna.kim), -70);
    expect(await anna.records(), records);

    for (final (type, payload) in [
      ('archiveCounterparty', id),
      ('saveCounterparty', {...id, 'name': 'Robin B.'}),
      ('recordDebt', anna.debt('lent', 1)),
    ]) {
      await refused(() => anna.command(type, payload), 'notFound');
    }

    // AC-147.
    for (final person in [anna.robin, anna.kim]) {
      await anna.send('restoreArchived', {
        'kind': 'counterparty',
        'id': person,
      });
      await refused(
        () => anna.command('restoreArchived', {
          'kind': 'counterparty',
          'id': person,
        }),
        'notFound',
      );
    }
    expect(
      (await anna.feed()).toJson()..remove('rev'),
      before.toJson()..remove('rev'),
    );
  });

  test('a transaction keeps the debt of an archived person', () async {
    final (record, id) = await anna.lend('lent', 300, {'accountId': anna.card});
    final person = {'counterpartyId': anna.robin};
    await anna.send('archiveCounterparty', person);
    final debt = {'type': 'debt', 'recordId': record};

    for (final (type, payload) in [
      ('unassign', {'assignment': debt}),
      (
        'assign',
        {
          'assignment': {'type': 'largeOther'},
        },
      ),
      ('recordDebt', anna.debt('lent', 300, {'counterpartyId': anna.kim})),
    ]) {
      await refused(
        () => anna.command(type, {'transactionId': id, ...payload}),
        'invalidPayload',
        field('transactionId'),
      );
    }

    // It is there: `notFound` would tell the app that it is deleted already.
    final (loose, _) = await anna.lend('lent', 10, {
      'counterpartyId': anna.kim,
    });
    await anna.send('archiveCounterparty', {'counterpartyId': anna.kim});
    for (final (record, content) in [
      (record, {'counterpartyId': anna.robin, 'kind': 'lent'}),
      (loose, anna.debt('lent', 10)),
    ]) {
      await refused(
        () => anna.command('deleteDebtRecord', {'recordId': record}),
        'invalidPayload',
        field('recordId'),
      );
      await refused(
        () => anna.command('editDebtRecord', {'recordId': record, ...content}),
        'invalidPayload',
        field('recordId'),
      );
    }

    await anna.send('restoreArchived', {
      'kind': 'counterparty',
      'id': anna.robin,
    });
    expect(await anna.owes(), 300);
    await anna.send('archiveCounterparty', person);
    await anna.send('deleteTransaction', {'transactionId': id});
    expect(await anna.owes(), isNull);
  });

  test('a person without records can be deleted, a closed one not', () async {
    await anna.send('saveCounterparty', {
      'counterpartyId': anna.kim,
      'name': 'Kim from the club',
    });
    final (lent, _) = await anna.lend('lent', 90);
    final (back, _) = await anna.lend('returnedToMe', 90);
    await refused(
      () => anna.command('deleteCounterparty', {'counterpartyId': anna.robin}),
      'counterpartyHasRecords',
    );

    for (final record in [lent, back]) {
      await anna.send('deleteDebtRecord', {'recordId': record});
    }
    await anna.send('deleteCounterparty', {'counterpartyId': anna.robin});

    expect(await server.rows('SELECT name FROM counterparties'), [
      ['Kim from the club'],
    ]);
    final changes = SyncBatch.fromJson((await server.sync(anna.token)).json)
        .changes;
    expect(
      {
        for (final change in changes)
          if (change.op == ChangeOp.delete) change.id,
      },
      {lent, back, anna.robin},
    );
  });

  group('a deleted record', () {
    for (final (euros, isLarge) in [(200, true), (199, false)]) {
      test('of $euros leaves its transaction '
          '${isLarge ? 'in the review' : 'as everyday spending'}', () async {
        final (record, id) = await anna.lend('lent', euros, {
          'accountId': anna.card,
        });
        await anna.send('deleteDebtRecord', {'recordId': record});

        final feed = await anna.feed();
        expect(feed.debts, isEmpty);
        expect(await anna.balances(), [1000 - euros, 500]);
        expect(await anna.purposeOf(id!), isNull);
        expect(await anna.waits(id), isLarge);
        expect(_eur(feed.current.everydaySpent!), euros);

        // Sent by another device too.
        expect(
          await anna.command('deleteDebtRecord', {'recordId': record}),
          isError(422, 'notFound'),
        );
      });
    }

    test('without a transaction changes no balance', () async {
      final (record, _) = await anna.lend('borrowed', 300);
      await anna.send('deleteDebtRecord', {'recordId': record});

      expect((await anna.feed()).debts, isEmpty);
      expect(await anna.balances(), [1000, 500]);
    });
  });

  test('every command is refused while the module is off', () async {
    final (record, _) = await anna.lend('lent', 90);
    await anna.turn(isOn: false);
    final id = {'counterpartyId': anna.robin};

    for (final (type, payload) in [
      ('saveCounterparty', {'name': 'Ash'}),
      ('archiveCounterparty', id),
      ('deleteCounterparty', id),
      ('recordDebt', anna.debt('lent', 1)),
      ('editDebtRecord', {'recordId': record, ...anna.debt('lent', 1)}),
      ('deleteDebtRecord', {'recordId': record}),
      ('restoreArchived', {'kind': 'counterparty', 'id': anna.robin}),
    ]) {
      await refused(() => anna.command(type, payload), 'moduleDisabled', {
        'module': 'debts',
      });
    }

    // Back as it was (AC-46 has the rest).
    await anna.turn(isOn: true);
    expect(await anna.owes(), 90);
  });

  group('AC-46: turned off', () {
    /// All its numbers.
    Future<Json> numbers() async => (await anna.feed()).toJson()..remove('rev');

    test('the debts are in no number, and back as they were', () async {
      final savings = await anna.account('Savings', 0, type: 'savings');
      await anna.add({
        'type': 'goal',
        'name': 'Trip',
        'accountId': savings,
        'target': _money(3000),
        'kind': 'asap',
        'contribution': _money(3000),
      });
      final without = await numbers();
      await anna.lend('borrowed', 150, {'expectedDate': '2027-01-10'});
      await anna.lend('borrowed', 400, {'expectedDate': '2027-01-20'});
      await anna.lend('lent', 60, {
        'counterpartyId': anna.kim,
        'expectedDate': '2027-02-20',
      });
      final withDebts = await numbers();
      final FeedView(:canSpend, :payouts) = await anna.feed();
      expect(_eur(canSpend.untilPayout), 1350);
      expect(
        [
          for (final PayoutView(:deductions) in payouts.take(2))
            for (final PayoutDeduction(:kind, :amount) in deductions)
              if (kind == PayoutDeductionKind.debts) _eur(amount),
        ],
        [-400, 60],
      );
      // The date of the goal follows them.
      expect(withDebts['savings'], isNot(without['savings']));
      final before = (await server.sync(anna.token)).json!['rev']! as int;

      await anna.turn(isOn: false);

      expect(await numbers(), without);
      // Only the settings: every record is there, also for the export.
      final synced = await server.sync(anna.token, since: before);
      expect(
        [
          for (final change in synced.json!['changes']! as List)
            (change as Json)['entity'],
        ],
        ['users'],
      );
      final file = await server.request('GET', '/v1/export', token: anna.token);
      expect(file.json!['debtRecords'], hasLength(3));

      await anna.turn(isOn: true);
      expect(await numbers(), withDebts);
    });

    test('a transaction stays for its debt', () async {
      final large = await anna.record(-240);
      final (lent, _) = await anna.lend('lent', 240, {'transactionId': large});
      final (_, small) = await anna.lend('lent', 50, {'accountId': anna.cash});
      final (_, came) = await anna.lend('borrowed', 100, {
        'accountId': anna.card,
      });
      final purpose = {'type': 'debt', 'recordId': lent};
      Future<List<Object?>> state() async {
        final FeedView(:current, :canSpend) = await anna.feed();

        return [
          current.reviewCount,
          _eur(current.everydaySpent!),
          _eur(canSpend.untilPayout),
          await anna.balances(),
          for (final id in [large, small!, came!]) await anna.purposeOf(id),
        ];
      }

      final before = await state();
      expect(before.take(3), [0, 0, 1310]);

      await anna.turn(isOn: false);
      expect(await state(), before);

      // The hidden record would be gone.
      for (final (type, assignment) in [
        ('assign', {'type': 'peopleUnexpected'}),
        ('unassign', purpose),
      ]) {
        await refused(
          () => anna.command(type, {
            'transactionId': large,
            'assignment': assignment,
          }),
          'moduleDisabled',
          {'module': 'debts'},
        );
      }
      // Any other one is as always.
      final other = await anna.record(-210);
      await anna.send('assign', {
        'transactionId': other,
        'assignment': {'type': 'largeOther'},
      });
      await anna.send('unassign', {
        'transactionId': other,
        'assignment': {'type': 'largeOther'},
      });

      // Its record follows it.
      await anna.send('editTransaction', {
        'transactionId': large,
        'amount': _money(-250),
      });
      await anna.send('deleteTransaction', {'transactionId': small});
      await anna.turn(isOn: true);
      expect(await anna.records(), [
        ['borrowed', 100, '2026-12-24', true],
        ['lent', 250, '2026-12-24', true],
      ]);
      expect(await anna.owes(), 150);
    });

    test('what two devices do at once', () async {
      final payload = anna.debt('lent', 90, {'accountId': anna.card});
      final id = server.random.uuid();
      server.clock.advance(const Duration(minutes: 1));
      Future<Reply> lendAgain() =>
          server.command(anna.token, 'recordDebt', payload, id: id);
      final first = await lendAgain();
      final withoutConnection = server.clock.now();
      await anna.turn(isOn: false);

      // Its answer was lost: it is recorded already.
      expect((await lendAgain()).json, first.json);
      await refused(
        () => anna.command('recordDebt', payload),
        'moduleDisabled',
        {'module': 'debts'},
      );

      server.clock.advance(const Duration(minutes: 5));
      await anna.send('recordTransaction', {
        'accountId': anna.card,
        'amount': _money(-30),
        'occurredAt': withoutConnection.toIso8601String(),
        'intent': 'everyday',
      });
      expect(await anna.balances(), [880, 500]);

      await anna.turn(isOn: true);
      expect(await anna.owes(), 90);
      final late = await server.overtake(
        () => anna.command('recordDebt', payload),
        ["UPDATE users SET modules = '{}'"],
      );
      expect(late, isError(422, 'moduleDisabled', {'module': 'debts'}));
    });

    test('a closed period and the reserve stay as they are', () async {
      Future<void> pay(String date) => anna.send('confirmPayout', {
        'expectedDate': date,
        'actualDate': date,
        'amount': _money(2000),
        'closingMarks': <Object?>[],
      });
      Future<Object> closed(int periods) async => [
        await server.rows(
          'SELECT to_jsonb(p) FROM periods p ORDER BY start_date '
          'LIMIT $periods',
        ),
        await server.rows(
          'SELECT to_jsonb(r) FROM reserve_entries r ORDER BY rev '
          'LIMIT ${periods - 1}',
        ),
      ];

      await anna.add({'type': 'peopleLine', 'amount': _money(300)});
      await anna.lend('borrowed', 150, {'expectedDate': '2027-02-01'});
      final large = await anna.record(-240);
      await anna.lend('lent', 240, {'transactionId': large});
      days(22);
      await pay('2027-01-15');
      Json lentOn(String date) => {'accountId': anna.card, 'date': date};
      await anna.lend('lent', 50, lentOn('2027-01-15'));
      days(31);
      await pay('2027-02-15');
      // More than the line: the rest would be from the reserve.
      await anna.lend('lent', 340, lentOn('2027-02-15'));
      final before = await closed(2);
      expect(await anna.reserve(), 300);

      await anna.turn(isOn: false);
      expect(await closed(2), before);
      expect(await anna.reserve(), 300);
      days(28);
      await pay('2027-03-15');
      expect(await anna.reserve(), 600);
      final after = await closed(3);

      await anna.turn(isOn: true);
      expect(await closed(3), after);
      expect(await closed(2), before);
      expect(await anna.reserve(), 600);
      expect(await anna.owes(), 480);
    });
  });

  test('what cannot be a debt writes nothing', () async {
    await anna.send('updateSettings', {
      'modules': ['debts', 'secondCurrency'],
      'secondCurrency': 'USD',
    });
    final dollars = await anna.account('Dollars', 100, role: 'second');
    final expense = await anna.record(-300);
    final inDollars = (await anna.send('recordTransaction', {
      'accountId': dollars,
      'amount': {'minor': -1000, 'currency': 'USD'},
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': 'review',
    }))['transactionId'];
    final (loose, _) = await anna.lend('lent', 10);
    final (linked, linkedTo) = await anna.lend('lent', 20, {
      'accountId': anna.card,
    });
    Json of(Object? id) => {'transactionId': id};

    for (final (type, payload, code, params) in [
      (
        'recordDebt',
        anna.debt('lent', 1, {'counterpartyId': _nobody}),
        'notFound',
        isEmpty,
      ),
      (
        'recordDebt',
        anna.debt('lent', 1, {'accountId': _nobody}),
        'notFound',
        isEmpty,
      ),
      ('recordDebt', anna.debt('lent', 1, of(_nobody)), 'notFound', isEmpty),
      (
        'recordDebt',
        {
          ...anna.debt('lent', 1),
          'amount': {'minor': 100, 'currency': 'USD'},
        },
        'invalidPayload',
        field('amount'),
      ),
      (
        'recordDebt',
        anna.debt('lent', 1, {'date': '2026-12-25'}),
        'futureDate',
        isEmpty,
      ),
      (
        'recordDebt',
        anna.debt('lent', 1, {'accountId': dollars}),
        'invalidPayload',
        field('accountId'),
      ),
      (
        'recordDebt',
        anna.debt('borrowed', 300, of(expense)),
        'invalidPayload',
        field('kind'),
      ),
      (
        'recordDebt',
        anna.debt('lent', 299, of(expense)),
        'invalidPayload',
        field('amount'),
      ),
      (
        'recordDebt',
        anna.debt('lent', 300, {...of(expense), 'date': '2026-12-23'}),
        'invalidPayload',
        field('date'),
      ),
      (
        'recordDebt',
        anna.debt('lent', 10, of(inDollars)),
        'invalidPayload',
        field('assignment'),
      ),
      (
        'assign',
        {
          ...of(expense),
          'assignment': {'type': 'debt', 'recordId': loose},
        },
        'invalidPayload',
        field('assignment'),
      ),
      (
        'recordTransaction',
        {
          'accountId': anna.card,
          'amount': _money(-10),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': 'everyday',
          'assignment': {'type': 'debt', 'recordId': loose},
        },
        'invalidPayload',
        field('assignment'),
      ),
      (
        'editDebtRecord',
        {'recordId': _nobody, ...anna.debt('lent', 1)},
        'notFound',
        isEmpty,
      ),
      (
        'editDebtRecord',
        {
          'recordId': loose,
          ...anna.debt('lent', 1, {'counterpartyId': _nobody}),
        },
        'notFound',
        isEmpty,
      ),
      (
        'editDebtRecord',
        {
          'recordId': loose,
          ...anna.debt('lent', 1, {'date': '2026-12-25'}),
        },
        'futureDate',
        isEmpty,
      ),
      (
        'editDebtRecord',
        {'recordId': loose, ...anna.debt('lent', 1)..remove('amount')},
        'invalidPayload',
        field('amount'),
      ),
      (
        'editDebtRecord',
        {'recordId': loose, ...anna.debt('lent', 1)..remove('date')},
        'invalidPayload',
        field('date'),
      ),
      (
        'editDebtRecord',
        {'recordId': linked, ...anna.debt('lent', 1)..remove('date')},
        'invalidPayload',
        field('amount'),
      ),
      (
        'editDebtRecord',
        {'recordId': linked, ...anna.debt('lent', 1)..remove('amount')},
        'invalidPayload',
        field('date'),
      ),
      (
        'editDebtRecord',
        {
          'recordId': linked,
          'counterpartyId': anna.robin,
          'kind': 'returnedToMe',
        },
        'invalidPayload',
        field('kind'),
      ),
      (
        'editTransaction',
        {...of(linkedTo), 'amount': _money(20)},
        'invalidPayload',
        field('amount'),
      ),
    ]) {
      await refused(() => anna.command(type, payload), code, params);
    }
  });

  test('a user does not reach the debts of another one', () async {
    final boris = _Lender(server, 'boris');
    await boris.start();
    final (record, _) = await boris.lend('lent', 90);
    final expense = await boris.record(-300);

    for (final (type, payload) in [
      ('recordDebt', anna.debt('lent', 1, {'counterpartyId': boris.robin})),
      ('recordDebt', anna.debt('lent', 1, {'accountId': boris.card})),
      ('recordDebt', anna.debt('lent', 300, {'transactionId': expense})),
      ('editDebtRecord', {'recordId': record, ...anna.debt('lent', 1)}),
      ('deleteDebtRecord', {'recordId': record}),
      ('saveCounterparty', {'counterpartyId': boris.robin, 'name': 'Ash'}),
      ('archiveCounterparty', {'counterpartyId': boris.robin}),
      ('restoreArchived', {'kind': 'counterparty', 'id': boris.robin}),
      ('deleteCounterparty', {'counterpartyId': boris.kim}),
    ]) {
      await refused(() => anna.command(type, payload), 'notFound');
    }

    final (own, _) = await anna.lend('lent', 10);
    await refused(
      () => anna.command('editDebtRecord', {
        'recordId': own,
        ...anna.debt('lent', 1, {'counterpartyId': boris.robin}),
      }),
      'notFound',
    );
    expect(await anna.owes(boris.robin), isNull);
    expect(await boris.owes(), 90);

    // The names of the people are in no log.
    for (final text in ['Robin', 'Kim', boris.robin]) {
      expect('${server.log}', isNot(contains(text)));
    }
  });

  group('a transaction', () {
    test('of the review is for a debt once', () async {
      final id = await anna.record(-300);
      final payload = anna.debt('lent', 300, {
        'transactionId': id,
        'expectStatus': 'waiting',
      });
      final replies = await Future.wait([
        for (var i = 0; i < 2; i++) anna.command('recordDebt', payload),
      ]);

      expect([for (final reply in replies) reply.status]..sort(), [200, 422]);
      expect(
        replies.singleWhere((reply) => reply.status == 422),
        isError(422, 'alreadyReviewed'),
      );
      expect(await anna.owes(), 300);
      expect((await anna.feed()).current.reviewCount, 0);
    });

    test('changes what it is for, and the debt goes and comes', () async {
      final id = await anna.record(-300, purpose: {'type': 'largeOther'});
      final (record, _) = await anna.lend('lent', 300, {'transactionId': id});
      expect(await anna.owes(), 300);
      expect(await anna.purposeOf(id), {'type': 'debt', 'recordId': record});

      // For somebody else: one command, one debt.
      await anna.lend('lent', 300, {
        'transactionId': id,
        'counterpartyId': anna.kim,
      });
      expect(await anna.owes(), isNull);
      expect(await anna.owes(anna.kim), 300);

      expect((await anna.assign(id, {'type': 'largeOther'})).status, 200);
      expect(await anna.owes(anna.kim), isNull);

      final (last, _) = await anna.lend('lent', 300, {'transactionId': id});
      await anna.send('unassign', {
        'transactionId': id,
        'assignment': {'type': 'debt', 'recordId': last},
      });
      expect(await anna.owes(), isNull);
      expect(await anna.waits(id), isTrue);
    });

    test('corrected, takes its debt along', () async {
      final (_, id) = await anna.lend('lent', 200, {'accountId': anna.card});
      days(2);
      await anna.send('editTransaction', {
        'transactionId': id,
        'amount': _money(-150),
        'date': '2026-12-25',
        'accountId': anna.cash,
      });

      expect(await anna.owes(), 150);
      expect(await anna.records(), [
        ['lent', 150, '2026-12-25', true],
      ]);
      expect(await anna.balances(), [1000, 350]);
    });

    test('AC-182: a repayment of 200, deleted', () async {
      await anna.lend('lent', 500);
      final (_, id) = await anna.lend('returnedToMe', 200, {
        'accountId': anna.card,
      });
      expect(await anna.owes(), 300);

      await anna.send('deleteTransaction', {'transactionId': id});

      expect(await anna.owes(), 500);
      expect(await anna.balances(), [1000, 500]);
    });

    test('that pays a mandatory payment can become a debt and back', () async {
      await anna.add({
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money(300),
        'frequency': {'type': 'everyPeriod', 'day': 28},
        'accountId': anna.card,
      });
      final [[rent]] = await server.rows(
        "SELECT id::text FROM plan_items WHERE kind = 'mandatoryPayment'",
      );
      final id = await anna.record(-300);
      Future<void> pay() => anna.send('assign', {
        'transactionId': id,
        'assignment': {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2026-12-28',
        },
      });
      Future<String> payment() async =>
          (await anna.feed()).current.payments.single.mark.name;

      await pay();
      await anna.lend('lent', 300, {'transactionId': id});
      expect(await payment(), 'unpaid');
      expect(await anna.owes(), 300);

      await pay();
      expect(await anna.owes(), isNull);
      await anna.send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-28',
        'mark': 'unpaid',
      });
      expect(await anna.owes(), isNull);
      expect(await anna.waits(id), isTrue);
    });
  });

  group('a debt that may be known from the bank', () {
    /// Entered by hand after the bank has told it.
    Future<(String, String)> twice() async {
      final first = await anna.notified(-300);
      final (record, later) = await anna.lend('lent', 300, {
        'accountId': anna.card,
      });
      expect(await anna.waits(later!), isTrue);
      expect(await anna.balances(), [700, 500]);
      // The person owes it all the same.
      expect(await anna.owes(), 300);
      expect(later, isNot(first));

      return (first, record);
    }

    test('is one with it, and apart again', () async {
      final (first, record) = await twice();
      await anna.decide('merge');
      expect(await anna.purposeOf(first), {'type': 'debt', 'recordId': record});
      expect(await anna.owes(), 300);
      expect(await anna.balances(), [700, 500]);
      expect((await anna.feed()).current.reviewCount, 0);

      final [[later]] = await server.rows(
        'SELECT id::text FROM transactions WHERE merged_into IS NOT NULL',
      );
      await anna.send('unmerge', {'transactionId': later});
      expect(await anna.purposeOf('$later'), {
        'type': 'debt',
        'recordId': record,
      });
      expect(await anna.purposeOf(first), isNull);
      expect(await anna.waits(first), isTrue);
      expect(await anna.owes(), 300);
      expect(await anna.balances(), [400, 500]);
    });

    test('is one with it, and apart again, with the module off', () async {
      final (first, record) = await twice();
      final purpose = {'type': 'debt', 'recordId': record};
      await anna.turn(isOn: false);
      await anna.decide('merge');
      expect(await anna.purposeOf(first), purpose);
      expect((await anna.feed()).current.reviewCount, 0);

      final [[later]] = await server.rows(
        'SELECT id::text FROM transactions WHERE merged_into IS NOT NULL',
      );
      await anna.send('unmerge', {'transactionId': later});
      expect(await anna.purposeOf('$later'), purpose);

      await anna.turn(isOn: true);
      expect(await anna.owes(), 300);
    });

    test('is another one', () async {
      await twice();
      await anna.decide('different');

      expect(await anna.owes(), 300);
      expect(await anna.balances(), [400, 500]);
      expect((await anna.feed()).current.reviewCount, 1);
    });

    test('goes with its transaction while that waits', () async {
      await twice();
      final [[later]] = await server.rows(
        "SELECT id::text FROM transactions WHERE source = 'manual'",
      );
      await anna.send('editTransaction', {
        'transactionId': later,
        'amount': _money(-280),
      });
      expect(await anna.owes(), 280);

      await anna.send('deleteTransaction', {'transactionId': later});
      expect(await anna.owes(), isNull);
      expect(await anna.balances(), [700, 500]);
    });

    test('stays when the bank record is deleted', () async {
      final (first, _) = await twice();
      await anna.send('deleteTransaction', {'transactionId': first});

      expect(await anna.owes(), 300);
      expect(await anna.balances(), [700, 500]);
      expect((await anna.feed()).current.reviewCount, 0);
    });

    test('stays without a transaction when that is for something', () async {
      final (first, _) = await twice();
      await anna.assign(first, {'type': 'largeOther'});
      await anna.decide('merge');

      expect(await anna.purposeOf(first), {'type': 'largeOther'});
      expect(await anna.owes(), 300);
      expect(await anna.records(), [
        ['lent', 300, '2026-12-24', false],
      ]);

      final [[later]] = await server.rows(
        'SELECT id::text FROM transactions WHERE merged_into IS NOT NULL',
      );
      await anna.send('unmerge', {'transactionId': later});
      expect(await anna.records(), [
        ['lent', 300, '2026-12-24', true],
      ]);
      expect(await anna.balances(), [400, 500]);
    });

    test('is not counted twice when both say so', () async {
      final (first, _) = await twice();
      await anna.lend('lent', 300, {'transactionId': first});
      expect(await anna.owes(), 600);

      await anna.decide('merge');
      expect(await anna.owes(), 300);
    });

    test('for two people is owed by both', () async {
      for (final (more, robin, kim) in [
        ({'counterpartyId': anna.kim}, 300, 300),
        ({'kind': 'returnedByMe'}, 600, null),
      ]) {
        final (first, record) = await twice();
        await anna.lend('lent', 300, {'transactionId': first, ...more});
        await anna.decide('merge');

        expect(await anna.owes(), robin);
        expect(await anna.owes(anna.kim), kim);
        // The debt of the first one has the transaction.
        expect(
          await server.rows(
            "SELECT transaction_id FROM debt_records WHERE id = '$record'",
          ),
          [
            [null],
          ],
        );

        await anna.send('deleteDebtRecord', {'recordId': record});
        await anna.send('deleteTransaction', {'transactionId': first});
      }
    });

    test('stays in the primary currency while it waits', () async {
      await anna.send('updateSettings', {
        'secondCurrency': 'USD',
        'modules': ['debts', 'secondCurrency'],
      });
      await twice();
      final purse = await anna.account('Purse', 100, role: 'second');
      final [[later]] = await server.rows(
        'SELECT transaction_id::text FROM debt_records',
      );

      await refused(
        () => anna.command('editTransaction', {
          'transactionId': later,
          'accountId': purse,
          'amount': {..._money(-300), 'currency': 'USD'},
        }),
        'invalidPayload',
        field('accountId'),
      );
    });

    for (final isMoved in [true, false]) {
      test('${isMoved ? 'is moved' : 'becomes an inflow'} when its record is '
          'deleted', () async {
        await anna.send('updateSettings', {
          'secondCurrency': 'USD',
          'modules': ['debts', 'secondCurrency'],
        });
        final (_, record) = await twice();
        final purse = await anna.account('Purse', 100, role: 'second');
        final [[later]] = await server.rows(
          'SELECT transaction_id::text FROM debt_records',
        );
        await anna.send('deleteDebtRecord', {'recordId': record});

        await anna.send('editTransaction', {
          'transactionId': later,
          if (isMoved) 'accountId': purse,
          'amount': isMoved
              ? {..._money(-300), 'currency': 'USD'}
              : _money(300),
        });
        expect(
          await server.rows(
            'SELECT account_id::text, amount FROM transactions '
            "WHERE id = '$later'",
          ),
          [
            if (isMoved) [purse, -30000] else [anna.card, 30000],
          ],
        );
      });
    }

    test('a record deleted while it waits leaves no debt', () async {
      final (first, record) = await twice();
      await anna.send('deleteDebtRecord', {'recordId': record});
      expect(await anna.owes(), isNull);

      await anna.decide('merge');
      await anna.syncAll();
      expect(await anna.purposeOf(first), isNull);
      expect(await anna.owes(), isNull);
      expect(await anna.balances(), [700, 500]);
    });

    test('is found by its statement line', () async {
      final (record, id) = await anna.lend('lent', 300, {
        'accountId': anna.card,
      });
      await anna.imported(-300);
      await anna.decide('merge');

      expect(await anna.purposeOf(id!), {'type': 'debt', 'recordId': record});
      expect(await anna.owes(), 300);
      expect(await anna.balances(), [700, 500]);
    });
  });

  group('a hold', () {
    test('that is posted for less lends less', () async {
      final id = await anna.notified(-300, isHold: true);
      await anna.lend('lent', 300, {'transactionId': id});
      await anna.imported(-290);
      await anna.decide('merge');

      expect(await anna.owes(), 290);
    });

    test('that is cancelled lends nothing', () async {
      final id = await anna.notified(-300, isHold: true);
      await anna.lend('lent', 300, {'transactionId': id});
      await anna.send('resolveHold', {
        'transactionId': id,
        'decision': 'cancelled',
      });

      expect(await anna.owes(), isNull);
      expect(await anna.balances(), [1000, 500]);
    });
  });

  test('an unknown difference can be a debt', () async {
    await anna.record(-10);
    server.clock.advance(const Duration(minutes: 1));
    await anna.send('recordBalance', {
      'accountId': anna.card,
      'amount': _money(690),
      'kind': 'available',
      'at': server.clock.now().toIso8601String(),
    });
    final [[id]] = await server.rows(
      "SELECT id::text FROM transactions WHERE kind = 'discrepancy'",
    );
    await anna.lend('lent', 300, {'transactionId': id});
    expect(await anna.owes(), 300);

    // It was before the balance.
    await anna.send('recordTransaction', {
      'accountId': anna.card,
      'amount': _money(-100),
      'occurredAt': server.clock
          .now()
          .subtract(const Duration(seconds: 90))
          .toIso8601String(),
      'intent': 'everyday',
    });
    // The user has said how much was lent.
    expect(await anna.owes(), 300);
    expect(await anna.balances(), [690, 500]);
  });

  group('on an archived account', () {
    late String record;
    late String id;
    late String other;

    setUp(() async {
      other = await anna.record(-250, on: anna.cash);
      final (of, transaction) = await anna.lend('borrowed', 300, {
        'accountId': anna.cash,
        'expectedDate': '2027-01-10',
      });
      record = of;
      id = transaction!;
      await anna.send('archiveAccount', {
        'accountId': anna.cash,
        'balanceConfirmed': true,
      });
    });

    test('a debt stays, and its transaction keeps it', () async {
      final feed = await anna.feed();
      expect(_eur(feed.canSpend.untilPayout), 700);
      expect(await anna.owes(), -300);

      for (final (type, payload, name) in [
        ('deleteDebtRecord', {'recordId': record}, 'recordId'),
        (
          'unassign',
          {
            'transactionId': id,
            'assignment': {'type': 'debt', 'recordId': record},
          },
          'transactionId',
        ),
        (
          'assign',
          {
            'transactionId': id,
            'assignment': {'type': 'otherIncome'},
          },
          'transactionId',
        ),
        (
          'recordDebt',
          anna.debt('lent', 250, {'transactionId': other}),
          'transactionId',
        ),
      ]) {
        await refused(
          () => anna.command(type, payload),
          'invalidPayload',
          field(name),
        );
      }
      await refused(
        () => anna.command(
          'recordDebt',
          anna.debt('lent', 1, {'accountId': anna.cash}),
        ),
        'notFound',
      );

      // Another date is of the debt, not of the account.
      await anna.send('editDebtRecord', {
        'recordId': record,
        'counterpartyId': anna.robin,
        'kind': 'borrowed',
        'expectedDate': '2027-01-20',
      });
      expect(_eur((await anna.feed()).canSpend.untilPayout), 1000);
    });

    test('a deleted transaction takes the debt along', () async {
      await anna.send('deleteTransaction', {'transactionId': id});

      expect(await anna.owes(), isNull);
      expect(_eur((await anna.feed()).canSpend.untilPayout), 1000);
    });
  });

  test('the primary currency is that of the debts', () async {
    final boris = _Lender(server, 'boris');
    await server.createUser('boris', _password);
    boris.token = await server.token('boris', _password);
    await boris.send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'modules': ['debts'],
    });
    boris.robin = await boris.person('Robin');
    await boris.send('updateSettings', {'primaryCurrency': 'USD'});
    await boris.send('updateSettings', {'primaryCurrency': 'EUR'});
    await boris.lend('lent', 10);

    expect(
      await boris.command('updateSettings', {'primaryCurrency': 'USD'}),
      isError(422, 'invalidPayload', field('primaryCurrency')),
    );
  });

  // Whatever was entered, corrected and deleted on the way, the numbers are those
  // of a user who has entered the result at once.
  for (var seed = 0; seed < 8; seed++) {
    test('the way to the records does not matter, seed $seed', () async {
      final random = Random(seed);
      const kinds = ['lent', 'borrowed', 'returnedToMe', 'returnedByMe'];
      final records = <String, Json>{};
      final transactions = <String, String>{};

      /// Everything but the person, which is another one for another user.
      Json content(String kind, {required bool isLinked}) => {
        'kind': kind,
        'amount': _money(10 * (1 + random.nextInt(9))),
        'date': '2026-12-${24 + random.nextInt(4)}',
        if (random.nextInt(3) > 0)
          'expectedDate':
              '2027-0${1 + random.nextInt(3)}-1${random.nextInt(9)}',
        'isKim': random.nextBool(),
        'isLinked': isLinked,
      };
      Json payloadOf(_Lender lender, Json record) => {
        for (final name in ['kind', 'amount', 'date', 'expectedDate'])
          name: ?record[name],
        'counterpartyId': record['isKim']! as bool ? lender.kim : lender.robin,
      };
      Future<(String, String?)> enter(_Lender lender, Json record) async {
        final result = await lender.send('recordDebt', {
          ...payloadOf(lender, record),
          if (record['isLinked']! as bool) 'accountId': lender.card,
        });
        // The same amount can be a possible duplicate.
        final waiting = await server.rows(
          "SELECT 1 FROM review_items WHERE kind = 'duplicate' "
          "AND status = 'waiting'",
        );
        if (waiting.isNotEmpty) await lender.decide('different');

        return (
          result['recordId']! as String,
          result['transactionId'] as String?,
        );
      }

      days(4);

      for (var step = 0; step < 14; step++) {
        server.clock.advance(const Duration(minutes: 1));
        final id = records.isEmpty
            ? null
            : records.keys.elementAt(random.nextInt(records.length));

        switch (random.nextInt(5)) {
          case 0 when id != null:
            final transaction = transactions.remove(id);
            final isByTransaction = transaction != null && random.nextBool();
            if (isByTransaction) {
              await anna.send('deleteTransaction', {
                'transactionId': transaction,
              });
            } else {
              await anna.send('deleteDebtRecord', {'recordId': id});
              // Else it would be an expense or income.
              if (transaction != null) {
                await anna.send('deleteTransaction', {
                  'transactionId': transaction,
                });
              }
            }
            records.remove(id);
          case 1 when id != null:
            final was = records[id]!;
            final isLinked = was['isLinked']! as bool;
            final next = content(
              isLinked
                  ? was['kind']! as String
                  : kinds[random.nextInt(kinds.length)],
              isLinked: isLinked,
            );
            final sent = {'recordId': id, ...payloadOf(anna, next)};
            if (isLinked) {
              final isGiven = DebtKind.values
                  .byName(next['kind']! as String)
                  .isGiven;
              final minor = (next['amount']! as Json)['minor']! as int;
              await anna.send('editTransaction', {
                'transactionId': transactions[id],
                'amount': _money((isGiven ? -minor : minor) / 100),
                'date': next['date'],
              });
              if ((await server.rows(
                "SELECT 1 FROM review_items WHERE kind = 'duplicate' "
                "AND status = 'waiting'",
              )).isNotEmpty) {
                await anna.decide('different');
              }
              sent
                ..remove('amount')
                ..remove('date');
            }
            await anna.send('editDebtRecord', sent);
            records[id] = next;
          default:
            final record = content(
              kinds[random.nextInt(kinds.length)],
              isLinked: random.nextBool(),
            );
            final (entered, transaction) = await enter(anna, record);
            records[entered] = record;
            if (transaction != null) transactions[entered] = transaction;
        }
      }

      final boris = _Lender(server, 'boris');
      final now = server.clock.now();
      server.clock.advance(DateTime.utc(2026, 12, 24, 12).difference(now));
      await boris.start();
      server.clock.advance(now.difference(server.clock.now()));

      for (final record in [...records.values]..shuffle(random)) {
        await enter(boris, record);
      }

      Future<List<Object?>> numbers(_Lender lender) async {
        final feed = await lender.feed();
        List<String> text(DebtView view) => [
          view.counterpartyId == lender.kim ? 'Kim' : 'Robin',
          '${_eur(view.balance)}',
          for (final DebtPart(:amount, :expectedDate) in view.parts)
            '${_eur(amount)} $expectedDate',
        ];

        return [
          _eur(feed.canSpend.untilPayout),
          _eur(feed.current.everydaySpent!),
          feed.current.reviewCount,
          for (final payout in feed.payouts) _eur(payout.freeBalance.usual),
          for (final view
              in feed.debts.map(text).toList()
                ..sort((a, b) => a.first.compareTo(b.first)))
            view,
          await lender.records(),
        ];
      }

      expect(await numbers(anna), await numbers(boris));
    });
  }
}
