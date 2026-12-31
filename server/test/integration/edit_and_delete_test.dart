import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/migrator.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

typedef Json = Map<String, Object?>;

/// What the user sees in the feed, in euros.
typedef Numbers = Map<String, Object?>;

/// A transaction with the other side of its transfer.
typedef Sides = (String, String?);

Json _money(num euros) => {'minor': (euros * 100).round(), 'currency': 'EUR'};

Json _koruna(num amount) => {
  'minor': (amount * 100).round(),
  'currency': 'CZK',
};

num _eur(Money amount) => amount.minor / 100;

const _people = {'type': 'peopleUnexpected'};
const _largeOther = {'type': 'largeOther'};
const _otherIncome = {'type': 'otherIncome'};
const _own = {'type': 'ownTransfer'};
const _cushion = {'type': 'cushion'};
const _fromCushion = {'type': 'fromCushion', 'reason': 'The car'};

Json _pot(String id) => {'type': 'goal', 'itemId': id};

Json _fromGoal(String id) => {'type': 'fromGoal', 'goalId': id};

Json _event(String id) => {'type': 'eventSpend', 'itemId': id};

Json _toSavings(List<(Json, num)> splits) => {
  'type': 'toSavings',
  'splits': [
    for (final (target, euros) in splits)
      {'target': target, 'amount': _money(euros)},
  ],
};

/// What a user has: an open period from 2027-02-15 with a line of 300 and 100 in
/// the reserve, after a closed one with an expense of 200 for people.
class _Household {
  _Household(this.server, this.login);

  final AuthHarness server;
  final String login;
  late final String token;
  late final String card;
  late final String cash;
  late final String box;
  late final String trip;
  late final String bike;
  late final String cushion;
  late final String birthday;
  late final String rent;
  late final String line;
  late final String payout;
  late final String inflow;

  /// Of the second currency, see [traded].
  String? purse;

  /// Of the closed period, for people.
  late final String gift;
  num given = 200;

  Future<void> start() async {
    await server.createUser(login, _password);
    token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'thresholds': {'primary': _money(200)},
      'modules': ['debts'],
    });
    card = await account('Card', 'everyday', 1000);
    cash = await account('Cash', 'everyday', 500);
    box = await account('Box', 'savings', 2000);
    await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
    await add({
      'type': 'expectedIncome',
      for (final kind in ['usual', 'cautious'])
        kind: {'type': 'incomeAmount', 'value': _money(2000)},
    });
    line = await add({'type': 'peopleLine', 'amount': _money(300)});
    trip = await add(_goal('Trip'), opening: 600);
    bike = await add(_goal('Bike'), opening: 50);
    cushion = await add({
      'type': 'cushion',
      'accountId': box,
      'size': _money(500),
      'contribution': _money(0),
    }, opening: 500);
    birthday = await add({
      'type': 'yearlyEvent',
      'name': 'Birthday',
      'date': '2027-03-10',
      'amount': _money(300),
      'repeats': false,
    });
    rent = await add({
      'type': 'mandatoryPayment',
      'name': 'Rent',
      'amount': _money(300),
      'frequency': {'type': 'everyPeriod', 'day': 25},
      'accountId': card,
    });
    await send('updateSettings', {'setupStep': 'done'});
  }

  Json _goal(String name) => {
    'type': 'goal',
    'name': name,
    'accountId': box,
    'target': _money(5000),
    'kind': 'asap',
    'contribution': _money(0),
  };

  Future<void> closeFirst() async => pay('2027-01-15');

  Future<void> closeSecond() async {
    inflow = await record(2000);
    payout = await pay('2027-02-15', transactionId: inflow);
  }

  Future<String> pay(String date, {String? transactionId}) async {
    final result = await send('confirmPayout', {
      'expectedDate': date,
      'amount': _money(2000),
      'actualDate': date,
      'transactionId': ?transactionId,
      'closingMarks': <Object?>[],
    });

    return (result! as Json)['payoutId']! as String;
  }

  Future<Reply> command(String type, Json payload) =>
      server.command(token, type, payload);

  Future<Object?> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return reply.json!['result'];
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

  Future<String> add(Json data, {num? opening}) async {
    final result = await send('addPlanItem', {
      'kind': data['type'],
      'data': data,
      'effectiveFrom': '2026-12-24',
      if (opening != null) 'opening': _money(opening),
    });

    return (result! as Json)['itemId']! as String;
  }

  /// The id of the new transaction, entered by hand.
  Future<String> record(
    num euros, {
    String? on,
    String? at,
    Json? purpose,
    String? other,
    String intent = 'review',
  }) async {
    final result = await send('recordTransaction', {
      'accountId': on ?? card,
      'amount': _money(euros),
      'occurredAt': at ?? server.clock.now().toIso8601String(),
      'intent': intent,
    });
    final id = (result! as Json)['transactionId']! as String;

    if (purpose != null) {
      await send('assign', {
        'transactionId': id,
        'assignment': purpose,
        'otherAccountId': ?other,
      });
    }

    return id;
  }

  /// The same, caught by a phone.
  Future<String> notified(
    num euros, {
    Json? purpose,
    bool isHold = false,
    num? balance,
    String? at,
  }) async {
    await send('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'accountId': card,
      'silenceDays': 3,
      'warningHidden': false,
    });
    final ref = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': ref.replaceAll('-', '') * 2,
      'package': 'com.example.bank',
      'postedAt': at ?? server.clock.now().toIso8601String(),
      'parsed': {
        'amount': _money(euros),
        'isHold': isHold,
        'balanceKind': 'available',
        if (balance != null) 'balance': _money(balance),
      },
    });
    final [[id]] = await server.rows(
      "SELECT id::text FROM transactions WHERE source_ref = '$ref'",
    );

    if (purpose != null) {
      await send('assign', {'transactionId': id, 'assignment': purpose});
    }

    return id! as String;
  }

  /// The id of the one line of a statement of the card, with only its day.
  Future<String> imported(num euros, String day) async {
    final template = server.random.uuid();
    await server.rows('''
      INSERT INTO templates (user_id, id, kind, body, version)
      SELECT id, '$template', 'statement', '{}', 1 FROM users
      WHERE login = '$login'
    ''');
    await send('importStatement', {
      'accountId': card,
      'fileName': 'statement.csv',
      'fileHash': template.replaceAll('-', '') * 2,
      'period': {'from': day, 'to': day},
      'lines': [
        {
          'lineNo': 1,
          'amount': _money(euros),
          'occurredOn': day,
          'statementLine': 'Shop',
        },
      ],
      'templateId': template,
      'signatureInvalidAccepted': false,
    });
    final [[id]] = await server.rows(
      'SELECT t.id::text FROM transactions t JOIN imports i '
      "ON i.id = t.import_id WHERE i.template_id = '$template'",
    );

    return id! as String;
  }

  Future<void> balance(num euros, {String? on, String? at}) =>
      send('recordBalance', {
        'accountId': on ?? card,
        'amount': _money(euros),
        'kind': 'available',
        'at': at ?? server.clock.now().toIso8601String(),
      });

  /// Entered by hand and caught by a phone: one purchase.
  Future<String> merged(num euros, {Json? purpose}) async {
    final id = await record(euros, intent: 'everyday');
    await notified(euros);
    await decide('merge');

    if (purpose != null) {
      await send('assign', {'transactionId': id, 'assignment': purpose});
    }

    return id;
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

  /// Both sides of a transfer from the card.
  Future<Sides> transfer(num euros, {String? to, Json purpose = _own}) async {
    final debit = await record(-euros);
    final credit = await record(euros, on: to ?? cash);
    await send('assign', {'transactionId': debit, 'assignment': purpose});

    return (debit, credit);
  }

  /// A person owes 500, and gives [euros] back to the card.
  Future<Sides> paidBack(num euros) async {
    final person = await send('saveCounterparty', {'name': 'Robin'});
    Json debt(String kind, num amount) => {
      'counterpartyId': (person! as Json)['counterpartyId'],
      'kind': kind,
      'amount': _money(amount),
      'date': '2027-02-20',
    };
    await send('recordDebt', debt('lent', 500));
    final result = await send('recordDebt', {
      ...debt('returnedToMe', euros),
      'accountId': card,
    });

    return ((result! as Json)['transactionId']! as String, null);
  }

  /// A purchase of 100 with a joint payer, half of it each, from the card. Or
  /// in cash, and [settled] euros of that are given back to the card.
  Future<Sides> shared({num? settled}) async {
    await send('updateSettings', {
      'modules': ['debts', 'sharedExpenses'],
    });
    await server.createUser('sam', _password);
    final sam = await server.token('sam', _password);
    await server.command(sam, 'updateSettings', {
      'primaryCurrency': 'EUR',
      'modules': ['sharedExpenses'],
    });
    final pair = await send('invitePartner', {'login': 'sam'}) as Json?;
    final pairId = pair!['pairId'];
    final answer = {'pairId': pairId, 'accept': true};
    expect((await server.command(sam, 'answerInvitation', answer)).status, 200);
    final purchase = await send('recordSharedExpense', {
      'pairId': pairId,
      'amount': _money(100),
      'date': '2027-02-20',
      'payer': 'me',
      'shares': {'type': 'equal'},
      if (settled == null) 'accountId': card,
    });
    final result = settled == null
        ? purchase
        : await send('recordSettlement', {
            'pairId': pairId,
            'amount': _money(settled),
            'date': '2027-02-20',
            'payer': 'partner',
            'accountId': card,
          });

    return ((result! as Json)['transactionId']! as String, null);
  }

  /// An exchange of [euros] from the card for [koruna] in a purse.
  Future<Sides> traded(num euros, num koruna) async {
    await send('updateSettings', {
      'secondCurrency': 'CZK',
      'modules': ['debts', 'secondCurrency'],
      'thresholds': {'primary': _money(200), 'second': _koruna(3000)},
    });
    final result = await send('createAccount', {
      'name': 'Purse',
      'type': 'everyday',
      'currencyRole': 'second',
      'balance': _koruna(0),
    });
    purse = (result! as Json)['accountId']! as String;
    // The balance is of before it.
    server.clock.advance(const Duration(minutes: 1));
    await send('recordExchange', {
      'from': {'accountId': card, 'amount': _money(euros)},
      'to': {'accountId': purse, 'amount': _koruna(koruna)},
      'date': '2027-02-20',
    });
    final [[from, to]] = await server.rows(
      'SELECT from_tx::text, to_tx::text FROM exchanges',
    );

    return (from! as String, to! as String);
  }

  Future<Sides> paid(num euros) async {
    final id = await record(-euros);
    await send('markPayment', {
      'itemId': rent,
      'occurrence': '2027-02-25',
      'mark': 'paid',
      'transactionId': id,
    });

    return (id, null);
  }

  /// Without [changes] it is deleted.
  Future<Reply> correct(Sides sides, Json? changes) => command(
    changes == null ? 'deleteTransaction' : 'editTransaction',
    {'transactionId': sides.$1, 'otherSideId': ?sides.$2, ...?changes},
  );

  Future<void> corrected(Sides sides, [Json? changes]) async {
    final reply = await correct(sides, changes);
    expect(reply.status, 200, reason: '$changes ${reply.json}');
  }

  Future<Numbers> numbers() async {
    final today = server.clock.now().toIso8601String().substring(0, 10);
    final reply = await server.sync(token, feedFor: today);
    final FeedView(
      :current,
      :canSpend,
      :savings,
      :payouts,
      :debts,
      :shared,
    ) = SyncBatch.fromJson(reply.json)
        .feed!;
    // Null: it is in the archive.
    num? on(String id) => switch (current.balances
        .where((view) => view.accountId == id)
        .firstOrNull) {
      final view? => _eur(view.available),
      null => null,
    };
    SavingsView of(String id) =>
        savings.singleWhere((view) => view.itemId == id);
    final events = canSpend.terms
        .where((term) => term.kind == CanSpendTermKind.events)
        .expand((term) => term.items);

    return {
      'card': on(card),
      'cash': on(cash),
      'box': on(box),
      if (purse case final purse?) 'purse': on(purse),
      'canSpend': _eur(canSpend.untilPayout),
      'trip': _eur(of(trip).accumulated),
      'bike': _eur(of(bike).accumulated),
      'cushion': _eur(of(cushion).accumulated),
      'cushionIs': of(cushion).status.name,
      'eventSpent': events.fold<num>(
        0,
        (sum, event) => sum + _eur(event.spent!),
      ),
      'rent': [for (final view in current.payments) view.mark.name],
      'line': _eur(current.reserve!.lineLeft),
      'reserve': _eur(current.reserve!.amount),
      'everyday': _eur(current.everydaySpent!),
      'free': _eur(current.allocation!.free),
      'review': current.reviewCount,
      'debts': debts.fold<num>(0, (sum, debt) => sum + _eur(debt.balance)),
      'shared': shared.fold<num>(0, (sum, view) => sum + _eur(view.balance)),
    };
  }

  /// The account, the amount, the day and what became of it.
  Future<List<Object?>> row(String id) async => (await server.rows(
    'SELECT account_id::text, coalesce(remaining, amount) / 100.0, '
    "occurred_on::text, status, deleted_at IS NOT NULL FROM transactions "
    "WHERE id = '$id'",
  )).single;

  Future<Object?> assignmentOf(String id) async => (await server.rows(
    'SELECT coalesce(r.assignment, t.assignment) FROM transactions t '
    'LEFT JOIN transfers r ON r.id = t.transfer_id '
    "WHERE t.id = '$id'",
  )).single.single;

  /// "Was → became", amounts in euros.
  Future<List<List<Object?>>> history(String id) async => [
    for (final [field, was, became] in await server.rows(
      'SELECT field, was, became FROM transaction_history '
      "WHERE transaction_id = '$id' ORDER BY rev",
    ))
      [
        field,
        for (final value in [was, became])
          value is Map && value['minor'] is int
              ? (value['minor']! as int) / 100
              : value,
      ],
  ];

  Future<List<List<Object?>>> reserveEntries() => server.rows(
    'SELECT e.kind, e.amount / 100, e.was / 100, e.became / 100, '
    'p.start_date::text FROM reserve_entries e '
    'JOIN periods p ON p.id = e.period_id '
    "JOIN users u ON u.id = e.user_id WHERE u.login = '$login' ORDER BY e.rev",
  );

  /// What each expense of a closed period has had, as `covered_expenses` has it.
  Future<List<List<Object?>>> covered() => server.rows(
    'SELECT transaction_id::text, period_id::text, closed_amount, '
    'closed_covered, amount, covered, added '
    'FROM covered_expenses ORDER BY transaction_id, period_id',
  );

  Future<List<List<Object?>>> closedPeriods() => server.rows(
    'SELECT p::text FROM periods p JOIN users u ON u.id = p.user_id '
    "WHERE p.status = 'closed' AND u.login = '$login' ORDER BY p.id",
  );
}

