import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

typedef Json = Map<String, Object?>;

Json _money(num euros) => {'minor': (euros * 100).round(), 'currency': 'EUR'};

/// The payout of January 15 is confirmed: 2400, of which the trip gets 300 and
/// the bike 100. Nothing is set aside yet. The threshold is 200.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String savings;
  late String trip;
  late String bike;

  Future<Json> send(String type, Json payload, {String? id}) async {
    final reply = await server.command(token, type, payload, id: id);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  /// Moves the clock to the noon of [date].
  void go(String date) => server.clock.advance(
    DateTime.parse('${date}T12:00:00Z').difference(server.clock.now()),
  );

  Future<String> account(String type, num euros) async =>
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

  Future<String> goal(String name, num target, num contribution) => add({
    'type': 'goal',
    'name': name,
    'accountId': savings,
    'target': _money(target),
    'kind': 'asap',
    'contribution': _money(contribution),
  });

  Future<void> confirm(String day, num euros, {List<Json> marks = const []}) =>
      send('confirmPayout', {
        'expectedDate': day,
        'actualDate': day,
        'amount': _money(euros),
        'closingMarks': marks,
      });

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
    });
    card = await account('everyday', 5000);
    savings = await account('savings', 0);
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
    await add({
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _money(2400)},
    });
    trip = await goal('Trip', 2000, 300);
    bike = await goal('Bike', 400, 100);
    await send('updateSettings', {'setupStep': 'done'});
    go('2027-01-15');
    await confirm('2027-01-15', 2400);
    go('2027-01-20');
  });

  Future<FeedView> feed() async {
    final now = server.clock.now();

    return SyncBatch.fromJson(
      (await server.sync(
        token,
        feedFor: '${LocalDate(now.year, now.month, now.day)}',
      )).json,
    ).feed!;
  }

  /// Of a pot: accumulated, its contribution, set aside of it and not yet; then
  /// "can spend" and "not allocated".
  Future<List<num>> numbers([String? id]) async {
    final FeedView(:savings, :canSpend, :current) = await feed();
    final view = savings.singleWhere((view) => view.itemId == (id ?? trip));

    return [
      for (final amount in [
        view.accumulated,
        view.contribution,
        view.deposited,
        view.left,
        canSpend.untilPayout,
        current.allocation!.free,
      ])
        amount.minor / 100,
    ];
  }

  Future<Reply> enter(String to, num euros, String intent) {
    server.clock.advance(const Duration(minutes: 1));

    return server.command(token, 'recordTransaction', {
      'accountId': to,
      'amount': _money(euros),
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': intent,
    });
  }

  Future<String> record(
    String to,
    num euros, {
    String intent = 'review',
  }) async =>
      ((await enter(to, euros, intent)).json!['result']!
              as Json)['transactionId']!
          as String;

  Json toSavings(num euros, {String? from, String? pot}) => {
    'type': 'toSavings',
    'splits': [
      {
        'target': {'type': 'goal', 'itemId': pot ?? trip},
        'amount': _money(euros),
      },
    ],
    'from': ?from,
  };

  Future<Reply> assign(
    String transaction,
    Json assignment, {
    String? other,
    String? id,
  }) => server.command(token, 'assign', {
    'transactionId': transaction,
    'assignment': assignment,
    'otherAccountId': ?other,
  }, id: id);

  Future<void> applied(Future<Reply> sent) async {
    final reply = await sent;
    expect(reply.status, 200, reason: '${reply.json}');
  }

  Future<void> refused(Future<Reply> Function() send, String field) async {
    await server.sync(token);
    final before = await server.dump();
    expect(
      await send(),
      isError(422, 'invalidPayload', {'field': 'payload.$field'}),
    );
    expect(await server.dump(), before);
  }

  /// A credit of [euros] to the savings account that is for the trip.
  Future<String> gift(num euros, {String? pot}) async {
    final id = await record(savings, euros);
    await applied(assign(id, toSavings(euros, from: 'outside', pot: pot)));

    return id;
  }

  /// The debit, the credit and where the money is from.
  Future<List<List<Object?>>> transfers() => server.rows(
    "SELECT debit_tx::text, credit_tx::text, assignment->>'from' "
    'FROM transfers ORDER BY id',
  );

  Future<bool> waits(String id) async => (await server.rows(
    "SELECT 1 FROM review_items WHERE transaction_id = '$id' "
    "AND status = 'waiting'",
  )).isNotEmpty;

  test('S-7k AC-200 money from outside is not a contribution', () async {
    expect(await numbers(), [0, 300, 0, 300, 4600, 2000]);

    await gift(500);

    expect(await numbers(), [500, 300, 0, 300, 4600, 2000]);
    final FeedView(savings: views, :warnings) = await feed();
    expect(
      views.singleWhere((view) => view.itemId == trip).fromOutside?.minor,
      50000,
    );
    expect(
      views.singleWhere((view) => view.itemId == bike).fromOutside,
      isNull,
    );
    expect(
      warnings.whereType<Undeposited>().map((it) => it.amount.minor),
      unorderedEquals([10000, 30000]),
    );
  });

  test('S-7k AC-200 the answer is changed and changed back', () async {
    final id = await gift(500);

    await applied(assign(id, toSavings(500, from: 'own')));
    // 200 are more than the contribution: they are not to allocate any more.
    expect(await numbers(), [500, 300, 500, 0, 4900, 1800]);

    await applied(assign(id, toSavings(500, from: 'outside')));
    expect(await numbers(), [500, 300, 0, 300, 4600, 2000]);

    final changes = await server.rows(
      "SELECT was->>'from', became->>'from' FROM transaction_history "
      "WHERE transaction_id = '$id' AND field = 'assignment' ORDER BY rev",
    );
    expect(changes, [
      [null, 'outside'],
      ['outside', 'own'],
      ['own', 'outside'],
    ]);
  });

  test('S-7k an answer that is sent again changes nothing', () async {
    final id = await record(savings, 500);
    final command = SeededRandomSource(5).uuid();
    final assignment = toSavings(500, from: 'outside');
    await applied(assign(id, assignment, id: command));
    final before = await transfers();
    final rev = (await feed()).rev;

    // Its answer was lost.
    await applied(assign(id, assignment, id: command));
    // Another device.
    await applied(assign(id, assignment));

    expect(await transfers(), before);
    expect((await feed()).rev, rev);
  });

  group('S-7k an app that does not ask', () {
    test('sets aside money of the user', () async {
      final id = await record(savings, 500);
      await applied(assign(id, toSavings(500)));

      expect(await transfers(), [
        [null, id, null],
      ]);
      expect(await numbers(), [500, 300, 500, 0, 4900, 1800]);
    });

    test('keeps the answer', () async {
      final id = await gift(300);
      await applied(assign(id, toSavings(300, pot: bike)));

      expect(await transfers(), [
        [null, id, 'outside'],
      ]);
      expect(await numbers(bike), [300, 100, 0, 100, 4600, 2000]);
    });

    test('undoes what it sees', () async {
      final id = await gift(500);
      await send('unassign', {
        'transactionId': id,
        'assignment': toSavings(500),
      });

      expect(await transfers(), isEmpty);
      expect(await waits(id), isTrue);
    });
  });

  test('S-7k only a credit alone is from outside', () async {
    final debit = await record(card, -300);
    await refused(
      () => assign(debit, toSavings(300, from: 'outside')),
      'assignment',
    );
    await refused(
      () => assign(debit, toSavings(300, from: 'bank')),
      'assignment.from',
    );

    final credit = await record(savings, 300);
    await refused(
      () => assign(credit, toSavings(300, from: 'outside')),
      'assignment',
    );
    await applied(assign(credit, toSavings(300, from: 'own')));
  });

  group('S-7g a deposit from an account that is named', () {
    /// The debit, the credit and the account that it waits for.
    Future<List<List<Object?>>> named() => server.rows(
      'SELECT debit_tx::text, credit_tx::text, other_account::text '
      'FROM transfers ORDER BY id',
    );
    Json own() => toSavings(300, from: 'own');

    test('takes only the debit of that account', () async {
      final cash = await account('everyday', 1000);
      final credit = await gift(300);
      final debit = await record(card, -300);
      await send('unassign', {
        'transactionId': credit,
        'assignment': toSavings(300, from: 'outside'),
      });
      await applied(assign(credit, own(), other: cash));

      expect(await named(), [
        [null, credit, cash],
      ]);
      expect(await waits(debit), isTrue);

      final later = await record(cash, -300);
      expect(await named(), [
        [later, credit, null],
      ]);
    });

    test('is still from it after another answer of an older app', () async {
      final cash = await account('everyday', 1000);
      final credit = await record(savings, 300);
      await applied(assign(credit, own(), other: cash));
      await applied(assign(credit, toSavings(300, pot: bike)));
      expect(await named(), [
        [null, credit, cash],
      ]);

      await applied(assign(credit, toSavings(300, from: 'outside')));
      expect(await named(), [
        [null, credit, null],
      ]);
    });

    test('cannot be from itself, from outside or from nowhere', () async {
      final credit = await record(savings, 300);
      await refused(
        () => assign(credit, own(), other: savings),
        'otherAccountId',
      );
      await refused(
        () => assign(credit, toSavings(300, from: 'outside'), other: card),
        'otherAccountId',
      );
      expect(
        await assign(credit, own(), other: server.random.uuid()),
        isError(422, 'notFound'),
      );
      final debit = await record(card, -400);
      await refused(
        () => assign(debit, toSavings(400), other: savings),
        'otherAccountId',
      );
    });
  });

  group('S-7k AC-200 a debit after it', () {
    late String credit;

    Future<void> isApart(String debit) async {
      expect(await waits(debit), isTrue);
      expect(await transfers(), [
        [null, credit, 'outside'],
      ]);
      expect((await numbers()).take(4), [150, 300, 0, 300]);
    }

    setUp(() async => credit = await gift(150));

    /// The threshold decides about a notification.
    Future<String> notified(num euros) async {
      final template = await send('saveTemplate', {
        'template': {
          'kind': 'notification',
          'package': 'com.example.bank',
          'amount': r'(?<amount>\d+)',
          'balanceKind': 'available',
        },
      });
      await send('saveNotificationSource', {
        'package': 'com.example.bank',
        'appLabel': 'Bank',
        'templateId': template['templateId'],
        'accountId': card,
        'silenceDays': 3,
        'warningHidden': false,
      });
      await send('recordNotification', {
        'sourceRef': server.random.uuid(),
        'notificationKey': 'a1' * 32,
        'package': 'com.example.bank',
        'postedAt': server.clock.now().toIso8601String(),
        'parsed': {
          'amount': _money(euros),
          'isHold': false,
          'balanceKind': 'available',
        },
      });
      final [[id]] = await server.rows(
        'SELECT id::text FROM transactions WHERE amount < 0',
      );

      return id! as String;
    }

    test('waits in the review, also below the threshold', () async {
      await isApart(await notified(-150));
    });

    test('waits also when a rule is for it', () async {
      await send('saveTransferRule', {
        'toAccountId': savings,
        'fromAccountId': card,
        'amount': _money(150),
        'target': {'type': 'goal', 'itemId': trip},
      });
      await isApart(await notified(-150));
    });

    test('stays everyday when it was entered so', () async {
      final debit = await record(card, -150, intent: 'everyday');

      expect(await waits(debit), isFalse);
      expect((await transfers()).single, [null, credit, 'outside']);
      expect((await feed()).current.everydaySpent!.minor, 15000);
    });

    for (final (name, isOwnTransfer) in [
      ('to the pot', false),
      ('between own accounts', true),
    ]) {
      test('that is called a transfer $name is its other side', () async {
        final debit = await record(card, -150);
        await applied(
          assign(
            debit,
            isOwnTransfer ? {'type': 'ownTransfer'} : toSavings(150),
            other: isOwnTransfer ? savings : null,
          ),
        );

        final [[from, to, answer]] = await transfers();
        expect([from, to], [debit, credit]);
        expect(answer, isNot('outside'));
        expect(await waits(debit), isFalse);
        expect((await numbers()).take(4), [150, 300, 150, 150]);
      });
    }

    test('is its other side only when the user says so', () async {
      final debit = await record(card, -150);
      await applied(assign(credit, toSavings(150, from: 'own')));

      expect(await transfers(), [
        [null, credit, 'own'],
      ]);
      expect(await waits(debit), isTrue);

      await applied(assign(debit, toSavings(150)));

      final [[from, to, answer]] = await transfers();
      expect([from, to], [debit, credit]);
      expect(answer, isNot('outside'));
      expect(await waits(debit), isFalse);
      expect((await numbers()).take(4), [150, 300, 150, 150]);
    });

    test('that is called an expense stays one', () async {
      final debit = await record(card, -150);
      await applied(assign(debit, {'type': 'largeOther'}));
      await applied(assign(credit, toSavings(150, from: 'own')));

      expect(await transfers(), [
        [null, credit, 'own'],
      ]);
    });
  });

  group('S-7k AC-200 there and back gives the same numbers, beside', () {
    /// The [gift], then its answer is changed and changed back. The [expense]
    /// stays what it was all the time.
    Future<void> thereAndBack(String gift, String expense, num euros) async {
      Future<Object?> spent() async => [
        (await feed()).current.everydaySpent,
        await waits(expense),
        await server.rows(
          'SELECT assignment::text, transfer_id::text FROM transactions '
          "WHERE id = '$expense'",
        ),
        await server.rows('SELECT allocation FROM periods ORDER BY id'),
      ];
      final before = await numbers();
      final expenseBefore = await spent();

      await applied(assign(gift, toSavings(euros, from: 'own')));
      expect(await spent(), expenseBefore);

      await applied(assign(gift, toSavings(euros, from: 'outside')));
      expect(await spent(), expenseBefore);
      expect(await numbers(), before);
      expect(await transfers(), [
        [null, gift, 'outside'],
      ]);
    }

    test('an everyday expense', () async {
      final credit = await gift(150);
      final expense = await record(card, -150, intent: 'everyday');
      expect((await feed()).current.everydaySpent!.minor, 15000);

      await thereAndBack(credit, expense, 150);
    });

    test('one that waits in the review', () async {
      final credit = await gift(500);
      final expense = await record(card, -500);
      expect(await waits(expense), isTrue);

      await thereAndBack(credit, expense, 500);
    });

    test('one of a closed period', () async {
      go('2027-02-15');
      await confirm('2027-02-15', 2400);
      go('2027-02-16');
      final credit = await gift(150);
      final expense =
          (await send('recordTransaction', {
                'accountId': card,
                'amount': _money(-150),
                'occurredAt': '2027-02-14T12:00:00Z',
                'intent': 'everyday',
              }))['transactionId']!
              as String;

      await thereAndBack(credit, expense, 150);
    });
  });

  test('S-7k a transfer by a rule is own until the user says else', () async {
    await send('saveTransferRule', {
      'toAccountId': savings,
      'amount': _money(300),
      'target': {'type': 'goal', 'itemId': trip},
    });
    final id = await record(savings, 300);
    expect((await numbers()).take(4), [300, 300, 300, 0]);

    await applied(assign(id, toSavings(300, from: 'outside')));

    expect(await numbers(), [300, 300, 0, 300, 4600, 2000]);
  });

  test('S-7k AC-200 what fills the pot leaves nothing to set aside', () async {
    await gift(350, pot: bike);
    expect(await numbers(bike), [350, 100, 0, 50, 4650, 2000]);

    await gift(50, pot: bike);
    expect(await numbers(bike), [400, 100, 0, 0, 4700, 2000]);

    go('2027-02-15');
    await confirm('2027-02-15', 2400);
    expect((await numbers(bike)).take(4), [400, 0, 0, 0]);
  });

  test('S-7k an addition to the contribution is not on top of it', () async {
    await gift(500);
    final [[period]] = await server.rows(
      "SELECT id::text FROM periods WHERE status = 'open'",
    );
    await send('setDeviation', {
      'periodId': period,
      'item': {'itemId': trip},
      'change': {'type': 'extraContribution', 'amount': _money(100)},
    });

    expect(await numbers(), [500, 400, 0, 400, 4500, 1900]);
  });

  test('S-7k AC-200 in a closed period nothing else changes', () async {
    final id = await gift(500);
    go('2027-02-15');
    await confirm('2027-02-15', 2400);
    go('2027-02-16');
    Future<Object?> closed() => server.rows(
      'SELECT id::text, status, allocation, rev FROM periods ORDER BY id',
    );
    Future<Object?> marks() =>
        server.rows('SELECT item_id::text, mark FROM item_marks ORDER BY 1');
    final before = [await closed(), await marks(), await numbers()];

    for (final from in ['own', 'outside']) {
      await applied(assign(id, toSavings(500, from: from)));
      expect([await closed(), await marks(), await numbers()], before);
    }
  });
}
