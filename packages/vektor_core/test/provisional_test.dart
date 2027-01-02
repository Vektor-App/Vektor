import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import 'full_feed.dart';

const _card = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _cash = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';
const _savings = '3f2504e0-4f89-41d3-9a0c-0305e82c3303';
const _archived = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';
const _payment = '3f2504e0-4f89-41d3-9a0c-0305e82c3304';
final _currency = currencies['EUR']!;

Money _eur(int whole) => Money(whole * 100, _currency);

/// A moment of December 24.
DateTime _at(int hour) => DateTime.utc(2026, 12, 24, hour);

BalanceView _balance(
  String id,
  int available, {
  int? posted,
  int holds = 0,
  int? besides,
  DateTime? asOf,
  DateTime? firstAt,
}) => BalanceView(
  accountId: id,
  available: _eur(available),
  posted: posted == null ? null : _eur(posted),
  source: BalanceSource.notification,
  asOf: asOf ?? _at(9),
  holds: _eur(holds),
  besides: besides == null ? null : _eur(besides),
  firstAt: firstAt,
);

/// 1,000 on the card, 200 in cash, 5,000 in the savings, 300 to pay: 900 until
/// the payout.
FeedView _feed({
  BalanceView? card,
  BalanceView? cash,
  DateTime? balanceAsOf,
  List<Warning> warnings = const [LineNotSet()],
}) {
  final balances = [
    card ?? _balance(_card, 1000),
    cash ?? _balance(_cash, 200),
    _balance(_savings, 5000),
  ];
  final everyday = [
    for (final BalanceView(:accountId, :available) in balances.take(2))
      CanSpendItem(id: accountId, amount: available),
  ];
  final sum = everyday.first.amount + everyday.last.amount;

  return FeedView(
    rev: 7,
    computedFor: LocalDate(2026, 12, 24),
    current: CurrentPeriodView(
      kind: PeriodKind.regular,
      start: LocalDate(2026, 12, 15),
      balances: balances,
      archivedBalances: [_balance(_archived, 120)],
      reviewCount: 2,
    ),
    canSpend: CanSpendView(
      untilPayout: sum - _eur(300),
      terms: [
        CanSpendTerm(
          kind: CanSpendTermKind.balances,
          amount: sum,
          items: everyday,
        ),
        CanSpendTerm(
          kind: CanSpendTermKind.payments,
          amount: _eur(-300),
          items: [CanSpendItem(id: _payment, amount: _eur(-300))],
        ),
      ],
      nextExpectedPayout: LocalDate(2027, 1, 15),
      balanceAsOf: balanceAsOf,
    ),
    warnings: warnings,
  );
}

PendingTransaction _spent(
  int amount, {
  String on = _card,
  int hour = 10,
  bool isHold = false,
  String? key,
  bool replacesKnownHold = false,
}) => PendingTransaction(
  accountId: on,
  amount: _eur(-amount),
  occurredAt: _at(hour),
  isHold: isHold,
  notificationKey: key,
  replacesKnownHold: replacesKnownHold,
);

PendingBalance _entered(
  int amount, {
  String on = _card,
  int hour = 10,
  BalanceKind kind = BalanceKind.available,
}) => PendingBalance(
  accountId: on,
  amount: _eur(amount),
  kind: kind,
  at: _at(hour),
  source: BalanceSource.manual,
);

BalanceView _on(FeedView feed, [String id = _card]) =>
    feed.current.balances.singleWhere((balance) => balance.accountId == id);

/// The terms still make the number.
void _expectSums(FeedView feed) {
  final CanSpendView(:untilPayout, :terms) = feed.canSpend;
  Money sum(Iterable<Money> amounts) => amounts.fold(_eur(0), (a, b) => a + b);

  expect(sum(terms.map((term) => term.amount)), untilPayout);
  for (final term in terms) {
    expect(sum(term.items.map((item) => item.amount)), term.amount);
  }
}

