import 'package:vektor_core/vektor_core.dart';

import 'fake_server.dart';
import 'forecast.dart';
import 'savings.dart';

/// The day of the payout that waits for the user: today of the tests.
final payday = LocalDate(2026, 12, 24);

/// What the period from November 24 on leaves, and the payout of [payday] that
/// is expected to be 2,400 to 2,800. The next one is in January.
///
/// Rent 780, phone 60 and gym 40, everyday 900, the line 300, the cushion 250,
/// the trip 112.50 and the laptop 100: 2,542.50 of the new period.
typedef PayoutItems = ({
  String rent,
  String phone,
  String gym,
  String gift,
  String everyday,
  String line,
  String cushion,
  String trip,
  String laptop,
  String pillow,
});

/// [open]: the gym, the gift, the cushion and the trip are not marked in the
/// period that ends.
FeedView withPayoutToConfirm(
  FeedView feed,
  PayoutItems ids, {
  LocalDate? expected,
  LocalDate? today,
  bool open = false,
  bool isInitial = false,
  bool hasForecast = true,
  String? inflowId,
  num cushionDeposited = 0,
  num laptopDeposited = 100,
  bool isGymPaid = false,
  List<CoveredExpense> expenses = const [],
}) {
  final day = expected ?? payday;
  LocalDate next(int of) {
    final date = DateTime.utc(day.year, day.month + (of < day.day ? 1 : 0), of);

    return LocalDate(date.year, date.month, date.day);
  }

  CanSpendItem out(String id, num amount, [LocalDate? date]) =>
      CanSpendItem(id: id, amount: euros(-amount), occurrence: date);
  PayoutDeduction group(PayoutDeductionKind kind, List<CanSpendItem> items) =>
      PayoutDeduction(
        kind: kind,
        amount: items.fold(euros(0), (sum, item) => sum + item.amount),
        items: items,
      );
  final gift = LocalDate(2026, 12, 9);

  return FeedView(
    rev: feed.rev,
    computedFor: today ?? payday,
    current: CurrentPeriodView(
      kind: isInitial ? PeriodKind.initial : PeriodKind.regular,
      start: LocalDate(2026, 11, 24),
      balances: feed.current.balances,
      payments: [
        if (open)
          PaymentView(
            itemId: ids.gym,
            occurrence: LocalDate(2026, 12, 10),
            amount: euros(40),
            mark: isGymPaid ? PaymentMark.paid : PaymentMark.unpaid,
          ),
      ],
      reserve: isInitial
          ? null
          : ReserveView(
              accountId: ids.pillow,
              amount: euros(100),
              line: euros(300),
              lineLeft: euros(180),
              expenses: expenses,
            ),
    ),
    canSpend: CanSpendView(
      untilPayout: euros(200),
      terms: [
        if (open)
          CanSpendTerm(
            kind: CanSpendTermKind.events,
            amount: euros(-150),
            items: [
              CanSpendItem(
                id: ids.gift,
                amount: euros(-150),
                occurrence: gift,
                planned: euros(150),
                spent: euros(0),
              ),
            ],
          ),
      ],
      nextExpectedPayout: day,
      delayed: day.compareTo(today ?? payday) < 0,
    ),
    payouts: [
      if (hasForecast)
        for (final date in [
          day,
          for (var i = 1; i < 12; i++)
            LocalDate(
              day.year + (day.month + i - 1) ~/ 12,
              (day.month + i - 1) % 12 + 1,
              day.day,
            ),
        ])
          PayoutView(
            expectedDate: date,
            income: Corridor(usual: euros(2800), cautious: euros(2400)),
            deductions: [
              if (date == day) ...[
                group(PayoutDeductionKind.payments, [
                  out(ids.rent, 780, next(27)),
                  out(ids.phone, 60, next(28)),
                  out(ids.gym, 40, next(10)),
                ]),
                group(PayoutDeductionKind.everyday, [out(ids.everyday, 900)]),
                group(PayoutDeductionKind.line, [out(ids.line, 300)]),
                group(PayoutDeductionKind.contributions, [
                  out(ids.cushion, 250),
                  out(ids.trip, 112.5),
                  out(ids.laptop, 100),
                ]),
              ],
            ],
            freeBalance: Corridor(usual: euros(457.5), cautious: euros(57.5)),
          ),
    ],
    savings: [
      savingsOf(
        ids.cushion,
        ids.pillow,
        isCushion: true,
        accumulated: 1000 + cushionDeposited,
        size: 3000,
        contribution: isInitial ? 0 : 250,
        deposited: open ? cushionDeposited : 250,
      ),
      savingsOf(
        ids.trip,
        ids.pillow,
        accumulated: open ? 412.5 : 525,
        size: 1200,
        date: LocalDate(2027, 7, 1),
        contribution: isInitial ? 0 : 112.5,
        deposited: open ? 0 : 112.5,
        payoutsLeft: 7,
      ),
      savingsOf(
        ids.laptop,
        ids.pillow,
        accumulated: 300,
        contribution: isInitial ? 0 : 100,
        deposited: laptopDeposited,
      ),
    ],
    suggestions: [PayoutToConfirm(day, transactionId: inflowId)],
  );
}

