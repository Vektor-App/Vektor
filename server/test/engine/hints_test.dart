import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

final _starts = [
  day('2026-01-15'),
  for (var month = 2; month <= 9; month++) day('2026-0$month-15'),
];

/// Everyday spending of 900 is planned. The initial period, in which 777 is
/// spent, is followed by a closed period for each of [spent] and an open one.
FeedView _feed(List<num> spent, {num now = 0}) {
  final starts = _starts.take(spent.length + 2).toList();
  final amounts = [777, ...spent, now];

  return FeedBuilder.build(
    state(
      snapshots: [balance(10000, '01-15 10:00')],
      transactions: [
        for (final (i, start) in starts.indexed)
          tx(-amounts[i], '2026-0${start.month}-20 12:00', id: 'tx$i'),
      ],
      planItems: [
        item('schedule', const IncomeSchedule(day: 15, accountId: card)),
        item(
          'income',
          ExpectedIncome(
            usual: IncomeAmount(eur(2000)),
            cautious: IncomeAmount(eur(1500)),
          ),
        ),
        item('everyday', EverydaySpending(eur(900))),
      ],
      periods: [
        for (final (i, start) in starts.indexed)
          PeriodRef(
            id: '$i',
            kind: i == 0 ? PeriodKind.initial : PeriodKind.regular,
            start: start,
            end: starts.elementAtOrNull(i + 1),
            payoutId: i == 0 ? null : 'payout$i',
            nextExpectedDate: _starts.elementAtOrNull(i + 1),
          ),
      ],
    ),
    at('0${starts.last.month}-25 12:00'),
  );
}

(Money?, int) _hint(List<num> spent) {
  final Hint(:amount, :periods) = _feed(spent).hints.everyday;

  return (amount, periods);
}

