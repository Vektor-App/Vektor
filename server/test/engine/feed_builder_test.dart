import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/plan_resolver.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _rent = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

CanSpendView _canSpend(UserState state, String now) =>
    FeedBuilder.build(state, at(now)).canSpend;

/// A card with 1000 and a payment of 300 on the 8th, from December 3 to the
/// payout of the 15th.
UserState _december({
  num amount = 1000,
  String? next = '12-15',
  PlanItem? rent,
  List<Transaction> transactions = const [],
  List<ItemMark> marks = const [],
  List<Deviation> deviations = const [],
}) => state(
  snapshots: [balance(amount, '12-03 10:00')],
  transactions: transactions,
  planItems: [rent ?? item(_rent, payment(300))],
  periods: [initialPeriod('12-03', next: next)],
  itemMarks: marks,
  deviations: deviations,
);

void main() {
  test('S-9a: result negative', () {
    final view = _canSpend(_december(amount: 100), '12-05 12:00');

    expect(view.untilPayout, eur(-200));
    // Rounded down: -200 / 10.
    expect(view.perDay(day('12-05')), eur(-20));
    expect(view.perDay(day('12-08')), eur(-28.58));
  });

  test('S-9b: expected payout not confirmed', () {
    final december = _december();

    for (final now in ['12-14 12:00', '12-15 12:00', '12-16 12:00']) {
      final view = _canSpend(december, now);
      expect(view.untilPayout, eur(700), reason: now);
      expect(view.nextExpectedPayout, day('12-15'));
    }

    // The payout day has 0 days left, and it is not late yet.
    final payday = _canSpend(december, '12-15 23:59');
    expect(payday.perDay(day('12-15')), isNull);
    expect(payday.delayed, isFalse);

    final late = _canSpend(december, '12-16 00:00');
    expect(late.perDay(day('12-16')), isNull);
    expect(late.delayed, isTrue);
  });

  test('S-11c: closed period viewed after a revision', () {
    // 300 on the 10th, revised to 350 on the first day of the period of
    // December 15.
    final rent = PlanItem(
      id: _rent,
      versions: [
        added(
          payment(300, frequency: const EveryPeriod(10)),
          from: '2026-01-01',
        ),
        changed(payment(350, frequency: const EveryPeriod(10)), from: '12-15'),
      ],
    );
    final closed = PeriodRef(
      id: 'closed',
      kind: PeriodKind.initial,
      start: day('11-15'),
      end: day('12-15'),
      nextExpectedDate: day('12-15'),
    );
    final revised = state(
      snapshots: [balance(1000, '12-15 10:00')],
      planItems: [rent],
      payouts: [
        ConfirmedPayout(
          id: 'payout',
          dates: (expected: day('12-15'), actual: day('12-15')),
        ),
      ],
      periods: [
        closed,
        PeriodRef(
          id: 'open',
          kind: PeriodKind.regular,
          start: day('12-15'),
          payoutId: 'payout',
          nextExpectedDate: day('2027-01-15'),
        ),
      ],
    );
    Money rentOn(LocalDate date) =>
        (PlanResolver.planAt(revised, date).items[_rent]! as MandatoryPayment)
            .amount;

    // The payment of December 10 as the closed period had it.
    expect(rentOn(closed.start), eur(300));
    expect(rentOn(day('12-10')), eur(300));
    expect(rentOn(day('12-14')), eur(300));
    // That of January 10.
    expect(_canSpend(revised, '12-16 12:00').untilPayout, eur(650));
  });

  test('S-9g: balance older than 3 days', () {
    final december = _december();

    expect(_canSpend(december, '12-06 10:00').balanceAsOf, isNull);
    expect(_canSpend(december, '12-06 10:01').balanceAsOf, at('12-03 10:00'));

    // The oldest one counts, a savings account is not in the number.
    final several = state(
      accounts: const [
        Account(id: card, type: AccountType.everyday),
        Account(id: cash, type: AccountType.everyday),
        Account(id: savings, type: AccountType.savings),
      ],
      snapshots: [
        balance(1, '12-20 10:00'),
        balance(1, '12-10 10:00', account: cash),
        balance(1, '12-01 10:00', account: savings),
      ],
    );
    expect(_canSpend(several, '12-20 10:00').balanceAsOf, at('12-10 10:00'));
  });

  test('per day includes today and is rounded down', () {
    final view = _canSpend(_december(), '12-10 12:00');

    expect(view.perDay(day('12-10')), eur(140));
    expect(view.perDay(day('12-12')), eur(233.33));
    expect(view.perDay(day('12-14')), eur(700));
  });

  test('today is that of the user', () {
    // Already the 16th in Tokyo.
    final tokyo = state(
      timeZone: 'Asia/Tokyo',
      periods: [initialPeriod('12-03', next: '12-15')],
    );
    final feed = FeedBuilder.build(tokyo, at('12-15 15:00'));

    expect(feed.computedFor, day('12-16'));
    expect(feed.canSpend.delayed, isTrue);
  });

  test('only active everyday accounts are counted', () {
    final feed = FeedBuilder.build(
      state(
        accounts: const [
          Account(id: card, type: AccountType.everyday),
          Account(id: cash, type: AccountType.everyday, isActive: false),
          Account(id: savings, type: AccountType.savings),
        ],
        snapshots: [
          for (final account in [card, cash, savings])
            balance(100, '12-03 10:00', account: account),
        ],
      ),
      at('12-03 12:00'),
    );

    expect(feed.canSpend.untilPayout, eur(100));
    expect(feed.canSpend.terms.single.items.single.id, card);
    // The savings account is shown, the archived one is not.
    expect(
      [for (final balance in feed.current.balances) balance.accountId],
      [card, savings],
    );
  });

  test('S-3b: no accounts, or no income yet', () {
    final setup = [initialPeriod('12-03', next: null)];
    final empty = FeedBuilder.build(
      state(accounts: [], periods: setup),
      at('12-03 12:00'),
    );
    expect(empty.current.balances, isEmpty);

    final feed = FeedBuilder.build(
      state(snapshots: [balance(1000, '12-03 10:00')], periods: setup),
      at('12-03 12:00'),
    );
    final BalanceView(:available, :source, :asOf) =
        feed.current.balances.single;
    expect(
      (available, source, asOf),
      (eur(1000), BalanceSource.manual, at('12-03 10:00')),
    );
    expect(feed.canSpend.untilPayout, eur(1000));
    // Without a date the app asks for the payouts and shows no "per day".
    expect(feed.canSpend.nextExpectedPayout, isNull);
    expect(feed.canSpend.perDay(day('12-03')), isNull);
  });

  test('without accounts, periods and a plan everything is empty', () {
    final feed = FeedBuilder.build(state(accounts: []), at('12-03 12:00'));

    expect(feed.canSpend.untilPayout, eur(0));
    expect(feed.canSpend.nextExpectedPayout, isNull);
    expect(feed.canSpend.perDay(day('12-03')), isNull);
    expect(feed.canSpend.balanceAsOf, isNull);
    expect(feed.current.kind, isNull);
    expect(feed.current.balances, isEmpty);
  });

  test('the queue is counted', () {
    final feed = FeedBuilder.build(
      state(
        reviewItems: const [
          ReviewItem(kind: ReviewItemKind.large),
          ReviewItem(kind: ReviewItemKind.unrecognized),
        ],
      ),
      at('12-03 12:00'),
    );

    expect(feed.current.reviewCount, 2);
  });

  group('mandatory payments', () {
    ItemMark mark(MarkKind kind) =>
        ItemMark(item: ItemRef(_rent, day('12-08')), kind: kind);

    test('are lines of the breakdown', () {
      final view = _canSpend(_december(), '12-05 12:00');

      expect(
        [for (final term in view.terms) (term.kind, term.amount)],
        [
          (CanSpendTermKind.balances, eur(1000)),
          (CanSpendTermKind.payments, eur(-300)),
        ],
      );
      final CanSpendItem(:id, :amount, :occurrence) =
          view.terms.last.items.single;
      expect((id, amount, occurrence), (_rent, eur(-300), day('12-08')));
    });

    test('are closed by a mark, whatever was paid', () {
      for (final (kind, left) in [
        (MarkKind.paid, 1000),
        (MarkKind.skipped, 1000),
        (MarkKind.outside, 1000),
        (MarkKind.notMarked, 700),
      ]) {
        final view = _canSpend(_december(marks: [mark(kind)]), '12-05 12:00');
        expect(view.untilPayout, eur(left), reason: kind.name);
      }

      // The mark is of one date only.
      final other = ItemMark(
        item: ItemRef(_rent, day('11-08')),
        kind: MarkKind.paid,
      );
      expect(
        _canSpend(_december(marks: [other]), '12-05 12:00').untilPayout,
        eur(700),
      );
    });

    test('follow a deviation of the open period', () {
      Money? with_(DeviationChange change, {String period = 'initial'}) =>
          _canSpend(
            _december(
              deviations: [
                Deviation(
                  periodId: period,
                  item: ItemRef(_rent, day('12-08')),
                  change: change,
                ),
              ],
            ),
            '12-05 12:00',
          ).untilPayout;

      expect(with_(const Skip()), eur(1000));
      expect(with_(SetAmount(eur(250))), eur(750));
      expect(with_(const Skip(), period: 'old'), eur(700));

      // The last of several counts.
      final changes = [const Skip(), SetAmount(eur(200)), SetAmount(eur(250))];
      final view = _canSpend(
        _december(
          deviations: [
            for (final change in changes)
              Deviation(
                periodId: 'initial',
                item: ItemRef(_rent, day('12-08')),
                change: change,
              ),
          ],
        ),
        '12-05 12:00',
      );
      expect(view.untilPayout, eur(750));
    });

    test('stay until they are marked, those of the next period do not', () {
      UserState dueOn(int day) => _december(
        rent: item(_rent, payment(300, frequency: EveryPeriod(day))),
      );
      Money on(int day, String now) => _canSpend(dueOn(day), now).untilPayout;

      expect(on(3, '12-05 12:00'), eur(700));
      expect(on(2, '12-05 12:00'), eur(1000));
      // AC-137: the payout of the 15th is late.
      expect(on(14, '12-17 12:00'), eur(700));
      expect(on(15, '12-17 12:00'), eur(1000));
      expect(on(16, '12-17 12:00'), eur(1000));
    });

    test('take the amount in force on their date', () {
      final rent = PlanItem(
        id: _rent,
        versions: [
          added(payment(300), from: '01-01'),
          changed(payment(350), from: '12-08'),
        ],
      );

      expect(
        _canSpend(_december(rent: rent), '12-05 12:00').untilPayout,
        eur(650),
      );
    });

    test('stay settled when the day of the payment changes', () {
      // Paid or changed for one of the days, then moved to another one.
      Money left(int was, int became, {ItemMark? mark, Deviation? deviation}) =>
          _canSpend(
            _december(
              next: '2027-01-01',
              rent: PlanItem(
                id: _rent,
                versions: [
                  added(
                    payment(300, frequency: EveryPeriod(was)),
                    from: '01-01',
                  ),
                  changed(
                    payment(300, frequency: EveryPeriod(became)),
                    from: '12-05',
                  ),
                ],
              ),
              marks: [?mark],
              deviations: [?deviation],
            ),
            '12-09 12:00',
          ).untilPayout;
      ItemRef on(String date) => ItemRef(_rent, day(date));

      expect(left(8, 20), eur(700));
      expect(
        left(
          8,
          20,
          mark: ItemMark(item: on('12-08'), kind: MarkKind.paid),
        ),
        eur(1000),
      );
      expect(
        left(
          20,
          25,
          mark: ItemMark(item: on('12-20'), kind: MarkKind.paid),
        ),
        eur(1000),
      );
      // It is that of another month.
      expect(
        left(
          8,
          20,
          mark: ItemMark(item: on('11-08'), kind: MarkKind.paid),
        ),
        eur(700),
      );
      expect(
        left(
          8,
          20,
          deviation: Deviation(
            periodId: 'initial',
            item: on('12-08'),
            change: SetAmount(eur(250)),
          ),
        ),
        eur(750),
      );
    });

    test('are not settled by a mark of another frequency', () {
      // December has the 8th of the old version and the 15th of the new one.
      CanSpendView with_(List<String> paid) => _canSpend(
        _december(
          amount: 5000,
          next: '2027-01-01',
          rent: PlanItem(
            id: _rent,
            versions: [
              added(payment(500), from: '01-01'),
              changed(
                payment(500, frequency: SpecificDates([day('12-15')])),
                from: '12-10',
              ),
            ],
          ),
          marks: [
            for (final date in paid)
              ItemMark(item: ItemRef(_rent, day(date)), kind: MarkKind.paid),
          ],
        ),
        '12-12 12:00',
      );

      expect(with_([]).untilPayout, eur(4000));
      expect(with_(['12-15']).untilPayout, eur(4500));
      expect(with_(['12-15']).terms.last.items.single.occurrence, day('12-08'));
      expect(with_(['12-08']).untilPayout, eur(4500));
      expect(with_(['12-08', '12-15']).untilPayout, eur(5000));
    });

    test('of specific dates are settled one by one', () {
      final view = _canSpend(
        _december(
          rent: item(
            _rent,
            payment(
              300,
              frequency: SpecificDates([day('12-05'), day('12-08')]),
            ),
          ),
          marks: [mark(MarkKind.paid)],
        ),
        '12-05 12:00',
      );

      expect(view.untilPayout, eur(700));
      expect(view.terms.last.items.single.occurrence, day('12-05'));
    });

    test('of an archived item do not count', () {
      final archived = PlanItem(
        id: _rent,
        isArchived: true,
        versions: [added(payment(300), from: '01-01')],
      );

      expect(
        _canSpend(_december(rent: archived), '12-05 12:00').untilPayout,
        eur(1000),
      );
    });

    test('start with the earlier date of the payout', () {
      UserState openedOn(String actual, int day_) => state(
        snapshots: [balance(1000, '12-13 10:00')],
        planItems: [item(_rent, payment(300, frequency: EveryPeriod(day_)))],
        payouts: [
          ConfirmedPayout(
            id: 'payout',
            dates: (expected: day('12-15'), actual: day(actual)),
          ),
        ],
        periods: [
          PeriodRef(
            id: 'open',
            kind: PeriodKind.regular,
            start: day(actual),
            payoutId: 'payout',
            nextExpectedDate: day('2027-01-12'),
          ),
        ],
      );
      Money left(String actual, int day) =>
          _canSpend(openedOn(actual, day), '12-18 12:00').untilPayout;

      // Late: the 16th is in the new period, the 14th was in the old one.
      expect(left('12-18', 16), eur(700));
      expect(left('12-18', 14), eur(1000));
      // Early.
      expect(left('12-13', 14), eur(700));
      expect(left('12-13', 12), eur(1000));
    });

    test('without a payout schedule are those of the month ahead', () {
      Money on(int day) => _canSpend(
        _december(
          next: null,
          rent: item(_rent, payment(300, frequency: EveryPeriod(day))),
        ),
        '12-20 12:00',
      ).untilPayout;

      // December 4 is overdue, January 4 is ahead.
      expect(on(4), eur(400));
      // Only January 2: the period started on December 3.
      expect(on(2), eur(700));
      // December 20, not January 20.
      expect(on(20), eur(700));
    });
  });
}
