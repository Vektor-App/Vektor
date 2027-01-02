import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _nobody = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';

typedef Json = Map<String, Object?>;

Json _eur(num amount) => {'minor': (amount * 100).round(), 'currency': 'EUR'};

Json _czk(num amount) => {'minor': (amount * 100).round(), 'currency': 'CZK'};

/// A user with 1000 € on the card, 500 € in cash and 2000 Kč in a purse, and
/// payouts of 2000 € on the 15th. From 200 € and 3000 Kč a transaction is
/// large.
class _Trader {
  _Trader(this.server, this.login);

  final AuthHarness server;
  final String login;
  late final String token;
  late final String card;
  late final String cash;
  late final String purse;

  Future<void> start() async {
    await server.createUser(login, _password);
    token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'secondCurrency': 'CZK',
      'timeZone': 'Europe/Berlin',
      'modules': ['secondCurrency'],
      'thresholds': {'primary': _eur(200), 'second': _czk(3000)},
    });
    card = await account('Card', _eur(1000));
    cash = await account('Cash', _eur(500));
    purse = await account('Purse', _czk(2000));
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
    await add({
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _eur(2000)},
    });
    await send('updateSettings', {'setupStep': 'done'});
  }

  Future<Reply> command(String type, Json payload) =>
      server.command(token, type, payload);

  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  Future<String> account(String name, Json balance) async =>
      (await send('createAccount', {
            'name': name,
            'type': 'everyday',
            'currencyRole': balance['currency'] == 'EUR' ? 'primary' : 'second',
            'balance': balance,
          }))['accountId']!
          as String;

  Future<void> add(Json data) => send('addPlanItem', {
    'kind': data['type'],
    'data': data,
    'effectiveFrom': '2026-12-24',
  });

  Future<Reply> turn({required bool isOn}) => command('updateSettings', {
    'module': {'name': 'secondCurrency', 'isOn': isOn},
  });

  /// 400 € for 9000 Kč on the day of now.
  Json exchange({Json? from, Json? to, Json more = const {}}) => {
    'from': {'accountId': card, 'amount': _eur(400), ...?from},
    'to': {'accountId': purse, 'amount': _czk(9000), ...?to},
    'date': '${server.clock.now()}'.substring(0, 10),
    ...more,
  };

  /// The id of the exchange and of its two transactions.
  Future<(String, String, String)> trade([Json? payload]) async {
    // The balances of the accounts are of before it.
    server.clock.advance(const Duration(minutes: 1));
    final id =
        (await send('recordExchange', payload ?? exchange()))['exchangeId']!
            as String;
    final [[from, to]] = await server.rows(
      "SELECT from_tx::text, to_tx::text FROM exchanges WHERE id = '$id'",
    );

    return (id, from! as String, to! as String);
  }

  /// The id of the new transaction, entered by hand.
  Future<String> record(
    String accountId,
    Json amount, {
    Json? purpose,
    String intent = 'review',
  }) async {
    server.clock.advance(const Duration(minutes: 1));

    return (await send('recordTransaction', {
          'accountId': accountId,
          'amount': amount,
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': intent,
          'assignment': ?purpose,
        }))['transactionId']!
        as String;
  }

  Future<Reply> notify(
    String ref,
    Json amount, {
    bool isHold = false,
    String? key,
  }) => command('recordNotification', {
    'sourceRef': ref,
    'notificationKey': key == null ? ref.replaceAll('-', '') * 2 : key * 64,
    'package': 'com.example.${amount['currency'] == 'EUR' ? 'bank' : 'purse'}',
    'postedAt': server.clock.now().toIso8601String(),
    'parsed': {'amount': amount, 'isHold': isHold, 'balanceKind': 'available'},
  });

  /// The id of a transaction of the card or the purse that a phone has caught.
  Future<String> notified(
    Json amount, {
    bool isHold = false,
    String? key,
  }) async {
    server.clock.advance(const Duration(minutes: 1));
    final ref = server.random.uuid();
    final reply = await notify(ref, amount, isHold: isHold, key: key);
    expect(reply.status, 200, reason: '${reply.json}');
    final [[id]] = await server.rows(
      "SELECT id::text FROM transactions WHERE source_ref = '$ref'",
    );

    return id! as String;
  }

  Future<void> addSources() async {
    for (final (app, accountId) in [('bank', card), ('purse', purse)]) {
      await send('saveNotificationSource', {
        'package': 'com.example.$app',
        'appLabel': app,
        'accountId': accountId,
        'silenceDays': 3,
        'warningHidden': false,
      });
    }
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

  /// As "1000 EUR", the archived ones are not there.
  Future<List<String>> balances() async => [
    for (final BalanceView(:available) in (await feed()).current.balances)
      '${available.minor / 100} ${available.currency.code}',
  ];

  /// "from, to, date, both transactions are there".
  Future<List<List<Object?>>> exchanges() => server.rows('''
    SELECT from_amount, to_amount, e.date::text,
      from_tx IS NOT NULL AND to_tx IS NOT NULL
    FROM exchanges e JOIN users u ON u.id = e.user_id
    WHERE u.login = '$login' ORDER BY e.date, from_amount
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
  late _Trader anna;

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
  Json of(String id) => {'transactionId': id};
  Json exchangeOf(String id) => {'type': 'exchange', 'exchangeId': id};

  setUp(() async {
    server = await AuthHarness.start();
    server.clock.advance(const Duration(hours: 12));
    anna = _Trader(server, 'anna');
    await anna.start();
    addTearDown(anna.syncAll);
  });

  group('S-22a: AC-44: the second currency is kept apart', () {
    test('an exchange is one event with both amounts', () async {
      final before = await anna.feed();
      final (id, from, to) = await anna.trade();
      final after = await anna.feed();

      // 9000 for 400 is 22.5, and nothing has rounded it.
      expect(await anna.exchanges(), [
        [40000, 900000, '2026-12-24', true],
      ]);
      expect(await anna.purposeOf(from), exchangeOf(id));
      expect(await anna.purposeOf(to), exchangeOf(id));
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '11000.0 CZK']);
      // Neither an expense nor income.
      expect(after.current.everydaySpent, before.current.everydaySpent);
      expect(after.current.reviewCount, 0);
      expect(
        before.canSpend.untilPayout.minor - after.canSpend.untilPayout.minor,
        40000,
      );
      // Only the money of the first currency has become less.
      List<int> free(FeedView feed) => [
        for (final payout in feed.payouts) payout.freeBalance.usual.minor,
      ];
      expect(free(after), [for (final amount in free(before)) amount - 40000]);
    });

    test('its accounts are in no number', () async {
      Json without(FeedView feed) => {
        ...feed.toJson(),
        'rev': null,
        'current': {...feed.current.toJson(), 'balances': null},
      };
      final before = without(await anna.feed());

      await anna.account('Drawer', _czk(500000));
      await anna.record(anna.purse, _czk(-1000), intent: 'everyday');
      await anna.record(
        anna.purse,
        _czk(-50000),
        purpose: {'type': 'largeOther'},
      );

      expect(without(await anna.feed()), before);
      expect(await anna.balances(), [
        '1000.0 EUR',
        '500.0 EUR',
        '500000.0 CZK',
        '-49000.0 CZK',
      ]);
    });

    test('back into the first currency', () async {
      await anna.trade({
        'from': {'accountId': anna.purse, 'amount': _czk(1800)},
        'to': {'accountId': anna.cash, 'amount': _eur(80)},
        'date': '2026-12-24',
      });

      expect(await anna.balances(), ['1000.0 EUR', '580.0 EUR', '200.0 CZK']);
      expect(await anna.exchanges(), [
        [180000, 8000, '2026-12-24', true],
      ]);
    });
  });

  group('S-22b: AC-107: transactions that are already there', () {
    test('both sides become one event', () async {
      final from = await anna.record(anna.card, _eur(-400));
      final to = await anna.record(anna.purse, _czk(9000));
      expect((await anna.feed()).current.reviewCount, 2);
      final before = await anna.balances();

      final (id, debit, credit) = await anna.trade(
        anna.exchange(
          from: of(from),
          to: of(to),
          more: {'expectStatus': 'waiting'},
        ),
      );

      expect((debit, credit), (from, to));
      expect(await anna.purposeOf(from), exchangeOf(id));
      expect(await anna.purposeOf(to), exchangeOf(id));
      expect(await anna.balances(), before);
      expect((await anna.feed()).current.reviewCount, 0);
    });

    test('of one side the other amount is needed', () async {
      final from = await anna.record(anna.card, _eur(-400));

      await refused(
        () => anna.command(
          'recordExchange',
          anna.exchange(from: of(from), to: {'amount': null}),
        ),
        'exchangeNeedsBothAmounts',
        isEmpty,
      );

      final (_, debit, credit) = await anna.trade(
        anna.exchange(from: of(from)),
      );
      expect(debit, from);
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '11000.0 CZK']);
      // The new side is of the same moment.
      expect(
        await server.rows(
          'SELECT count(DISTINCT occurred_at) FROM transactions '
          "WHERE id IN ('$debit', '$credit')",
        ),
        [
          [1],
        ],
      );
    });

    test('two devices make one of them', () async {
      final from = await anna.record(anna.card, _eur(-400));
      final payload = anna.exchange(
        from: of(from),
        more: {'expectStatus': 'waiting'},
      );
      final replies = await Future.wait([
        for (var i = 0; i < 2; i++) anna.command('recordExchange', payload),
      ]);

      expect([for (final reply in replies) reply.status]..sort(), [200, 422]);
      expect(
        replies.singleWhere((reply) => reply.status == 422),
        isError(422, 'alreadyReviewed'),
      );
      expect(await anna.exchanges(), hasLength(1));
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '11000.0 CZK']);
    });

    test('one that another device has decided is not asked again', () async {
      final from = await anna.record(anna.card, _eur(-400));
      await anna.send('assign', {
        ...of(from),
        'assignment': {'type': 'largeOther'},
      });

      await refused(
        () => anna.command(
          'recordExchange',
          anna.exchange(from: of(from), more: {'expectStatus': 'waiting'}),
        ),
        'alreadyReviewed',
      );

      // From the page of the transaction it is another answer.
      final (id, _, _) = await anna.trade(anna.exchange(from: of(from)));
      expect(await anna.purposeOf(from), exchangeOf(id));
    });

    test('the refusal names what is decided already', () async {
      final from = await anna.record(anna.card, _eur(-400));
      final to = await anna.record(anna.purse, _czk(9000));
      final payload = anna.exchange(
        from: of(from),
        to: of(to),
        more: {'expectStatus': 'waiting'},
      );
      final decided = <String>[];

      for (final (id, type) in [(to, 'otherIncome'), (from, 'largeOther')]) {
        await anna.send('assign', {
          ...of(id),
          'assignment': {'type': type},
        });
        decided.add(id);
        await refused(
          () => anna.command('recordExchange', payload),
          'alreadyReviewed',
          {'list': unorderedEquals(decided)},
        );
      }
    });

    for (final isDebit in [true, false]) {
      test('a hidden debt is not taken off '
          '${isDebit ? 'what I gave' : 'what I received'}', () async {
        await anna.send('updateSettings', {
          'module': {'name': 'debts', 'isOn': true},
        });
        final person = (await anna.send('saveCounterparty', {
          'name': 'Robin',
        }))['counterpartyId'];
        final id = await anna.record(anna.card, _eur(isDebit ? -400 : 400));
        await anna.send('recordDebt', {
          'counterpartyId': person,
          'kind': isDebit ? 'lent' : 'borrowed',
          'amount': _eur(400),
          'date': '2026-12-24',
          ...of(id),
        });
        final purpose = await anna.purposeOf(id);
        await anna.send('updateSettings', {
          'module': {'name': 'debts', 'isOn': false},
        });

        await refused(
          () => anna.command(
            'recordExchange',
            isDebit
                ? anna.exchange(from: of(id))
                : anna.exchange(
                    from: {'accountId': anna.purse, 'amount': _czk(9000)},
                    to: {
                      'accountId': anna.card,
                      'amount': _eur(400),
                      ...of(id),
                    },
                  ),
          ),
          'moduleDisabled',
          {'module': 'debts'},
        );

        expect(await anna.purposeOf(id), purpose);
        expect(
          await server.rows('SELECT transaction_id::text FROM debt_records'),
          [
            [id],
          ],
        );
      });
    }

    test('an answer that was lost is given again', () async {
      final id = server.random.uuid();
      server.clock.advance(const Duration(minutes: 1));
      Future<Reply> trade() =>
          server.command(anna.token, 'recordExchange', anna.exchange(), id: id);
      final first = await trade();

      expect(first.status, 200);
      expect((await trade()).json, first.json);
      expect(await anna.exchanges(), hasLength(1));
    });
  });

  group('S-22c: AC-136: an exchange entered by hand', () {
    test('of an earlier day is of its noon', () async {
      days(3);
      await anna.trade({...anna.exchange(), 'date': '2026-12-25'});

      expect(await anna.exchanges(), [
        [40000, 900000, '2026-12-25', true],
      ]);
    });

    test('without an amount or an account it is not written', () async {
      for (final side in ['from', 'to']) {
        await refused(
          () => anna.command('recordExchange', {
            ...anna.exchange(),
            side: {'accountId': side == 'from' ? anna.card : anna.purse},
          }),
          'exchangeNeedsBothAmounts',
          isEmpty,
        );
        await refused(
          () => anna.command('recordExchange', {
            ...anna.exchange(),
            side: {'amount': _eur(1)},
          }),
          'invalidPayload',
          field('$side.accountId'),
        );
      }
    });
  });

  test('S-22d: AC-193: uneven amounts are stored exactly', () async {
    final (id, _, _) = await anna.trade(
      anna.exchange(to: {'amount': _czk(9001)}),
    );

    expect(await anna.exchanges(), [
      [40000, 900100, '2026-12-24', true],
    ]);
    final batch = _Trader._read(await server.sync(anna.token));
    final row = batch.changes
        .singleWhere((change) => change.entity == 'exchanges')
        .row!;
    expect(row['id'], id);
    expect((row['from_amount'], row['to_amount']), (40000, 900100));
    expect(row['history'], isEmpty);
  });

  test('what cannot be an exchange writes nothing', () async {
    final expense = await anna.record(anna.card, _eur(-300));
    final taken = await anna.record(anna.card, _eur(-250));
    await anna.trade(anna.exchange(from: {...of(taken), 'amount': _eur(250)}));
    final old = await anna.account('Old', _czk(0));
    await anna.send('archiveAccount', {
      'accountId': old,
      'balanceConfirmed': true,
    });

    for (final (payload, code, params) in [
      (anna.exchange(to: {'accountId': _nobody}), 'notFound', isEmpty),
      (anna.exchange(to: {'accountId': old}), 'notFound', isEmpty),
      (anna.exchange(from: of(_nobody)), 'notFound', isEmpty),
      (
        anna.exchange(to: {'amount': _eur(9000)}),
        'invalidPayload',
        field('to.amount'),
      ),
      (
        anna.exchange(to: {'accountId': anna.cash, 'amount': _eur(400)}),
        'invalidPayload',
        field('to.accountId'),
      ),
      (anna.exchange(more: {'date': '2026-12-25'}), 'futureDate', isEmpty),
      (
        anna.exchange(from: of(expense)),
        'invalidPayload',
        field('from.amount'),
      ),
      (
        anna.exchange(
          from: {...of(expense), 'accountId': anna.cash, 'amount': _eur(300)},
        ),
        'invalidPayload',
        field('from.accountId'),
      ),
      (
        anna.exchange(
          from: {...of(expense), 'amount': _eur(300)},
          more: {'date': '2026-12-23'},
        ),
        'invalidPayload',
        field('date'),
      ),
      (
        {
          'from': {'accountId': anna.purse, 'amount': _czk(9000)},
          'to': {'accountId': anna.card, 'amount': _eur(300), ...of(expense)},
          'date': '2026-12-24',
        },
        'invalidPayload',
        field('to.transactionId'),
      ),
      (
        anna.exchange(from: {...of(taken), 'amount': _eur(250)}),
        'alreadyReviewed',
        {
          'list': [taken],
        },
      ),
    ]) {
      await refused(
        () => anna.command('recordExchange', payload),
        code,
        params,
      );
    }

    // Only `RecordExchange` makes one.
    final [[id]] = await server.rows('SELECT id::text FROM exchanges');
    await refused(
      () => anna.command('assign', {
        ...of(expense),
        'assignment': exchangeOf('$id'),
      }),
      'invalidPayload',
      field('assignment'),
    );
    await refused(
      () => anna.command('recordTransaction', {
        'accountId': anna.card,
        'amount': _eur(-10),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
        'assignment': exchangeOf('$id'),
      }),
      'invalidPayload',
      field('assignment'),
    );
  });

  test('a user does not reach the exchanges of another one', () async {
    final boris = _Trader(server, 'boris');
    await boris.start();
    final expense = await boris.record(boris.card, _eur(-400));
    final (_, from, to) = await boris.trade();

    for (final (type, payload) in [
      ('recordExchange', anna.exchange(from: {'accountId': boris.card})),
      ('recordExchange', anna.exchange(to: {'accountId': boris.purse})),
      ('recordExchange', anna.exchange(from: of(expense))),
      (
        'editTransaction',
        {
          ...of(from),
          'otherSideId': to,
          'amount': _eur(-1),
          'otherAmount': _czk(1),
        },
      ),
      ('deleteTransaction', {...of(from), 'otherSideId': to}),
    ]) {
      await refused(() => anna.command(type, payload), 'notFound');
    }

    expect(await boris.exchanges(), hasLength(1));
  });

  group('an exchange', () {
    Json edit(String id, String other, [Json changes = const {}]) => {
      ...of(id),
      'otherSideId': other,
      ...changes,
    };

    test('corrected needs both amounts, and keeps what was', () async {
      final (id, from, to) = await anna.trade();
      final since = (await anna.feed()).rev;

      for (final changes in [
        {'amount': _eur(-390)},
        {'otherAmount': _czk(8800)},
        <String, Object?>{},
      ]) {
        await refused(
          () => anna.command('editTransaction', edit(from, to, changes)),
          'exchangeNeedsBothAmounts',
          isEmpty,
        );
      }

      await anna.send(
        'editTransaction',
        edit(from, to, {'amount': _eur(-400), 'otherAmount': _czk(8800)}),
      );

      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '10800.0 CZK']);
      expect(await anna.exchanges(), [
        [40000, 880000, '2026-12-24', true],
      ]);
      final batch = _Trader._read(await server.sync(anna.token, since: since));
      final row = batch.changes
          .singleWhere((change) => change.entity == 'exchanges')
          .row!;
      expect(row['id'], id);
      expect(row['history'], [
        {
          'at': isA<String>(),
          'was': {'from': _eur(400), 'to': _czk(9000)},
          'became': {'from': _eur(400), 'to': _czk(8800)},
        },
      ]);

      // The first correction stays when there is another one.
      await anna.send(
        'editTransaction',
        edit(from, to, {'amount': _eur(-390), 'otherAmount': _czk(8800)}),
      );
      final [[history]] = await server.rows('SELECT history FROM exchanges');
      expect(
        [for (final change in history! as List) (change as Json)['became']],
        [
          {'from': _eur(400), 'to': _czk(8800)},
          {'from': _eur(390), 'to': _czk(8800)},
        ],
      );
    });

    test('is corrected from its other side, with the day and the '
        'accounts', () async {
      final (_, from, to) = await anna.trade();
      final drawer = await anna.account('Drawer', _czk(0));
      days(2);

      await anna.send(
        'editTransaction',
        edit(to, from, {
          'amount': _czk(9200),
          'otherAmount': _eur(-410),
          'accountId': drawer,
          'otherAccountId': anna.cash,
          'date': '2026-12-25',
        }),
      );

      expect(await anna.exchanges(), [
        [41000, 920000, '2026-12-25', true],
      ]);
      expect(await anna.balances(), [
        '1000.0 EUR',
        '90.0 EUR',
        '9200.0 CZK',
        '2000.0 CZK',
      ]);
    });

    for (final (name, isFromDebit) in [('gave', true), ('received', false)]) {
      test('of two days comes to the one of what $name', () async {
        final from = await anna.record(anna.card, _eur(-400));
        days(2);
        final to = await anna.record(anna.purse, _czk(9000));
        // The day is of the side in the primary currency.
        await anna.trade(
          anna.exchange(
            from: of(from),
            to: of(to),
            more: {'date': '2026-12-24'},
          ),
        );
        final day = isFromDebit ? '2026-12-24' : '2026-12-26';

        await anna.send(
          'editTransaction',
          isFromDebit
              ? edit(from, to, {
                  'amount': _eur(-400),
                  'otherAmount': _czk(9000),
                  'date': day,
                })
              : edit(to, from, {
                  'amount': _czk(9000),
                  'otherAmount': _eur(-400),
                  'date': day,
                }),
        );

        expect(await anna.exchanges(), [
          [40000, 900000, day, true],
        ]);
        expect(
          await server.rows(
            'SELECT DISTINCT occurred_on::text FROM transactions',
          ),
          [
            [day],
          ],
        );
      });
    }

    test('stays between the two currencies', () async {
      final (_, from, to) = await anna.trade();
      const both = {'amount': 1, 'otherAmount': 1};
      final amounts = {
        ...both,
        'amount': _eur(-400),
        'otherAmount': _czk(9000),
      };

      for (final (changes, code, params) in [
        (
          {...amounts, 'otherAccountId': anna.card, 'otherAmount': _eur(9000)},
          'invalidPayload',
          field('otherAccountId'),
        ),
        (
          {...amounts, 'otherAmount': _eur(9000)},
          'invalidPayload',
          field('otherAmount'),
        ),
        (
          {...amounts, 'otherAmount': _czk(-9000)},
          'invalidPayload',
          field('otherAmount'),
        ),
        ({...amounts, 'otherAmount': _czk(0)}, 'zeroAmount', isEmpty),
        ({...amounts, 'otherAccountId': _nobody}, 'notFound', isEmpty),
        (
          {...amounts, 'accountId': anna.purse, 'amount': _czk(-400)},
          'invalidPayload',
          field('accountId'),
        ),
      ]) {
        await refused(
          () => anna.command('editTransaction', edit(from, to, changes)),
          code,
          params,
        );
      }

      final expense = await anna.record(anna.card, _eur(-10));
      await refused(
        () => anna.command('editTransaction', {
          ...of(expense),
          'otherAmount': _czk(1),
        }),
        'invalidPayload',
        field('otherAmount'),
      );
    });

    test('is deleted with both sides', () async {
      final (_, from, to) = await anna.trade();

      await refused(
        () => anna.command('deleteTransaction', of(from)),
        'invalidPayload',
        field('otherSideId'),
      );
      await anna.send('deleteTransaction', edit(from, to));

      expect(await anna.exchanges(), isEmpty);
      expect(await anna.balances(), ['1000.0 EUR', '500.0 EUR', '2000.0 CZK']);
      expect((await anna.feed()).current.reviewCount, 0);
    });

    for (final isUndone in [true, false]) {
      test('is taken apart when a side is '
          '${isUndone ? 'for nothing' : 'for something else'}', () async {
        // Neither side is large.
        final (id, from, to) = await anna.trade(
          anna.exchange(from: {'amount': _eur(40)}, to: {'amount': _czk(900)}),
        );
        final before = await anna.balances();

        await (isUndone
            ? anna.send('unassign', {...of(from), 'assignment': exchangeOf(id)})
            : anna.send('assign', {
                ...of(from),
                'assignment': {'type': 'largeOther'},
              }));

        expect(await anna.exchanges(), isEmpty);
        expect(await anna.purposeOf(to), isNull);
        // Its money has come, so the user says from where.
        expect(await anna.waits(to), isTrue);
        expect(await anna.waits(from), isFalse);
        expect(await anna.balances(), before);
      });
    }

    test('stays as it is with an archived account', () async {
      final (id, from, to) = await anna.trade();
      await anna.send('archiveAccount', {
        'accountId': anna.purse,
        'balanceConfirmed': true,
      });

      for (final (type, payload) in [
        ('unassign', {...of(from), 'assignment': exchangeOf(id)}),
        (
          'assign',
          {
            ...of(from),
            'assignment': {'type': 'largeOther'},
          },
        ),
      ]) {
        await refused(
          () => anna.command(type, payload),
          'invalidPayload',
          field('transactionId'),
        );
      }

      await anna.send('restoreArchived', {'kind': 'account', 'id': anna.purse});
      await anna.send('unassign', {...of(from), 'assignment': exchangeOf(id)});
      expect(await anna.waits(to), isTrue);
    });
  });

  group('a side that may be known from the bank', () {
    /// Entered by hand after the bank has told the expense.
    Future<(String, String)> twice() async {
      await anna.addSources();
      final first = await anna.notified(_eur(-400));
      final (id, later, _) = await anna.trade();
      expect(later, isNot(first));
      expect(await anna.waits(later), isTrue);
      expect(await anna.exchanges(), hasLength(1));

      return (first, id);
    }

    test('is one with it, and apart again', () async {
      final (first, id) = await twice();
      await anna.decide('merge');
      expect(await anna.purposeOf(first), exchangeOf(id));
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '11000.0 CZK']);
      expect((await anna.feed()).current.reviewCount, 0);
      expect(await server.rows('SELECT from_tx::text FROM exchanges'), [
        [first],
      ]);

      final [[later]] = await server.rows(
        'SELECT id::text FROM transactions WHERE merged_into IS NOT NULL',
      );
      await anna.send('unmerge', {'transactionId': later});
      expect(await anna.purposeOf('$later'), exchangeOf(id));
      expect(await anna.purposeOf(first), isNull);
      expect(await anna.waits(first), isTrue);
      expect(await anna.exchanges(), hasLength(1));
    });

    test('is another one', () async {
      final (first, id) = await twice();
      await anna.decide('different');

      expect(await anna.purposeOf(first), isNull);
      expect(await anna.exchanges(), hasLength(1));
      expect(await anna.balances(), ['200.0 EUR', '500.0 EUR', '11000.0 CZK']);
      expect(id, isNotEmpty);
    });

    test('is for what the first one is for', () async {
      final (first, _) = await twice();
      await anna.send('assign', {
        ...of(first),
        'assignment': {'type': 'largeOther'},
      });
      await anna.decide('merge');

      expect(await anna.exchanges(), isEmpty);
      expect(await anna.purposeOf(first), {'type': 'largeOther'});
      final [[other]] = await server.rows(
        "SELECT id::text FROM transactions WHERE account_id = '${anna.purse}'",
      );
      expect(await anna.purposeOf('$other'), isNull);
      expect(await anna.waits('$other'), isTrue);
    });

    test('stays in its currency while it waits', () async {
      await twice();
      final [[later, _]] = await server.rows(
        'SELECT from_tx::text, to_tx::text FROM exchanges',
      );

      await refused(
        () => anna.command('editTransaction', {
          ...of('$later'),
          'accountId': anna.purse,
          'amount': _czk(-400),
        }),
        'invalidPayload',
        field('accountId'),
      );
    });

    for (final isMoved in [true, false]) {
      test('${isMoved ? 'is moved' : 'becomes an inflow'} when its exchange is '
          'taken apart', () async {
        await twice();
        final [[later, other]] = await server.rows(
          'SELECT from_tx::text, to_tx::text FROM exchanges',
        );
        await anna.send('assign', {
          ...of('$other'),
          'assignment': {'type': 'otherIncome'},
        });
        expect(await anna.exchanges(), isEmpty);

        await anna.send('editTransaction', {
          ...of('$later'),
          if (isMoved) 'accountId': anna.purse,
          'amount': isMoved ? _czk(-400) : _eur(400),
        });
        expect(
          await server.rows(
            'SELECT account_id::text, amount FROM transactions '
            "WHERE id = '$later'",
          ),
          [
            if (isMoved) [anna.purse, -40000] else [anna.card, 40000],
          ],
        );
      });
    }

    test('takes the amount of the bank', () async {
      await anna.addSources();
      final (_, from, _) = await anna.trade();
      final hold = await anna.notified(_eur(-400), isHold: true, key: 'b');
      expect(hold, isNot(from));
      await anna.decide('merge');
      server.clock.advance(const Duration(minutes: 5));
      expect(
        (await anna.notify(
          server.random.uuid(),
          _eur(-399.5),
          key: 'b',
        )).status,
        200,
      );

      final [[fromAmount, _, _, _]] = await anna.exchanges();
      final [[counted]] = await server.rows(
        "SELECT -amount FROM transactions WHERE id = '$from'",
      );
      expect(fromAmount, counted);
    });
  });

  group('a hold', () {
    Future<(String, String, String)> held() async {
      await anna.addSources();
      final hold = await anna.notified(_eur(-400), isHold: true);

      return anna.trade(anna.exchange(from: of(hold)));
    }

    test('that is cancelled leaves the other side', () async {
      final (_, hold, to) = await held();
      await anna.send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await anna.exchanges(), isEmpty);
      expect(await anna.waits(to), isTrue);
      expect(await anna.balances(), ['1000.0 EUR', '500.0 EUR', '11000.0 CZK']);
    });

    for (final (size, amount) in [('small', 40), ('large', 400)]) {
      test('that is $size ${size == 'large' ? 'waits' : 'does not wait'} when '
          'the other side is for something else', () async {
        await anna.addSources();
        final hold = await anna.notified(_eur(-amount), isHold: true);
        final (_, _, to) = await anna.trade(
          anna.exchange(from: {...of(hold), 'amount': _eur(amount)}),
        );
        await anna.send('assign', {
          ...of(to),
          'assignment': {'type': 'otherIncome'},
        });

        expect(await anna.exchanges(), isEmpty);
        expect(await anna.purposeOf(hold), isNull);
        expect(await anna.waits(hold), size == 'large');
      });
    }

    test('that is deleted leaves the other side', () async {
      final (_, hold, to) = await held();
      await anna.send('deleteTransaction', {...of(hold), 'otherSideId': to});

      expect(await anna.exchanges(), isEmpty);
      expect(await anna.waits(to), isTrue);
    });

    test('is not corrected', () async {
      final (_, hold, to) = await held();

      await refused(
        () => anna.command('editTransaction', {
          ...of(hold),
          'otherSideId': to,
          'amount': _eur(-390),
          'otherAmount': _czk(9000),
        }),
        'invalidPayload',
        field('transactionId'),
      );
    });
  });

  group('S-25b: AC-133: the module is off', () {
    test('its accounts are hidden, and nothing of them is lost', () async {
      await anna.addSources();
      await anna.trade();
      final waiting = await anna.record(anna.purse, _czk(-5000));
      expect((await anna.feed()).current.reviewCount, 1);

      expect((await anna.turn(isOn: false)).status, 200);
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR']);
      final off = await anna.feed();
      expect(off.current.reviewCount, 0);
      expect(off.canSpend.untilPayout.minor, 110000);

      // Recorded all the same, and it is no expense of the first currency.
      final caught = await anna.notified(_czk(-700));
      final after = await anna.feed();
      expect(after.canSpend.untilPayout, off.canSpend.untilPayout);
      expect(after.current.everydaySpent, off.current.everydaySpent);
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR']);

      expect((await anna.turn(isOn: true)).status, 200);
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '5300.0 CZK']);
      expect((await anna.feed()).current.reviewCount, 1);
      expect(await anna.waits(waiting), isTrue);
      expect(await anna.exchanges(), hasLength(1));
      expect(
        await server.rows(
          "SELECT amount FROM transactions WHERE id = '$caught'",
        ),
        [
          [-70000],
        ],
      );
    });

    test('nothing of them can be changed', () async {
      final (id, from, to) = await anna.trade();
      final empty = await anna.account('Empty', _czk(0));
      final old = await anna.account('Old', _czk(0));
      await anna.send('archiveAccount', {
        'accountId': old,
        'balanceConfirmed': true,
      });
      await anna.turn(isOn: false);
      final sides = {...of(from), 'otherSideId': to};

      for (final (type, payload) in [
        ('recordExchange', anna.exchange()),
        ('recordExchange', anna.exchange(to: {'amount': null})),
        ('editTransaction', {...sides, 'amount': _eur(-1)}),
        ('deleteTransaction', sides),
        ('unassign', {...of(from), 'assignment': exchangeOf(id)}),
        (
          'assign',
          {
            ...of(from),
            'assignment': {'type': 'largeOther'},
          },
        ),
      ]) {
        await refused(() => anna.command(type, payload), 'moduleDisabled', {
          'module': 'secondCurrency',
        });
      }

      for (final (type, payload) in [
        ('archiveAccount', {'accountId': empty, 'balanceConfirmed': true}),
        ('deleteAccount', {'accountId': empty}),
        ('restoreArchived', {'kind': 'account', 'id': old}),
      ]) {
        await refused(
          () => anna.command(type, payload),
          'secondCurrencyModuleOff',
        );
      }
    });

    test('a hold of an exchange that is posted stays in it', () async {
      await anna.addSources();
      final hold = await anna.notified(_eur(-400), isHold: true, key: 'b');
      await anna.trade(anna.exchange(from: of(hold)));
      await anna.turn(isOn: false);

      await anna.notified(_eur(-400), key: 'b');
      await anna.turn(isOn: true);

      expect(await anna.exchanges(), [
        [40000, 900000, '2026-12-24', true],
      ]);
      // The posting is not one more expense.
      expect(await anna.balances(), ['600.0 EUR', '500.0 EUR', '11000.0 CZK']);
    });
  });

  test('the export has them, and they go with the account', () async {
    final (id, _, _) = await anna.trade();

    final file = await server.request('GET', '/v1/export', token: anna.token);
    expect(file.json!['exchanges'], [
      allOf(
        containsPair('id', id),
        containsPair('from_amount', 40000),
        containsPair('to_amount', 900000),
      ),
    ]);

    final other = _Trader(server, 'boris');
    await other.start();
    await other.trade();
    expect((await server.deleteMe(other.token, _password)).status, 204);
    expect(await server.rows('SELECT id::text FROM exchanges'), [
      [id],
    ]);
  });
}
