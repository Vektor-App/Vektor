import 'package:vektor_core/vektor_core.dart';

import 'forecast.dart';

/// A goal or, without a [goalId], the cushion, as the server counts it. By
/// default nothing of the [contribution] is set aside in this period.
SavingsView savingsOf(
  String itemId,
  String accountId, {
  bool isCushion = false,
  num accumulated = 0,
  num size = 900,
  LocalDate? date,
  num contribution = 0,
  num? planned,
  num deposited = 0,
  int? payoutsLeft,
  ForecastDates? forecast,
  ContributionShortfall? shortfall,
  SavingsStatus status = SavingsStatus.building,
}) => SavingsView(
  itemId: itemId,
  target: isCushion ? SavingsTarget.cushion : SavingsTarget.goal(itemId),
  accountId: accountId,
  accumulated: euros(accumulated),
  size: euros(size),
  date: date,
  contribution: euros(contribution),
  planned: planned == null ? null : euros(planned),
  deposited: euros(deposited),
  left: euros(contribution > deposited ? contribution - deposited : 0),
  payoutsLeft: payoutsLeft,
  forecast: forecast,
  shortfall: shortfall,
  status: status,
);

/// With the [savings], what is not set aside yet taken off "can spend", and the
/// warnings about them, as on the server. [marks] and [deductions] are of the
/// first payout.
FeedView withSavings(
  FeedView feed,
  List<SavingsView> savings, {
  ReserveView? reserve,
  Money? cushionSize,
  List<Warning> warnings = const [],
  List<PayoutMark> marks = const [],
  List<PayoutDeduction> deductions = const [],
}) {
  final FeedView(:current, :canSpend, :payouts, :hints) = feed;
  final left = [
    for (final view in savings)
      if (view.left.minor > 0) view,
  ];
  final sum = left.fold(euros(0), (sum, view) => sum + view.left);

  return FeedView(
    rev: feed.rev,
    computedFor: feed.computedFor,
    current: CurrentPeriodView(
      kind: current.kind,
      start: current.start,
      balances: current.balances,
      everydayLeft: current.everydayLeft,
      payments: current.payments,
      reserve: reserve ?? current.reserve,
      everydaySpent: current.everydaySpent,
      allocation: current.allocation,
    ),
    canSpend: CanSpendView(
      untilPayout: canSpend.untilPayout - sum,
      terms: [
        ...canSpend.terms,
        if (left.isNotEmpty)
          CanSpendTerm(
            kind: CanSpendTermKind.contributions,
            amount: euros(0) - sum,
            items: [
              for (final view in left)
                CanSpendItem(id: view.itemId, amount: euros(0) - view.left),
            ],
          ),
      ],
      nextExpectedPayout: canSpend.nextExpectedPayout,
      delayed: canSpend.delayed,
    ),
    payouts: [
      for (final (i, payout) in payouts.indexed)
        PayoutView(
          expectedDate: payout.expectedDate,
          income: payout.income,
          deductions: [...payout.deductions, if (i == 0) ...deductions],
          freeBalance: payout.freeBalance,
          marks: [...payout.marks, if (i == 0) ...marks],
        ),
    ],
    savings: savings,
    warnings: [
      ...feed.warnings,
      for (final view in left)
        Undeposited(target: view.target, amount: view.left),
      for (final view in savings)
        if (view.status == SavingsStatus.notOnTrack) NotOnTrack(view.itemId),
      ...warnings,
    ],
    hints: HintsView(
      everyday: hints.everyday,
      line: hints.line,
      cushionSize: cushionSize,
    ),
  );
}