/// Everything of [PayoutItems] in the plan of the user, with a 'Card' where the
/// salary comes and the savings account 'Pillow'. The payout of [payday] waits;
/// when it is confirmed, the feed says so.
({PayoutItems ids, String card}) addPayoutPlan(
  FakeServer server, {
  bool open = false,
  bool isInitial = false,
  bool hasForecast = true,
  LocalDate? expected,
  num? inflow,
}) {
  final card = server.addAccount('Card', minor: 98020);
  final pillow = server.addAccount('Pillow', type: 'savings', minor: 345000);
  String add(PlanItemData data) =>
      server.addPlanVersion(data, from: '2026-11-01');
  MandatoryPayment payment(String name, num amount, int day) =>
      MandatoryPayment(
        name: name,
        amount: euros(amount),
        frequency: EveryPeriod(day),
        accountId: card,
      );

  add(IncomeSchedule(day: (expected ?? payday).day, accountId: card));
  final ids = (
    rent: add(payment('Rent', 780, 27)),
    phone: add(payment('Phone', 60, 28)),
    gym: add(payment('Gym', 40, 10)),
    gift: add(
      YearlyEvent(
        name: 'Birthday gift',
        amount: euros(150),
        date: LocalDate(2026, 12, 9),
        repeats: true,
      ),
    ),
    everyday: add(EverydaySpending(euros(900))),
    line: add(PeopleLine(euros(300))),
    cushion: add(
      Cushion(accountId: pillow, size: euros(3000), contribution: euros(250)),
    ),
    trip: add(
      Goal(
        name: 'Summer trip',
        accountId: pillow,
        kind: GoalKind.byDate,
        target: euros(1200),
        date: LocalDate(2027, 7, 1),
      ),
    ),
    laptop: add(
      Goal(
        name: 'Laptop',
        accountId: pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    ),
    pillow: pillow,
  );
  final inflowId = inflow == null
      ? null
      : server.addTransaction(card, euros(inflow).minor);

  if (isInitial) {
    server.addOpenPeriod('2026-11-24', kind: 'initial');
  } else {
    final payout = server.addPayout('2026-11-24', 250000);
    server.addOpenPeriod('2026-11-24', payoutId: payout);
  }

  server.editFeed = (feed) =>
      server.payouts.any(
        (row) => row['expected_date'] == '${expected ?? payday}',
      )
      ? withForecast(feed)
      : withPayoutToConfirm(
          feed,
          ids,
          expected: expected,
          open: open,
          isInitial: isInitial,
          hasForecast: hasForecast,
          inflowId: inflowId,
        );

  return (ids: ids, card: card);
}

/// The period of a payout of [amount], against the plan of [PayoutItems]
/// without the mandatory payments that are paid.
FeedView withAllocation(
  FeedView feed,
  PayoutItems ids,
  Money amount, {
  List<Suggestion> suggestions = const [],
}) {
  final next = withForecast(feed);
  final deductions = withPayoutToConfirm(feed, ids).payouts.first.deductions;

  return FeedView(
    rev: feed.rev,
    computedFor: feed.computedFor,
    current: CurrentPeriodView(
      kind: PeriodKind.regular,
      start: LocalDate(2026, 11, 24),
      balances: feed.current.balances,
      allocation: AllocationView.of(
        amount,
        deductions,
        order: [
          PriorityRef.cushion,
          PriorityRef.goal(ids.trip),
          PriorityRef.goal(ids.laptop),
        ],
        cushionId: ids.cushion,
      ),
    ),
    canSpend: next.canSpend,
    payouts: next.payouts,
    savings: withPayoutToConfirm(feed, ids).savings,
    suggestions: suggestions,
  );
}