void main() {
  test('S-5c: everyday spending hint', () {
    // AC-140: only the initial period is closed.
    expect(_hint([]), (null, 0));
    expect(_hint([100]), (eur(100), 1));

    // AC-192: half to even.
    expect(_hint([100, 100.01]), (eur(100), 2));
    expect(_hint([100.01, 100.02]), (eur(100.02), 2));
    expect(_hint([100, 100, 100.01]), (eur(100), 3));
    expect(_hint([100, 100.01, 100.01]), (eur(100.01), 3));

    // AC-54: 900 stays the plan of every payout.
    final feed = _feed([100]);
    expect(feed.payouts, hasLength(12));

    for (final (i, payout) in feed.payouts.indexed) {
      expect(payout.deductions.single.amount, eur(-900));

      if (i > 0) {
        final before = feed.payouts[i - 1].freeBalance;
        expect(payout.freeBalance.usual - before.usual, eur(1100));
        expect(payout.freeBalance.cautious - before.cautious, eur(600));
      }
    }
  });

  test('the hint is of the last 6 closed periods', () {
    expect(_hint([5000, 1, 2, 3, 4, 5, 6]), (eur(3.5), 6));
  });

  test('more refunds than spending round to even too', () {
    expect(_hint([-100, -100.01]), (eur(-100), 2));
    expect(_hint([-100.01, -100.02]), (eur(-100.02), 2));
  });

  test('the everyday spending of the open period is shown', () {
    final CurrentPeriodView(:everydaySpent, :everydayLeft) = _feed([
      100,
    ], now: 250).current;

    expect(everydaySpent, eur(250));
    expect(everydayLeft, eur(650));
  });

  test('S-15f, AC-191: what waits is spent, but not in the hints', () {
    FeedView feed({required bool isWaiting}) => FeedBuilder.build(
      state(
        snapshots: [balance(1000, '01-15 10:00')],
        transactions: [
          tx(-100, '02-20 12:00', id: 'coffee'),
          tx(-200, '02-21 12:00', id: 'large'),
          tx(300, '02-22 12:00', id: 'inflow'),
        ],
        reviewItems: [
          if (isWaiting) ...const [
            ReviewItem(
              id: 'a',
              kind: ReviewItemKind.large,
              transactionId: 'large',
            ),
            ReviewItem(
              id: 'b',
              kind: ReviewItemKind.discrepancy,
              transactionId: 'inflow',
            ),
          ],
        ],
        periods: [
          for (final (i, start) in _starts.take(3).indexed)
            PeriodRef(
              id: '$i',
              kind: i == 0 ? PeriodKind.initial : PeriodKind.regular,
              start: start,
              end: i == 2 ? null : _starts[i + 1],
            ),
        ],
      ),
      at('03-25 12:00'),
    );

    final waiting = feed(isWaiting: true);
    expect(waiting.canSpend.untilPayout, eur(1000));
    expect(waiting.current.balances.single.available, eur(1000));
    expect(waiting.hints.everyday.amount, eur(100));
    expect(waiting.hints.line.amount, isNull);

    // Marked as everyday.
    final reviewed = feed(isWaiting: false);
    expect(reviewed.canSpend.untilPayout, eur(1000));
    expect(reviewed.hints.everyday.amount, eur(0));
  });

  /// After the initial period, in which 999 was spent on people, and a closed
  /// one for each of [spent].
  FeedView people(List<List<num>> spent, {PlanItem? planned}) {
    final starts = _starts.take(spent.length + 2).toList();
    final amounts = [
      [999],
      ...spent,
      // The open one.
      [888],
    ];

    return FeedBuilder.build(
      state(
        snapshots: [balance(10000, '01-15 10:00')],
        transactions: [
          for (final (i, start) in starts.indexed)
            for (final (j, amount) in amounts[i].indexed)
              tx(
                -amount,
                '2026-0${start.month}-20 12:00',
                id: 'people$i-$j',
                assignment: const PeopleUnexpected(),
              ),
          // Waits for the review, and is for something else.
          tx(-5000, '2026-02-21 12:00', id: 'waiting'),
          tx(
            -7000,
            '2026-02-21 12:00',
            id: 'other',
            assignment: const LargeOther(),
          ),
        ],
        planItems: [?planned],
        periods: [
          for (final (i, start) in starts.indexed)
            PeriodRef(
              id: '$i',
              kind: i == 0 ? PeriodKind.initial : PeriodKind.regular,
              start: start,
              end: starts.elementAtOrNull(i + 1),
            ),
        ],
      ),
      at('0${starts.last.month}-25 12:00'),
    );
  }

  Hint line(List<List<num>> spent) => people(spent).hints.line;

  test('S-6b: line hint', () {
    // AC-11: 150 and 250 in one period, nothing in the other.
    final hint = line([
      [150, 250],
      [],
    ]);
    expect((hint.amount, hint.periods), (eur(200), 2));

    // Half to even, of the last 6.
    expect(
      line([
        [100],
        [100.01],
      ]).amount,
      eur(100),
    );
    expect(
      line([
        [5000],
        for (var i = 1; i <= 6; i++) [i],
      ]).amount,
      eur(3.5),
    );

    // AC-140: the initial period does not count.
    expect(line([]).amount, isNull);
    // There is nothing labelled to compute from.
    expect(line([[], []]).amount, isNull);
  });

  test('S-6b: the line stays until the hint is accepted', () {
    final feed = people([
      [150, 250],
      [],
    ], planned: item('line', PeopleLine(eur(300))));
    final term = feed.canSpend.terms.singleWhere(
      (term) => term.kind == CanSpendTermKind.line,
    );

    expect(feed.hints.line.amount, eur(200));
    expect(feed.current.reserve!.line, eur(300));
    expect(term.items.single.planned, eur(300));
  });

  test('without a period there is no everyday spending', () {
    final feed = FeedBuilder.build(
      state(
        snapshots: [balance(1000, '12-05 10:00')],
        planItems: [item('rent', payment(300))],
      ),
      at('12-05 12:00'),
    );

    expect(feed.current.everydaySpent, isNull);
    expect(feed.current.payments, isEmpty);
    expect(feed.hints.everyday.amount, isNull);
  });
}