/// The same ids for the same step, however many were given before it.
class _IdsOfStep extends RandomSource {
  var _ids = SeededRandomSource(1);

  void begin(int step) => _ids = SeededRandomSource(1000 + step);

  @override
  List<int> bytes(int n) => _ids.bytes(n);
}

void main() {
  late AuthHarness server;
  late _Household home;

  void go(String moment) {
    final to = DateTime.parse(moment);
    server.clock.advance(to.difference(server.clock.now()));
  }

  /// It is 2027-02-20 13:00 for the users.
  Future<void> live(List<_Household> homes) async {
    for (final home in homes) {
      await home.start();
    }

    go('2027-01-15T12:00:00Z');

    for (final home in homes) {
      await home.closeFirst();
      home.gift = await home.record(-home.given, purpose: _people);
    }

    go('2027-02-15T12:00:00Z');

    for (final home in homes) {
      await home.closeSecond();
    }

    go('2027-02-20T12:00:00Z');
  }

  setUp(() async {
    server = await AuthHarness.start();
    home = _Household(server, 'anna');
  });

  /// What has changed between the two.
  Numbers changed(Numbers before, Numbers after) => {
    for (final MapEntry(:key, :value) in after.entries)
      if ('$value' != '${before[key]}')
        key: value is num ? value - (before[key]! as num) : value,
  };

  Future<void> refused(
    Sides sides,
    Json? changes,
    String code, [
    Object params = anything,
  ]) async {
    // Moves last_seen_at.
    await server.sync(home.token);
    final before = await server.dump();
    final reply = await home.correct(sides, changes);

    expect(reply, isError(422, code, params), reason: '$changes');
    expect(await server.dump() == before, isTrue, reason: '$changes');
  }

  Json field(String name) => {'field': 'payload.$name'};
  Json to(num euros) => {'amount': _money(euros)};

  group('S-26f: an edit or a deletion changes what depends on it:', () {
    // A row for each assignment of the table of UC-25. Without changes the
    // transaction is deleted.
    for (final (name, make, changes, became)
        in <(String, Future<Sides> Function(), Json?, Numbers)>[
          (
            'other income 300 → 250',
            () async => (await home.record(300, purpose: _otherIncome), null),
            to(250),
            {'card': -50, 'canSpend': -50},
          ),
          (
            'other income, deleted',
            () async => (await home.record(300, purpose: _otherIncome), null),
            null,
            {'card': -300, 'canSpend': -300},
          ),
          (
            'an own transfer of 100 → 80',
            () => home.transfer(100),
            to(-80),
            {'card': 20, 'cash': -20},
          ),
          (
            'an own transfer, deleted',
            () => home.transfer(100),
            null,
            {'card': 100, 'cash': -100},
          ),
          (
            'a transfer to a pot, 100 → 60',
            () => home.transfer(
              100,
              to: home.box,
              purpose: _toSavings([(_pot(home.trip), 100)]),
            ),
            to(-60),
            {'card': 40, 'box': -40, 'trip': -40, 'canSpend': 40, 'free': 40},
          ),
          (
            'a transfer to the cushion, 100 → 160',
            () async => (
              await home.record(
                100,
                on: home.box,
                purpose: _toSavings([(_cushion, 100)]),
              ),
              null,
            ),
            to(160),
            {'box': 60, 'cushion': 60, 'free': -60},
          ),
          (
            'a transfer to a pot, deleted',
            () => home.transfer(
              100,
              to: home.box,
              purpose: _toSavings([(_pot(home.trip), 60), (_cushion, 40)]),
            ),
            null,
            {
              'card': 100,
              'box': -100,
              'trip': -60,
              'cushion': -40,
              'canSpend': 100,
              'free': 100,
            },
          ),
          (
            'AC-112: a spend from a pot, 500 → 400',
            () async => (
              await home.record(
                -500,
                on: home.box,
                purpose: _fromGoal(home.trip),
              ),
              null,
            ),
            to(-400),
            {'box': 100, 'trip': 100},
          ),
          (
            'a spend from a pot, more than there is',
            () async => (
              await home.record(
                -500,
                on: home.box,
                purpose: _fromGoal(home.trip),
              ),
              null,
            ),
            to(-700),
            {'box': -200, 'trip': -100},
          ),
          (
            'a spend from a pot, deleted',
            () async => (
              await home.record(
                -500,
                on: home.box,
                purpose: _fromGoal(home.trip),
              ),
              null,
            ),
            null,
            {'box': 500, 'trip': 500},
          ),
          (
            'a withdrawal from the cushion, 300 → 200',
            () async => (
              await home.record(-300, on: home.box, purpose: _fromCushion),
              null,
            ),
            to(-200),
            {'box': 100, 'cushion': 100},
          ),
          (
            'AC-181: a withdrawal from the cushion, deleted',
            () async => (
              await home.record(-300, on: home.box, purpose: _fromCushion),
              null,
            ),
            null,
            {'box': 300, 'cushion': 300, 'cushionIs': 'full'},
          ),
          (
            'AC-181: an expense for an event, 120 → 200',
            () async =>
                (await home.record(-120, purpose: _event(home.birthday)), null),
            to(-200),
            {'card': -80, 'eventSpent': 80},
          ),
          (
            'an expense for an event, deleted',
            () async =>
                (await home.record(-120, purpose: _event(home.birthday)), null),
            null,
            {'card': 120, 'eventSpent': -120},
          ),
          (
            'the payment of a mandatory payment, 300 → 280',
            () => home.paid(300),
            to(-280),
            {'card': 20, 'canSpend': 20},
          ),
          (
            'AC-181: the payment of a mandatory payment, deleted',
            () => home.paid(300),
            null,
            {
              'card': 300,
              'rent': ['unpaid'],
            },
          ),
          (
            'AC-182: for people in the open period, 400 → 250',
            () async => (await home.record(-400, purpose: _people), null),
            to(-250),
            {'card': 150, 'line': 50, 'reserve': 100},
          ),
          (
            'for people in the open period, deleted',
            () async => (await home.record(-400, purpose: _people), null),
            null,
            {'card': 400, 'line': 300, 'reserve': 100},
          ),
          (
            'for people in a closed period, 200 → 150',
            () async => (home.gift, null),
            to(-150),
            {'card': 50, 'reserve': 50},
          ),
          (
            'for people in a closed period, 200 → 280',
            () async => (home.gift, null),
            to(-280),
            {'card': -80, 'reserve': -80},
          ),
          (
            'for people in a closed period, more than there is',
            () async => (home.gift, null),
            to(-350),
            {'card': -150, 'reserve': -100, 'canSpend': -50},
          ),
          (
            '"other large" 300 → 250',
            () async => (await home.record(-300, purpose: _largeOther), null),
            to(-250),
            {'card': 50, 'canSpend': 50},
          ),
          (
            'the inflow of the payout, 2000 → 1900',
            () async => (home.inflow, null),
            {...to(1900), 'reason': 'Counted again'},
            {'card': -100, 'canSpend': -100, 'free': -100},
          ),
          (
            'a repayment of a debt, 200 → 150',
            () => home.paidBack(200),
            to(150),
            {'card': -50, 'canSpend': -50, 'debts': 50},
          ),
          (
            'AC-182: a repayment of a debt, deleted',
            () => home.paidBack(200),
            null,
            {'card': -200, 'canSpend': -200, 'debts': 200},
          ),
          (
            'AC-182: a shared expense, 100 → 80',
            () => home.shared(),
            to(-80),
            {'card': 20, 'canSpend': 20, 'everyday': -10, 'shared': -10},
          ),
          (
            'a shared expense, deleted',
            () => home.shared(),
            null,
            {'card': 100, 'canSpend': 100, 'everyday': -50, 'shared': -50},
          ),
          (
            'a settlement by a joint payer, 50 → 40',
            () => home.shared(settled: 50),
            to(40),
            {'card': -10, 'canSpend': -10, 'shared': 10},
          ),
          (
            'AC-182: a settlement by a joint payer, deleted',
            () => home.shared(settled: 50),
            null,
            {'card': -50, 'canSpend': -50, 'shared': 50},
          ),
          (
            'AC-183: an exchange of 400 for 9000 → 390 for 8800',
            () => home.traded(400, 9000),
            {...to(-390), 'otherAmount': _koruna(8800)},
            {'card': 10, 'canSpend': 10, 'purse': -200},
          ),
          (
            'an exchange, deleted',
            () => home.traded(400, 9000),
            null,
            {'card': 400, 'canSpend': 400, 'purse': -9000},
          ),
          (
            'AC-183: a hold for people, deleted',
            () async => (
              await home.notified(-40, isHold: true, purpose: _people),
              null,
            ),
            null,
            {'card': 40, 'line': 40},
          ),
          (
            'a hold for people in two records, deleted',
            () async {
              final id = await home.record(-40, intent: 'everyday');
              await home.notified(-40, isHold: true);
              await home.decide('merge');
              await home.send('assign', {
                'transactionId': id,
                'assignment': _people,
              });

              return (id, null);
            },
            null,
            {'card': 40, 'line': 40},
          ),
          (
            'an expense of the bank, 50 → 45',
            () async => (await home.notified(-50), null),
            to(-45),
            {'card': 5, 'canSpend': 5, 'everyday': -5},
          ),
          (
            'an expense of the bank, deleted',
            () async => (await home.notified(-50), null),
            null,
            {'card': 50, 'canSpend': 50, 'everyday': -50},
          ),
          (
            'a merged expense for people, 50 → 45',
            () async => (await home.merged(-50, purpose: _people), null),
            to(-45),
            {'card': 5, 'line': 5},
          ),
          (
            'a merged expense for people, deleted',
            () async => (await home.merged(-50, purpose: _people), null),
            null,
            {'card': 50, 'line': 50},
          ),
        ]) {
      test(name, () async {
        await live([home]);
        final sides = await make();
        final closed = await home.closedPeriods();
        final before = await home.numbers();

        await home.corrected(sides, changes);

        expect(changed(before, await home.numbers()), became);
        expect(await home.closedPeriods(), closed);
      });
    }
  });

  test('S-6f: AC-115: a covered expense of a closed period, deleted', () async {
    home.given = 120;
    await live([home]);
    final closed = await home.closedPeriods();
    final before = await home.numbers();
    expect(before['reserve'], 180);

    await home.corrected((home.gift, null));

    expect(changed(before, await home.numbers()), {
      'card': 120,
      'reserve': 120,
    });
    expect(await home.closedPeriods(), closed);
    expect(await home.reserveEntries(), [
      ['replenish', 180, 0, 180, '2027-01-15'],
      ['correction', 120, 180, 300, '2027-01-15'],
    ]);
  });

  group('an expense for people of a closed period', () {
    Future<List<Object?>> last() async => (await home.reserveEntries()).last;

    test('has nothing of the reserve before the first payout', () async {
      await live([home]);
      final before = await home.numbers();
      final entries = await home.reserveEntries();
      const at = '2027-01-05T11:00:00Z';

      final id = await home.record(-50, at: at, purpose: _people);
      await home.corrected((id, null), to(-20));
      await home.corrected((id, null));

      expect(changed(before, await home.numbers()), isEmpty);
      expect(await home.reserveEntries(), entries);
    });

    test('gives back only what was covered', () async {
      // 300 by the line, the reserve was empty.
      home.given = 700;
      await live([home]);
      expect((await home.numbers())['reserve'], 0);

      await home.corrected((home.gift, null), to(-400));
      expect(await home.reserveEntries(), isEmpty);

      await home.corrected((home.gift, null), to(-250));
      expect(await last(), ['correction', 50, 0, 50, '2027-01-15']);

      // What is added is covered while there is something.
      await home.corrected((home.gift, null), to(-320));
      expect(await last(), ['correction', -50, 50, 0, '2027-01-15']);

      await home.corrected((home.gift, null));
      expect(await last(), ['correction', 300, 0, 300, '2027-01-15']);
      expect(await home.reserveEntries(), hasLength(3));
    });

    /// The line of 300 has covered 300 of it, later 500 went to the reserve.
    late String other;

    Future<void> partly() async {
      home.given = 700;
      await live([home]);
      go('2027-03-15T12:00:00Z');
      await home.pay('2027-03-15');
      other = await home.record(-100, purpose: _people);
      go('2027-04-15T12:00:00Z');
      await home.pay('2027-04-15');
      expect((await home.numbers())['reserve'], 500);
    }

    for (final (name, amounts, reserves) in [
      ('one that takes all of the reserve', [7000, 700], [0, 500]),
      ('more, with the reserve', [750, 700], [450, 500]),
      ('less, which was not covered', [600, 700], [500, 500]),
      ('less, which was covered', [100, 700], [700, 500]),
      ('less of what was added', [7000, 900, 700], [0, 300, 500]),
      ('by steps', [7000, 6500, 7100, 20, 800, 700], [0, 0, 0, 780, 400, 500]),
    ]) {
      test('is the same after an edit there and back: $name', () async {
        await partly();
        final before = await home.numbers();

        for (final (i, euros) in amounts.indexed) {
          await home.corrected((home.gift, null), to(-euros));
          expect(
            (await home.numbers())['reserve'],
            reserves[i],
            reason: '$euros',
          );
        }

        expect(changed(before, await home.numbers()), isEmpty);
      });
    }

    test('takes from the reserve again what is added again', () async {
      await partly();
      await home.corrected((home.gift, null), to(-7000));
      go('2027-05-15T12:00:00Z');
      await home.pay('2027-05-15');
      expect((await home.numbers())['reserve'], 300);

      // What was added last is what goes first.
      await home.corrected((home.gift, null), to(-7100));
      expect((await home.numbers())['reserve'], 200);
      await home.corrected((home.gift, null), to(-7000));
      expect((await home.numbers())['reserve'], 300);
      await home.corrected((home.gift, null), to(-700));
      expect((await home.numbers())['reserve'], 800);
    });

    test(
      'gets what is missing from corrections, not from later periods',
      () async {
        await partly();
        Future<Object?> reserve() async => (await home.numbers())['reserve'];
        await home.send('assign', {
          'transactionId': home.gift,
          'assignment': _largeOther,
        });
        // It takes the 300 of the gift too, and keeps them.
        await home.record(-1100, purpose: _people);
        go('2027-05-15T12:00:00Z');
        await home.pay('2027-05-15');
        expect(await reserve(), 0);
        await home.send('assign', {
          'transactionId': home.gift,
          'assignment': _people,
        });

        go('2027-06-15T12:00:00Z');
        await home.pay('2027-06-15');
        expect(await reserve(), 300);
        await home.corrected((other, null), to(-101));
        expect(await reserve(), 299);

        await home.corrected((other, null));
        expect(await reserve(), 299);
        expect((await home.reserveEntries()).skip(5), [
          ['correction', -1, 300, 299, '2027-03-15'],
          ['correction', 101, 299, 400, '2027-03-15'],
          ['correction', -101, 400, 299, '2027-01-15'],
        ]);
      },
    );

    test('takes its part along to another closed period', () async {
      home.given = 700;
      await live([home]);
      final next = await home.record(-700, purpose: _people);
      go('2027-03-15T12:00:00Z');
      await home.pay('2027-03-15');
      final before = await home.numbers();
      expect(before['reserve'], 0);

      for (final (id, days) in [
        (home.gift, ['2027-02-16', '2027-01-15']),
        (next, ['2027-01-16', '2027-02-20']),
      ]) {
        for (final day in days) {
          await home.corrected((id, null), {'date': day});
          expect(changed(before, await home.numbers()), isEmpty, reason: day);
        }
      }
    });

    test('is for something else, and for people again, when it was covered '
        'partly', () async {
      await partly();
      final before = await home.numbers();

      for (final purpose in [_largeOther, _people]) {
        await home.send('assign', {
          'transactionId': home.gift,
          'assignment': purpose,
        });
        expect(
          (await home.numbers())['reserve'],
          purpose == _people ? 500 : 800,
        );
      }

      expect(changed(before, await home.numbers()), isEmpty);
    });

    for (final seed in [1, 2, 3, 4]) {
      test('is the same when all is as before again (seed $seed)', () async {
        final random = Random(seed);
        home.given = 1 + random.nextInt(300);
        await live([home]);
        final days = ['2027-01-20', '2027-02-14', '2027-02-16', '2027-02-19'];
        final expenses = <(String, int, String)>[
          for (var i = 0; i < 4; i++)
            if ((1 + random.nextInt(300), days[random.nextInt(4)]) case (
              final euros,
              final day,
            ))
              (
                await home.record(
                  -euros,
                  at: '${day}T11:00:00Z',
                  purpose: _people,
                ),
                euros,
                day,
              ),
        ];
        // Some of them are covered by the line or the reserve, some are not.
        go('2027-03-15T12:00:00Z');
        await home.pay('2027-03-15');
        final before = await home.numbers();
        final closed = await home.closedPeriods();

        for (var step = 0; step < 25; step++) {
          final (id, _, _) = expenses[random.nextInt(expenses.length)];

          switch (random.nextInt(4)) {
            case 0:
              await home.send('assign', {
                'transactionId': id,
                'assignment': random.nextBool() ? _largeOther : _people,
              });
            case 1:
              await home.corrected(
                (id, null),
                {
                  'date': random.nextInt(4) == 0
                      ? '2027-03-15'
                      : days[random.nextInt(4)],
                },
              );
            default:
              await home.corrected((
                id,
                null,
              ), to(-(1 + random.nextInt(random.nextBool() ? 100 : 2000))));
          }
        }

        for (final (id, euros, day) in expenses..shuffle(random)) {
          await home.corrected((id, null), {...to(-euros), 'date': day});
          await home.send('assign', {
            'transactionId': id,
            'assignment': _people,
          });
        }

        expect(changed(before, await home.numbers()), isEmpty);
        expect(await home.closedPeriods(), closed);
      });
    }

    test('moves to the open period and back', () async {
      await live([home]);
      final before = await home.numbers();

      await home.corrected((home.gift, null), {'date': '2027-02-16'});
      expect(
        changed(before, await home.numbers()),
        {'reserve': 200, 'line': -200, 'free': anything}..remove('free'),
      );

      await home.corrected((home.gift, null), {'date': '2027-01-16'});
      expect(changed(before, await home.numbers()), isEmpty);
    });

    test('is for something else, and for people again', () async {
      await live([home]);
      final before = await home.numbers();

      await home.send('assign', {
        'transactionId': home.gift,
        'assignment': _largeOther,
      });
      expect(changed(before, await home.numbers()), {
        'reserve': 200,
        'canSpend': -200,
      });

      await home.send('assign', {
        'transactionId': home.gift,
        'assignment': _people,
      });
      expect(changed(before, await home.numbers()), isEmpty);
    });

    test('is merged into a record of the bank with another amount', () async {
      await live([home]);
      final before = await home.numbers();
      final id = await home.notified(-90, at: '2027-01-15T13:00:00Z');
      await home.send('assign', {'transactionId': id, 'assignment': _people});
      expect(changed(before, await home.numbers()), {
        'card': -90,
        'reserve': -90,
      });

      // Entered again by hand by mistake, it is one of them.
      await home.record(-90, at: '2027-01-15T13:10:00Z');
      await home.decide('merge');
      await home.corrected((id, null));

      expect(changed(before, await home.numbers()), isEmpty);
    });
  });

  group('S-26c: the expenses for people of closed periods, on an account that '
      'goes to the archive and back,', () {
    /// Those of the reserve and of the open period.
    Future<Numbers> counted() async =>
        (await home.numbers())
          ..removeWhere((name, _) => name == 'cash' || name == 'review');

    /// The same corrections of up to [most] euros, with or without the archive.
    /// Gives the numbers after them, before all is again as it was, and in
    /// "whole" the reserve with what was covered.
    Future<Numbers> play(
      int seed, {
      required int most,
      required bool isArchived,
      _IdsOfStep? ids,
    }) async {
      final random = Random(seed);
      home.given = 1 + random.nextInt(most);
      await live([home]);
      const days = ['2027-01-20', '2027-02-14', '2027-02-16', '2027-02-19'];
      Future<(String, int, String, bool)> spend({String? on}) async {
        final euros = 1 + random.nextInt(most);
        final day = days[random.nextInt(days.length)];
        final isOnCash = random.nextBool() && on == null;

        return (
          await home.record(
            -euros,
            on: isOnCash ? home.cash : home.card,
            at: '${day}T11:00:00Z',
            purpose: _people,
          ),
          euros,
          day,
          isOnCash,
        );
      }

      final expenses = [for (var i = 0; i < 6; i++) await spend()];
      final late = <String>[];
      go('2027-03-15T12:00:00Z');
      await home.pay('2027-03-15');
      final before = await home.numbers();
      final closed = await home.closedPeriods();
      var isAway = false;

      Future<void> move() async {
        if (isArchived) {
          await home.send(
            isAway ? 'restoreArchived' : 'archiveAccount',
            isAway
                ? {'kind': 'account', 'id': home.cash}
                : {'accountId': home.cash, 'balanceConfirmed': true},
          );
        }

        isAway = !isAway;
      }

      for (var step = 0; step < 30; step++) {
        ids?.begin(step);
        final (id, _, _, isOnCash) = expenses[random.nextInt(expenses.length)];

        switch (random.nextInt(7)) {
          case 0 || 1:
            await move();
          case 2 || 3:
            final was = await counted();
            await home.send('assign', {
              'transactionId': id,
              'assignment': random.nextBool() ? _largeOther : _people,
            });

            if (isArchived && isAway && isOnCash) {
              expect(changed(was, await counted()), isEmpty);
            }
          case 4:
            await home.corrected(
              (id, null),
              {'date': days[random.nextInt(days.length)]},
            );
          case 5 when late.isNotEmpty:
            await home.corrected((late.removeLast(), null));
          case 5:
            late.add((await spend(on: home.card)).$1);
          default:
            await home.corrected((id, null), to(-(1 + random.nextInt(most))));
        }
      }

      if (isAway) await move();
      final [[whole]] = await server.rows('''
        SELECT ((SELECT coalesce(sum(amount), 0) FROM reserve_entries) + sum(covered + (
          SELECT coalesce(sum((part->>1)::bigint), 0)
          FROM jsonb_array_elements(added) part
        )))::bigint FROM covered_expenses
      ''');
      final after = {...await home.numbers(), 'whole': whole};
      ids?.begin(100);

      for (final id in late) {
        await home.corrected((id, null));
      }

      for (final (id, euros, day, _) in expenses..shuffle(random)) {
        await home.corrected((id, null), {...to(-euros), 'date': day});
        await home.send('assign', {'transactionId': id, 'assignment': _people});
      }

      expect(await home.closedPeriods(), closed);

      expect(changed(before, await home.numbers()), isEmpty);

      return after;
    }

    for (var seed = 1; seed <= 6; seed++) {
      test('are the same when all is as before again (seed $seed)', () async {
        await play(seed, most: 700, isArchived: true);
      });
    }

    // Who gets the last of a reserve depends on the order: here is enough.
    for (var seed = 1; seed <= 4; seed++) {
      test('are as without the archive (seed $seed)', () async {
        final start = server.clock.now();
        final after = await play(seed, most: 40, isArchived: true);
        expect(after['reserve'], greaterThan(0));

        server.clock.advance(start.difference(server.clock.now()));
        home = _Household(server, 'boris');
        final other = await play(seed, most: 40, isArchived: false);
        expect(changed(other, after)..remove('whole'), isEmpty);
      });
    }

    // Here it is not enough: the archive gives a part back later, so another
    // expense can have it. The sum finds an entry of the reserve that is missing
    // or too much, but not what an expense has kept that it should give back.
    for (var seed = 1; seed <= 6; seed++) {
      test(
        'share the same money as without the archive (seed $seed)',
        () async {
          Future<Object?> shared({required bool isArchived}) async {
            final ids = _IdsOfStep();
            server = await AuthHarness.start(random: ids);
            home = _Household(server, 'anna');

            return (await play(
              seed,
              most: 700,
              isArchived: isArchived,
              ids: ids,
            ))['whole'];
          }

          expect(
            await shared(isArchived: true),
            await shared(isArchived: false),
          );
        },
      );
    }
  });

  group('016: what closed periods have covered before the migration is', () {
    Future<void> migrateAgain() async {
      await server.db.transaction((tx) async {
        await tx.execute('DROP TABLE covered_expenses');
        await tx.execute(
          "DELETE FROM schema_migrations WHERE name = '016_covered_expenses'",
        );
      });
      await Migrator(
        server.db,
        Directory('migrations'),
        Log(server.clock, StringBuffer()),
      ).run();
    }

    test('the part that the line had, nothing for what came later', () async {
      home.given = 700;
      await live([home]);
      final late = await home.record(
        -50,
        at: '2027-01-14T23:30:00Z',
        purpose: _people,
      );
      await server.rows(
        "DELETE FROM reserve_entries WHERE kind = 'correction'",
      );
      await migrateAgain();

      final [[period, _]] = await server.rows(
        "SELECT id::text, 1 FROM periods WHERE start_date = '2027-01-15'",
      );
      expect(
        await home.covered(),
        unorderedEquals([
          [home.gift, period, 70000, 30000, 70000, 30000, <Object?>[]],
          [late, period, 5000, 0, 5000, 0, <Object?>[]],
        ]),
      );

      // AC-115: it gives back that part.
      await home.corrected((late, null));
      await home.corrected((home.gift, null));
      expect((await home.numbers())['reserve'], 300);
    });

    test('by the plan of the last day before the payout', () async {
      await home.start();
      go('2027-01-15T12:00:00Z');
      await home.closeFirst();
      await home.record(-700, purpose: _people);
      await home.send('revisePlanItem', {
        'itemId': home.line,
        'data': {'type': 'peopleLine', 'amount': _money(900)},
        'effectiveFrom': '2027-02-15',
        'reason': 'Another one',
      });
      go('2027-02-18T12:00:00Z');
      await home.send('confirmPayout', {
        'expectedDate': '2027-02-15',
        'amount': _money(2000),
        'actualDate': '2027-02-18',
        'closingMarks': <Object?>[],
      });
      final written = await home.covered();
      expect(written.single[3], 30000);

      await migrateAgain();

      expect(await home.covered(), written);
    });

    test('not given again to one that is for something else by now', () async {
      home.given = 700;
      await live([home]);
      final other = {'transactionId': home.gift, 'assignment': _largeOther};
      // The reserve did not notice it before.
      await home.send('assign', other);
      await server.rows(
        "DELETE FROM reserve_entries WHERE kind = 'correction'",
      );
      await migrateAgain();

      for (final (purpose, reserve) in [
        (_people, 0),
        (_largeOther, 300),
        (_people, 0),
      ]) {
        await home.send('assign', {...other, 'assignment': purpose});
        expect((await home.numbers())['reserve'], reserve);
      }
    });

    for (final seed in [1, 2, 3, 4, 5, 6]) {
      test('the same as was written when they closed (seed $seed)', () async {
        final random = Random(seed);
        await home.start();
        final spent = <String>[];
        num euros() => 1 + random.nextInt(random.nextBool() ? 60 : 500);
        String day(DateTime day) => '$day'.substring(0, 10);

        for (final payout in [
          DateTime.utc(2027, 1, 15),
          DateTime.utc(2027, 2, 15),
          DateTime.utc(2027, 3, 15),
          DateTime.utc(2027, 4, 15),
          DateTime.utc(2027, 5, 15),
          DateTime.utc(2027, 6, 15),
        ]) {
          final [[period, start]] = await server.rows(
            "SELECT id::text, start_date::text FROM periods WHERE status = 'open'",
          );
          final first = DateTime.parse('${start}T00:00:00Z');

          for (var i = random.nextInt(9); i > 0; i--) {
            // Until some days before the payout, which can come early.
            final left = payout.difference(server.clock.now()).inDays - 5;
            if (left > 0) {
              server.clock.advance(Duration(days: random.nextInt(left)));
            }

            final today = server.clock.now();
            final line = {'type': 'peopleLine', 'amount': _money(euros())};

            switch (random.nextInt(8)) {
              case 0:
                await home.send('revisePlanItem', {
                  'itemId': home.line,
                  'data': line,
                  'effectiveFrom': day(
                    today.add(Duration(days: random.nextInt(20))),
                  ),
                  'reason': 'Another one',
                });
              case 1:
                final [[version, changes]] = await server.rows('''
                  SELECT (array_agg(id::text ORDER BY seq DESC))[1],
                    sum(CASE kind WHEN 'changed' THEN 1 WHEN 'undo' THEN -1
                      ELSE 0 END)::int
                  FROM plan_versions WHERE item_id = '${home.line}'
                  ''');
                // That of a closed period stays.
                if (changes! as int > 0) {
                  await home.command('undoPlanVersion', {
                    'itemId': home.line,
                    'versionId': version,
                  });
                }
              // The first period has no line.
              case 2 when payout.month > 1:
                await home.send('setDeviation', {
                  'periodId': period,
                  'item': {'itemId': home.line},
                  'change': random.nextInt(4) == 0
                      ? {'type': 'skip'}
                      : {'type': 'setAmount', 'amount': _money(euros())},
                });
              case 3 when spent.isNotEmpty:
                await home.command('assign', {
                  'transactionId': spent.last,
                  'assignment': random.nextBool() ? _largeOther : _people,
                });
              default:
                final at = first.add(
                  Duration(
                    days: random.nextInt(today.difference(first).inDays + 1),
                    hours: 9,
                  ),
                );
                spent.add(
                  await home.record(
                    -euros(),
                    at: (at.isAfter(today) ? today : at).toIso8601String(),
                    purpose: _people,
                  ),
                );
            }
          }

          final actual = payout.add(Duration(days: random.nextInt(7) - 3));
          go('${day(actual)}T12:00:00Z');
          await home.send('confirmPayout', {
            'expectedDate': day(payout),
            'amount': _money(2000),
            'actualDate': day(actual),
            'closingMarks': <Object?>[],
          });
          spent.clear();
        }

        final written = await home.covered();
        expect(written, isNotEmpty);
        await migrateAgain();
        expect(await home.covered(), written);
      });
    }
  });

  group('S-26f: the history has "was → became" of', () {
    test('AC-112: a spend from a pot', () async {
      await live([home]);
      final id = await home.record(
        -500,
        on: home.box,
        purpose: _fromGoal(home.trip),
      );

      await home.corrected((id, null), to(-400));

      expect((await home.history(id)).last, ['amount', -500, -400]);
      expect(
        await server.rows(
          'SELECT kind, amount / 100, was / 100, became / 100 '
          "FROM savings_events WHERE transaction_id = '$id'",
        ),
        [
          ['spent', -400, 600, 200],
        ],
      );
    });

    test('a withdrawal, whose reason stays', () async {
      await live([home]);
      final id = await home.record(-300, on: home.box, purpose: _fromCushion);
      Future<List<List<Object?>>> events() => server.rows(
        'SELECT kind, amount / 100, reason, became / 100, recovery_date '
        "FROM savings_events WHERE transaction_id = '$id' ORDER BY rev",
      );

      await home.corrected((id, null), to(-200));
      expect(await events(), [
        ['withdrawal', -200, 'The car', 300, null],
      ]);

      await home.corrected((id, null));
      expect(await events(), [
        ['withdrawal', -200, 'The car', 300, null],
        ['cancel', 200, null, 500, null],
      ]);
      expect((await home.history(id)).last, ['deleted', false, true]);
    });

    test('a transfer to a pot, on both sides', () async {
      await live([home]);
      Json purpose(num euros) => _toSavings([(_pot(home.trip), euros)]);
      final (debit, credit) = await home.transfer(
        100,
        to: home.box,
        purpose: purpose(100),
      );

      // Asked for the other side.
      await home.corrected((credit!, debit), to(60));

      for (final (id, sign) in [(debit, -1), (credit, 1)]) {
        expect(
          await home.history(id),
          containsAllInOrder([
            ['amount', sign * 100, sign * 60],
            ['assignment', purpose(100), purpose(60)],
          ]),
        );
      }
      expect(await home.assignmentOf(debit), purpose(60));
    });

    test('a transfer that a rule has set aside, which it stays', () async {
      await live([home]);
      await home.send('saveTransferRule', {
        'toAccountId': home.box,
        'fromAccountId': home.card,
        'amount': _money(77),
        'target': _pot(home.trip),
      });
      final debit = await home.record(-77);
      Future<List<Object?>> transfer() async => (await server.rows(
        'SELECT by_rule, other_account::text, '
        "assignment->'splits'->0->'amount'->'minor' FROM transfers",
      )).single;
      expect(await transfer(), [true, home.box, 7700]);

      await home.corrected((debit, null), to(-70));

      expect(await transfer(), [true, home.box, 7000]);
      // The other side of it, when it comes.
      await home.record(70, on: home.box);
      expect((await home.numbers())['trip'], 670);
      expect(await transfer(), [true, null, 7000]);
    });

    test('a payout, with the reason', () async {
      await live([home]);
      await home.corrected(
        (home.inflow, null),
        {...to(1900), 'reason': 'Counted again'},
      );

      expect(
        await server.rows(
          "SELECT amount / 100, history->0->>'reason', "
          "history->0->'was'->'minor' FROM payouts WHERE id = '${home.payout}'",
        ),
        [
          [1900, 'Counted again', 200000],
        ],
      );
    });
  });

  test('S-26f: AC-196: a balance that has the expense stays', () async {
    await live([home]);
    // The line of 300 and 100 of the reserve: 180 and 60 are left for this one.
    final first = await home.record(-120, purpose: _people);
    go('2027-02-21T13:20:00Z');
    final id = await home.record(
      -240,
      purpose: _people,
      at: '2027-02-20T14:00:00Z',
    );
    await home.notified(-10, balance: 1000);
    final before = await home.numbers();
    expect(before['card'], 1000);
    expect((before['line'], before['reserve']), (0, 40));

    await home.corrected((id, null));

    expect(changed(before, await home.numbers()), {
      'line': 180,
      'reserve': 60,
      'canSpend': -240,
      'everyday': 240,
    });
    expect((await home.row(first)).last, isFalse);
  });

  group('S-26f: a hold that is deleted', () {
    test('AC-183: is cancelled by the bank, for nothing', () async {
      await live([home]);
      final id = await home.notified(-40, isHold: true, purpose: _people);

      await home.corrected((id, null));

      expect(await home.row(id), [
        home.card,
        '-40.0000000000000000',
        '2027-02-20',
        'cancelled',
        false,
      ]);
      expect(await home.assignmentOf(id), isNull);
      expect((await home.history(id)).last, ['assignment', _people, null]);
      await refused((id, null), null, 'notFound');
      await refused((id, null), to(-30), 'notFound');
    });

    test('is cancelled with the entry by hand that it is', () async {
      await live([home]);
      final before = await home.numbers();
      final id = await home.record(-40, intent: 'everyday');
      final hold = await home.notified(-40, isHold: true);
      await home.decide('merge');

      await home.corrected((id, null));

      expect(changed(before, await home.numbers()), isEmpty);
      expect((await home.row(id))[3], 'cancelled');
      expect((await home.row(hold))[3], 'cancelled');
    });

    /// The ids of those that wait for the user.
    Future<List<Object?>> waiting() async => [
      for (final row in await server.rows(
        "SELECT transaction_id::text FROM review_items WHERE status = 'waiting'",
      ))
        row.single,
    ];

    for (final (name, delete) in [
      ('DeleteTransaction', (Sides sides) => home.corrected(sides)),
      (
        'ResolveHold',
        (Sides sides) => home.send('resolveHold', {
          'transactionId': sides.$1,
          'decision': 'cancelled',
        }),
      ),
    ]) {
      test('leaves the other side of its transfer, $name', () async {
        await live([home]);
        final before = await home.numbers();
        final hold = await home.notified(-100, isHold: true);
        final credit = await home.record(100, on: home.cash);
        expect(await home.assignmentOf(hold), _own);

        await delete((hold, credit));

        // The money was put there: the user says what it is.
        expect(changed(before, await home.numbers()), {
          'cash': 100,
          'canSpend': 100,
          'everyday': -100,
          'review': 1,
        });
        expect((await home.row(hold))[3], 'cancelled');
        expect((await home.row(credit)).sublist(3), ['posted', false]);
        expect(await home.assignmentOf(credit), isNull);
        expect(await waiting(), [credit]);
        expect((await home.history(credit)).last, ['assignment', _own, null]);

        await home.send('assign', {
          'transactionId': credit,
          'assignment': _otherIncome,
        });
      });

      test('has set something aside with its transfer: that is taken back '
          'first, $name', () async {
        await live([home]);
        final before = await home.numbers();
        final hold = await home.notified(-100, isHold: true);
        final credit = await home.record(100, on: home.box);
        final purpose = _toSavings([(_pot(home.trip), 100)]);
        await home.send('assign', {
          'transactionId': credit,
          'assignment': purpose,
        });
        expect((await home.numbers())['trip'], 700);

        if (name == 'DeleteTransaction') {
          for (final sides in [(hold, credit), (credit, hold)]) {
            await refused(
              sides,
              null,
              'invalidPayload',
              field('transactionId'),
            );
          }
        } else {
          expect(
            await home.command('resolveHold', {
              'transactionId': hold,
              'decision': 'cancelled',
            }),
            isError(422, 'invalidPayload', field('transactionId')),
          );
        }

        await home.send('unassign', {
          'transactionId': credit,
          'assignment': purpose,
        });
        await delete((hold, credit));

        final after = changed(before, await home.numbers());
        expect((after['trip'], after['card']), (null, null));
        expect((await home.row(hold))[3], 'cancelled');
        expect((await home.row(credit)).last, isFalse);
      });
    }

    for (final (euros, isAsked) in [(100, false), (300, true)]) {
      test('no, its other side of $euros is: the hold stays', () async {
        await live([home]);
        final before = await home.numbers();
        final hold = await home.notified(-euros, isHold: true);
        final credit = await home.record(euros, on: home.cash);
        expect(await home.assignmentOf(hold), _own);

        await home.corrected((credit, hold));

        // As before the two were joined.
        expect(changed(before, await home.numbers()), {
          'card': -euros,
          'canSpend': -euros,
          'everyday': euros,
          if (isAsked) 'review': 1,
        });
        expect((await home.row(hold)).sublist(3), ['hold', false]);
        expect((await home.row(credit)).last, isTrue);
        expect(await waiting(), [if (isAsked) hold]);
      });
    }
  });

  group('S-26f: is refused and changes nothing:', () {
    setUp(() => live([home]));

    test('AC-112: the inflow of a payout, deleted', () async {
      final inflow = (home.inflow, null);
      await refused(inflow, null, 'payoutLinked');
      await refused(inflow, to(1900), 'reasonRequired');
      await refused(inflow, {'date': '2027-02-16'}, 'payoutLinked');
      await refused(inflow, {'accountId': home.cash}, 'payoutLinked');
      await refused(
        inflow,
        {...to(-5), 'reason': 'x'},
        'invalidPayload',
        field('amount'),
      );

      // After the payout has another inflow it can be deleted.
      final right = await home.record(2000);
      await home.send('replacePayoutTransaction', {
        'payoutId': home.payout,
        'transactionId': right,
      });
      await home.corrected(inflow);

      // That of a closed period stays.
      go('2027-03-15T12:00:00Z');
      await home.pay('2027-03-15');
      await refused(
        (right, null),
        {...to(1900), 'reason': 'x'},
        'closedPeriodsNotRewritten',
      );
    });

    test('an open hold, which the bank changes', () async {
      final hold = await home.notified(-40, isHold: true);

      for (final changes in [
        to(-30),
        {'date': '2027-02-19'},
        {'accountId': home.cash},
      ]) {
        await refused(
          (hold, null),
          changes,
          'invalidPayload',
          field('transactionId'),
        );
      }
    });

    test('a transfer without the side that the user has seen', () async {
      final (debit, credit) = await home.transfer(100);
      final other = await home.record(-5);

      for (final seen in [null, other, debit]) {
        for (final changes in [null, to(-80)]) {
          await refused(
            (debit, seen),
            changes,
            'invalidPayload',
            field('otherSideId'),
          );
        }
      }

      await refused(
        (other, debit),
        to(-80),
        'invalidPayload',
        field('otherSideId'),
      );
      await refused((debit, credit), to(80), 'invalidPayload', field('amount'));
      // Also when it is not known what it is for.
      await server.rows(
        "UPDATE transfers SET assignment = NULL WHERE debit_tx = '$debit'",
      );
      await refused((debit, credit), to(80), 'invalidPayload', field('amount'));
    });

    test('one that does not count on its own', () async {
      await home.merged(-50);
      final [[child]] = await server.rows(
        'SELECT id::text FROM transactions WHERE merged_into IS NOT NULL',
      );

      for (final changes in [null, to(-40)]) {
        await refused(
          (child! as String, null),
          changes,
          'invalidPayload',
          field('transactionId'),
        );
      }
    });

    test('another sign of what is only for an expense', () async {
      for (final purpose in [
        _people,
        _event(home.birthday),
        _largeOther,
        _fromGoal(home.trip),
      ]) {
        final id = await home.record(
          -50,
          on: purpose['type'] == 'fromGoal' ? home.box : null,
          purpose: purpose,
        );
        await refused((id, null), to(50), 'invalidPayload', field('amount'));
      }

      final (paid, _) = await home.paid(300);
      await refused((paid, null), to(300), 'invalidPayload', field('amount'));
    });

    test('an account that does not fit', () async {
      final (debit, credit) = await home.transfer(100);
      await refused(
        (debit, credit),
        {'accountId': home.cash},
        'invalidPayload',
        field('accountId'),
      );

      // The account of the pot, and one that is not.
      final saved = await home.transfer(
        100,
        to: home.box,
        purpose: _toSavings([(_pot(home.trip), 100)]),
      );
      await refused(
        (saved.$2!, saved.$1),
        {'accountId': home.cash},
        'invalidPayload',
        field('accountId'),
      );
      await refused(
        saved,
        {'accountId': home.box},
        'invalidPayload',
        field('accountId'),
      );
      // From another account of the user it is the same.
      await home.corrected(saved, {'accountId': home.cash});
      expect((await home.row(saved.$1)).first, home.cash);

      final spent = await home.record(
        -100,
        on: home.box,
        purpose: _fromGoal(home.trip),
      );
      await refused(
        (spent, null),
        {'accountId': home.card},
        'invalidPayload',
        field('accountId'),
      );
    });

    test('money that is spent already, or that is of two pots', () async {
      final put = await home.record(
        100,
        on: home.box,
        purpose: _toSavings([(_pot(home.trip), 100)]),
      );
      await home.record(-680, on: home.box, purpose: _fromGoal(home.trip));

      await refused(
        (put, null),
        to(70),
        'savingsUsed',
        {
          'list': [home.trip],
        },
      );
      await refused(
        (put, null),
        null,
        'savingsUsed',
        {
          'list': [home.trip],
        },
      );
      await home.corrected((put, null), to(80));
      expect((await home.numbers())['trip'], 0);

      final both = await home.record(
        100,
        on: home.box,
        purpose: _toSavings([(_pot(home.bike), 50), (_cushion, 50)]),
      );
      await refused((both, null), to(80), 'splitMismatch');
      // Its day is another thing.
      await home.corrected((both, null), {'date': '2027-02-19'});
    });

    test('a goal that is gone', () async {
      final put = await home.record(
        100,
        on: home.box,
        purpose: _toSavings([(_pot(home.trip), 100)]),
      );
      final spent = await home.record(
        -500,
        on: home.box,
        purpose: _fromGoal(home.trip),
      );
      await home.send('archiveGoal', {
        'goalId': home.trip,
        'moveTo': {'kind': 'release'},
      });

      for (final (id, changes) in [
        (put, to(120)),
        (put, to(80)),
        (spent, to(-400)),
        (spent, to(-600)),
      ]) {
        await refused(
          (id, null),
          changes,
          'savingsUsed',
          {
            'list': [home.trip],
          },
        );
      }
    });
  });

  test('S-26f: the day and the account of a transfer', () async {
    await live([home]);
    final sides = await home.transfer(100);
    final before = await home.numbers();

    await home.corrected(sides, {'date': '2027-02-18', 'time': '10:30'});

    for (final id in [sides.$1, sides.$2]) {
      expect((await home.row(id!))[2], '2027-02-18');
      expect((await home.history(id)).last, [
        'occurredAt',
        isNotNull,
        '2027-02-18T09:30:00.000Z',
      ]);
    }
    expect(changed(before, await home.numbers()), isEmpty);
  });

  test('S-26f: a line of a statement has only a day', () async {
    await live([home]);
    final id = await home.imported(-50, '2027-02-19');

    await refused(
      (id, null),
      {'time': '10:00'},
      'invalidPayload',
      field('time'),
    );
    await refused((id, null), {'date': '2027-02-21'}, 'futureDate');
    await home.corrected((id, null), {...to(-45), 'date': '2027-02-18'});

    expect((await home.row(id)).sublist(1, 3), [
      '-45.0000000000000000',
      '2027-02-18',
    ]);
    expect(await home.history(id), [
      ['amount', -50, -45],
      ['occurredOn', '2027-02-19', '2027-02-18'],
    ]);
  });

  test('S-26f: a line moved to the day before a balance is in it', () async {
    await live([home]);
    // It was after the balance of its day, so before the period began.
    await home.balance(800, at: '2027-02-14T10:00:00Z');
    final id = await home.imported(-50, '2027-02-14');
    await home.balance(2750);
    final before = await home.numbers();

    await home.corrected((id, null), {'date': '2027-02-13'});

    expect(changed(before, await home.numbers()), {'everyday': 50});
  });

  group('S-26f: a merged transaction', () {
    test('has the new values in all its records', () async {
      await live([home]);
      final id = await home.merged(-50);
      await home.balance(500, on: home.cash, at: '2027-02-20T10:00:00Z');

      await home.corrected(
        (id, null),
        {...to(-45), 'date': '2027-02-19', 'accountId': home.cash},
      );

      expect(
        await server.rows(
          'SELECT DISTINCT amount / 100, account_id::text, occurred_on::text '
          'FROM transactions '
          "WHERE id = '$id' OR merged_into = '$id'",
        ),
        [
          [-45, home.cash, '2027-02-19'],
        ],
      );
      // The balance did not know it.
      expect((await home.numbers())['cash'], 500);
    });

    test('has them also after it is taken apart', () async {
      await live([home]);
      final before = await home.numbers();
      final ref = server.random.uuid();
      Future<void> notify([Json? parsed]) => home.send('recordNotification', {
        'sourceRef': ref,
        'notificationKey': ref.replaceAll('-', '') * 2,
        'package': 'com.example.bank',
        'postedAt': server.clock.now().toIso8601String(),
        'parsed': ?parsed,
      });
      await home.notified(-1);
      await notify();
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE kind = 'unrecognized'",
      );
      await home.send('recordTransaction', {
        'accountId': home.card,
        'amount': _money(-50),
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
        'replacesReviewItemId': item,
      });
      // The bank knows better.
      await notify({
        'amount': _money(-51),
        'isHold': false,
        'balanceKind': 'available',
      });
      await home.decide('merge');
      final [[child, id]] = await server.rows(
        'SELECT id::text, merged_into::text FROM transactions '
        'WHERE merged_into IS NOT NULL',
      );
      expect(changed(before, await home.numbers())['everyday'], 52);

      await home.corrected((id! as String, null), to(-45));
      expect(changed(before, await home.numbers())['everyday'], 46);

      await home.send('unmerge', {'transactionId': child});
      expect(changed(before, await home.numbers())['everyday'], 91);
    });

    test('is deleted with all its records', () async {
      await live([home]);
      final before = await home.numbers();
      final id = await home.merged(-50);
      final [[child]] = await server.rows(
        "SELECT id::text FROM transactions WHERE merged_into = '$id'",
      );

      await home.corrected((id, null));

      expect(changed(before, await home.numbers()), isEmpty);
      expect(
        await home.command('unmerge', {'transactionId': child}),
        isError(422, 'notFound'),
      );
    });
  });

  group('S-26f: an unknown transaction of a balance', () {
    late String unknown;
    late Numbers before;

    setUp(() async {
      await live([home]);
      before = await home.numbers();
      // 1000 + 2000 + 2000 - 200 = 2800, without the payout of January.
      await home.balance((before['card']! as num) - 400);
      final [[id]] = await server.rows(
        "SELECT id::text FROM transactions WHERE kind = 'discrepancy'",
      );
      unknown = id! as String;
    });

    test('is everyday spending when it is deleted', () async {
      await home.corrected((unknown, null));

      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 400,
      });

      // What came late is a part of it, and nothing is asked again.
      await home.record(-150, at: '2027-02-20T11:00:00Z', purpose: _largeOther);
      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 250,
      });

      // More than all of it is another unknown one.
      await home.record(-550, at: '2027-02-20T11:10:00Z', purpose: _largeOther);
      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': -300,
        'review': 1,
      });
    });

    test('is it also when it was for something before', () async {
      await home.send('assign', {
        'transactionId': unknown,
        'assignment': _people,
      });
      await home.corrected((unknown, null));
      await home.record(-250, at: '2027-02-20T11:00:00Z', purpose: _largeOther);

      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 150,
      });
    });

    test('is not taken for a late one when it is deleted', () async {
      await home.corrected((unknown, null));
      await home.record(-400, at: '2027-02-20T11:00:00Z', intent: 'everyday');

      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 400,
      });
    });

    test('has the amount of its balance until it is for something', () async {
      for (final changes in [
        to(-300),
        {'date': '2027-02-19'},
        {'accountId': home.cash},
      ]) {
        await refused(
          (unknown, null),
          changes,
          'invalidPayload',
          field('transactionId'),
        );
      }

      await home.send('assign', {
        'transactionId': unknown,
        'assignment': _people,
      });
      await refused(
        (unknown, null),
        {'date': '2027-02-19'},
        'invalidPayload',
        field('transactionId'),
      );

      // The rest of the difference is unknown again.
      await home.corrected((unknown, null), to(-150));
      expect(changed(before, await home.numbers()), {
        'card': -400,
        'line': -150,
        'canSpend': -250,
        'everyday': 250,
        'review': 1,
      });
    });

    test('is a side of a transfer that is deleted', () async {
      final credit = await home.record(400, on: home.box);
      await home.send('assign', {
        'transactionId': unknown,
        'assignment': _toSavings([(_pot(home.trip), 400)]),
      });
      expect((await home.numbers())['trip'], 1000);
      final [[other]] = await server.rows(
        'SELECT o.id::text FROM transactions t JOIN transactions o '
        'ON o.transfer_id = t.transfer_id AND o.id <> t.id '
        "WHERE t.id = '$unknown'",
      );
      expect(other, credit);

      await home.corrected((credit, unknown));

      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 400,
      });

      // As any other deleted one it has room for what comes late.
      await home.record(-150, at: '2027-02-20T11:00:00Z', purpose: _largeOther);
      expect(changed(before, await home.numbers()), {
        'card': -400,
        'canSpend': -400,
        'everyday': 250,
      });
    });
  });

  group('S-26f: after a correction of a transaction without a purpose', () {
    setUp(() => live([home]));

    test('two that match are a transfer', () async {
      final debit = await home.record(-90, intent: 'everyday');
      await home.record(100, on: home.cash, intent: 'everyday');
      expect(await home.assignmentOf(debit), isNull);

      await home.corrected((debit, null), to(-100));

      expect(await home.assignmentOf(debit), _own);
    });

    test('it can be the same as another one', () async {
      await home.notified(-50);
      final id = await home.record(-45, intent: 'everyday');
      expect((await home.numbers())['review'], 0);

      await home.corrected((id, null), to(-50));
      expect((await home.numbers())['review'], 1);
      await home.decide('merge');
    });

    test('what waits for the user waits once', () async {
      final id = await home.record(-300);
      await home.corrected((id, null), to(-310));
      expect((await home.numbers())['review'], 1);

      await home.record(320, on: home.box);
      expect((await home.numbers())['review'], 2);
      await home.corrected((id, null), to(-320));
      expect((await home.numbers())['review'], 1);

      // Only whether it is the same as the other one.
      await home.notified(-330);
      final late = await home.record(-340);
      expect((await home.numbers())['review'], 3);
      await home.corrected((late, null), to(-330));
      expect(
        await server.rows(
          "SELECT kind FROM review_items WHERE transaction_id = '$late' "
          "AND status = 'waiting'",
        ),
        [
          ['duplicate'],
        ],
      );
    });

    test('what the user has said stays', () async {
      await home.notified(-50);
      final people = await home.record(-45, purpose: _people);
      await home.corrected((people, null), to(-50));
      expect(await home.assignmentOf(people), _people);
      expect((await home.numbers())['review'], 0);

      final id = await home.record(-300);
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE status = 'waiting'",
      );
      await home.send('markEveryday', {'reviewItemId': item});
      await home.record(320, on: home.cash, purpose: _otherIncome);

      await home.corrected((id, null), to(-320));

      expect(await home.assignmentOf(id), {'type': 'everyday'});
    });
  });

  // One user makes mistakes and corrects them, the other one enters everything
  // right at once: in the end both have the same.
  for (final seed in [1, 2, 3, 4]) {
    test(
      'S-26f: corrected is the same as entered right (seed $seed)',
      timeout: const Timeout(Duration(minutes: 3)),
      () async {
        final random = Random(seed);
        final right = _Household(server, 'boris');
        final homes = [home, right];

        for (final home in homes) {
          home.given = 10;
        }

        await live(homes);
        final closed = await home.closedPeriods();
        final mistakes = <Future<void> Function()>[];
        // Of different amounts: no two of them are the same or a transfer.
        var cents = 0;
        num amount() => 5 + random.nextInt(20) + ++cents / 100;
        String day() => switch (random.nextInt(3)) {
          0 => '2027-02-${15 + random.nextInt(5)}',
          1 => '2027-01-${16 + random.nextInt(15)}',
          _ => '2027-02-0${1 + random.nextInt(9)}',
        };
        final kinds = <(int, Json Function(_Household home, num euros)?)>[
          (-1, null),
          (-1, (_, _) => _people),
          (-1, (_, _) => _people),
          (-1, (_, _) => _largeOther),
          (1, (_, _) => _otherIncome),
          (-1, (home, _) => _event(home.birthday)),
          (-1, (home, _) => _fromGoal(home.trip)),
          (-1, (_, _) => _fromCushion),
          (1, (home, euros) => _toSavings([(_pot(home.bike), euros)])),
          (1, (_, euros) => _toSavings([(_cushion, euros)])),
          (0, (_, _) => _own),
          (0, (home, euros) => _toSavings([(_pot(home.trip), euros)])),
        ];

        /// Enters it for [home].
        Future<Sides> enter(
          _Household home,
          (int, Json Function(_Household, num)?) kind,
          num euros,
          String day,
          bool isCash,
        ) async {
          final (sign, purposeOf) = kind;
          final purpose = purposeOf?.call(home, euros);
          final isOfPots = const [
            'toSavings',
            'fromGoal',
            'fromCushion',
          ].contains(purpose?['type']);
          final at = '${day}T11:00:00.000Z';
          final from = isCash ? home.cash : home.card;

          if (sign == 0) {
            final credit = await home.record(
              euros,
              on: isOfPots
                  ? home.box
                  : isCash
                  ? home.card
                  : home.cash,
              at: at,
            );
            final debit = await home.record(-euros, on: from, at: at);
            await home.send('assign', {
              'transactionId': debit,
              'assignment': purpose,
            });

            return (debit, credit);
          }

          final id = await home.record(
            sign * euros,
            on: isOfPots ? home.box : from,
            at: at,
            purpose: purpose,
            intent: purpose == null ? 'everyday' : 'review',
          );

          return (id, null);
        }

        for (var step = 0; step < 24; step++) {
          final kind = kinds[random.nextInt(kinds.length)];
          final (euros, date, isCash) = (amount(), day(), random.nextBool());
          final isExtra = random.nextInt(3) == 0;
          final isOtherDay = random.nextBool();
          final isOtherAccount = kind.$1 != 0 && random.nextBool();
          final wrong = await enter(
            home,
            kind,
            random.nextBool() ? amount() : euros,
            isOtherDay ? day() : date,
            isCash,
          );

          if (!isExtra) await enter(right, kind, euros, date, isCash);

          mistakes.add(
            () => home.corrected(
              wrong,
              isExtra
                  ? null
                  : {
                      ...to((kind.$1 == 0 ? -1 : kind.$1) * euros),
                      'date': date,
                    },
            ),
          );

          // An expense that was on the other account.
          if (isOtherAccount && kind.$2 == null && !isExtra) {
            await home.corrected(wrong, {
              'accountId': isCash ? home.card : home.cash,
            });
            mistakes.add(
              () => home.corrected(wrong, {
                'accountId': isCash ? home.cash : home.card,
              }),
            );
          }

          while (mistakes.length > random.nextInt(8)) {
            await mistakes.removeAt(random.nextInt(mistakes.length))();
          }

          if (mistakes.isEmpty) {
            expect(
              await home.numbers(),
              await right.numbers(),
              reason: 'step $step',
            );
          }
        }

        for (final correct in mistakes) {
          await correct();
        }

        expect(await home.numbers(), await right.numbers());
        expect(await home.closedPeriods(), closed);
      },
    );
  }
}