void main() {
  test('S-26c: a record on an archived account changes no number', () {
    final feed = _feed();
    final shown = ProvisionalFeed.apply(feed, [_spent(30, on: _archived)]);

    expect(shown.canSpend.untilPayout, _eur(900));
    expect(shown.current.archivedBalances, feed.current.archivedBalances);
    expect(shown.current.archivedBalances, hasLength(1));
  });

  test('only the silence of an app that is heard here goes', () {
    final silences = [
      for (final (deviceId, package) in [
        ('here', 'com.bank'),
        ('here', 'com.other'),
        ('there', 'com.bank'),
      ])
        Silence(
          deviceId: deviceId,
          package: package,
          appLabel: 'Bank',
          days: 4,
        ),
    ];
    final feed = _feed(warnings: [...silences, const LineNotSet()]);
    final heard = {(deviceId: 'here', package: 'com.bank')};

    final shown = ProvisionalFeed.apply(feed, const [], heard: heard);
    expect(shown.warnings, feed.warnings.skip(1));
    // The numbers are still those of the server.
    expect(shown.provisional, isFalse);
    expect(shown.canSpend.untilPayout, _eur(900));

    final spent = ProvisionalFeed.apply(feed, [_spent(30)], heard: heard);
    expect(spent.warnings, feed.warnings.skip(1));
    expect(spent.provisional, isTrue);
  });

  test('S-1a: an unsent expense of 30 lowers "can spend" by 30', () {
    final feed = _feed();

    final shown = ProvisionalFeed.apply(feed, [_spent(30)]);

    expect(shown.canSpend.untilPayout, _eur(870));
    expect(_on(shown).available, _eur(970));
    expect(shown.canSpend.terms.first.items.first.amount, _eur(970));
    _expectSums(shown);
    expect(shown.provisional, isTrue);

    // Everything else is as the server has sent it.
    expect(feed.canSpend.untilPayout, _eur(900));
    expect(_on(shown, _cash).available, _eur(200));
    expect(shown.canSpend.terms.last.amount, _eur(-300));
    expect(shown.canSpend.nextExpectedPayout, LocalDate(2027, 1, 15));
    expect(shown.current.reviewCount, 2);
    expect(shown.current.start, LocalDate(2026, 12, 15));
    expect(shown.warnings, hasLength(1));
    expect(shown.rev, 7);
  });

  test('S-1a: every other field is as the server has sent it', () {
    final feed = fullFeed();

    final shown = ProvisionalFeed.apply(FeedView.fromJson(feed), [_spent(30)]);

    final balance =
        ((feed['current']! as Map)['balances'] as List).single as Map;
    final canSpend = feed['canSpend']! as Map;
    final term = (canSpend['terms'] as List).first as Map;
    final available = _eur(870).toJson();
    balance['available'] = available;
    balance['posted'] = _eur(970).toJson();
    canSpend['untilPayout'] = _eur(570).toJson();
    term['amount'] = available;
    term['items'] = [
      {'id': _card, 'amount': available},
    ];
    expect(shown.toJson(), feed);
  });

  test('S-1a: nothing unsent is the feed of the server', () {
    final feed = _feed();

    expect(ProvisionalFeed.apply(feed, []), same(feed));
    expect(feed.provisional, isFalse);
  });

  test('S-1b: a posting that a posted balance has already ends its hold', () {
    final shown = ProvisionalFeed.apply(
      _feed(card: _balance(_card, 900, posted: 1000, holds: -100)),
      [_spent(100, hour: 8, replacesKnownHold: true)],
    );

    expect(_on(shown).available, _eur(1000));
    expect(_on(shown).posted, _eur(1000));
    expect(_on(shown).holds, _eur(0));
  });

  test('what archiving would change besides the balance is kept', () {
    for (final record in [_spent(30, hour: 11), _entered(700)]) {
      final shown = ProvisionalFeed.apply(
        _feed(card: _balance(_card, 1000, besides: -40)),
        [record],
      );

      expect(_on(shown).available, isNot(_eur(1000)));
      expect(_on(shown).besides, _eur(-40));
    }
  });

  test('#129 the first balance stays the first one', () {
    for (final record in [_spent(30, hour: 11), _entered(700)]) {
      final shown = ProvisionalFeed.apply(
        _feed(card: _balance(_card, 1000, firstAt: _at(7))),
        [record],
      );

      expect(_on(shown).available, isNot(_eur(1000)));
      expect(_on(shown).firstAt, _at(7));
    }
  });

  test('what comes late is counted by its time', () {
    for (final (records, left) in [
      // The balance does not have the purchase in it.
      ([_spent(30, hour: 11), _entered(700)], 670),
      ([_spent(30, hour: 11), _spent(20), _entered(700)], 670),
      // The hold comes after its posting.
      (
        [_spent(45, key: 'a', hour: 11), _spent(45, isHold: true, key: 'a')],
        955,
      ),
    ]) {
      final shown = ProvisionalFeed.apply(_feed(), records);
      expect(_on(shown).available, _eur(left));
    }
  });

  test('S-1b: an unsent posting replaces the unsent hold', () {
    final hold = _spent(45, isHold: true, key: 'a');
    final held = ProvisionalFeed.apply(_feed(), [hold]);
    expect(_on(held).available, _eur(955));
    expect(_on(held).holds, _eur(-45));

    final posted = ProvisionalFeed.apply(_feed(), [
      hold,
      _spent(45, key: 'a', hour: 11),
    ]);
    expect(_on(posted).available, _eur(955));
    expect(_on(posted).holds, _eur(0));
    expect(posted.canSpend.untilPayout, _eur(855));

    // One posting for each hold.
    for (final other in [
      _spent(45, key: 'b'),
      _spent(46, key: 'a'),
      _spent(45, key: 'a', on: _cash),
      _spent(45),
    ]) {
      final both = ProvisionalFeed.apply(_feed(), [hold, other]);
      expect(
        both.canSpend.untilPayout,
        _eur(855) + other.amount,
        reason: '${other.notificationKey} ${other.amount}',
      );
    }

    final twice = ProvisionalFeed.apply(_feed(), [
      hold,
      _spent(45, key: 'a'),
      _spent(45, key: 'a'),
    ]);
    expect(twice.canSpend.untilPayout, _eur(810));

    final before = ProvisionalFeed.apply(_feed(), [
      _spent(45, isHold: true, key: 'a', hour: 11),
      _spent(45, key: 'a'),
    ]);
    expect(before.canSpend.untilPayout, _eur(810));
  });

  test('a posting replaces a hold that the server has', () {
    final feed = _feed(card: _balance(_card, 955, posted: 1000, holds: -45));

    final shown = ProvisionalFeed.apply(feed, [
      _spent(45, key: 'a', replacesKnownHold: true),
    ]);

    expect(_on(shown).available, _eur(955));
    expect(_on(shown).holds, _eur(0));
    expect(_on(shown).posted, _eur(955));
    expect(shown.canSpend.untilPayout, feed.canSpend.untilPayout);
  });

  test('an unsent balance takes the place of the old one', () {
    final shown = ProvisionalFeed.apply(_feed(), [
      _spent(30),
      _entered(700, hour: 12),
      _spent(20, hour: 13),
    ]);

    expect(_on(shown).available, _eur(680));
    expect(_on(shown).source, BalanceSource.manual);
    expect(_on(shown).asOf, _at(12));
    expect(shown.canSpend.untilPayout, _eur(580));
    _expectSums(shown);
  });

  test('a balance from before the one of the server changes nothing', () {
    final shown = ProvisionalFeed.apply(_feed(), [_entered(700, hour: 8)]);

    expect(_on(shown).available, _eur(1000));
    expect(_on(shown).asOf, _at(9));
    expect(shown.canSpend.untilPayout, _eur(900));
  });

  test('a posted balance does not have the holds in it', () {
    final feed = _feed(card: _balance(_card, 1000, holds: -40));

    final shown = ProvisionalFeed.apply(feed, [
      _entered(990, kind: BalanceKind.posted),
    ]);
    expect(_on(shown).available, _eur(950));
    expect(_on(shown).posted, _eur(990));

    final later = ProvisionalFeed.apply(shown, [
      _spent(10, hour: 11),
      _spent(5, hour: 11, isHold: true),
    ]);
    expect(_on(later).available, _eur(935));
    expect(_on(later).posted, _eur(980));

    // An available one has them, so it says nothing about the posted.
    final available = ProvisionalFeed.apply(later, [_entered(900, hour: 12)]);
    expect(_on(available).posted, isNull);
    expect(_on(available).holds, _eur(-45));
  });

  test('what was spent before the balance is in it already', () {
    final feed = _feed();

    for (final hour in [8, 9]) {
      final shown = ProvisionalFeed.apply(feed, [_spent(30, hour: hour)]);
      expect(shown.canSpend.untilPayout, _eur(900), reason: '$hour:00');
      expect(_on(shown).available, _eur(1000));
    }
  });

  test('a hold from before a posted balance is not in it', () {
    for (final (posted, left) in [(1000, 970), (null, 1000)]) {
      final feed = _feed(card: _balance(_card, 1000, posted: posted));

      for (final hour in [8, 9]) {
        final shown = ProvisionalFeed.apply(feed, [
          _spent(30, hour: hour, isHold: true),
        ]);
        expect(_on(shown).available, _eur(left), reason: '$posted, $hour:00');
        expect(_on(shown).posted, posted == null ? null : _eur(posted));
        expect(_on(shown).holds, _eur(-30));
      }
    }
  });

  test('the savings are not in "can spend"', () {
    final shown = ProvisionalFeed.apply(_feed(), [
      _spent(100, on: _savings),
      _entered(4000, on: _savings, hour: 11),
    ]);

    expect(_on(shown, _savings).available, _eur(4000));
    expect(shown.canSpend.untilPayout, _eur(900));
    _expectSums(shown);
  });

  test('an account that the feed does not have changes nothing', () {
    final shown = ProvisionalFeed.apply(_feed(), [_spent(30, on: _payment)]);

    expect(shown.canSpend.untilPayout, _eur(900));
    expect(shown.provisional, isTrue);
  });

  test('"by the balance as of" follows a new balance', () {
    final old = DateTime.utc(2026, 12, 19);
    final older = DateTime.utc(2026, 12, 18);
    DateTime? asOf(BalanceView cash) => ProvisionalFeed.apply(
      _feed(
        card: _balance(_card, 1000, asOf: older),
        cash: cash,
        balanceAsOf: older,
      ),
      [_entered(900)],
    ).canSpend.balanceAsOf;

    expect(asOf(_balance(_cash, 200)), isNull);
    // The other account is too old as well.
    expect(asOf(_balance(_cash, 200, asOf: old)), old);
    // Exactly 72 hours is not too old.
    expect(
      asOf(_balance(_cash, 200, asOf: DateTime.utc(2026, 12, 21, 10))),
      isNull,
    );
    // Of a transaction it says nothing new.
    expect(
      ProvisionalFeed.apply(
        _feed(
          card: _balance(_card, 1000, asOf: older),
          balanceAsOf: older,
        ),
        [_spent(30)],
      ).canSpend.balanceAsOf,
      older,
    );
  });
}
