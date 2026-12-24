import 'package:vektor_core/vektor_core.dart';

import 'fake_server.dart';

final eur = currencies['EUR']!;

Money euros(num amount) => Money((amount * 100).round(), eur);

/// The id of the item "Rent" in the forecast.
const rentId = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

/// What the server has sent, before the forecast is added.
final emptyFeed = FeedView(
  rev: 1,
  computedFor: LocalDate(2026, 12, 24),
  current: CurrentPeriodView(
    balances: [
      BalanceView(
        accountId: rentId,
        available: euros(980.2),
        source: BalanceSource.manual,
        asOf: DateTime.utc(2026, 12, 24),
        holds: euros(0),
      ),
    ],
  ),
  canSpend: CanSpendView(untilPayout: euros(0)),
);

/// [count] payouts on the 15th from January on, as the server counts them:
/// [canSpend] is there before the first one with [everydayLeft] still to spend;
/// each payout brings [usual] or [cautious], and [rent] on the 20th and
/// [everyday] go out. From the payout [zeroFrom] on there is no income.
FeedView withForecast(
  FeedView feed, {
  num canSpend = 980.2,
  num everydayLeft = 490,
  num usual = 2800,
  num cautious = 2400,
  num rent = 880,
  num everyday = 1500,
  int count = 12,
  int? zeroFrom,
  bool delayed = false,
}) {
  final first = delayed ? LocalDate(2026, 12, 15) : LocalDate(2027, 1, 15);
  var free = Corridor(
    usual: euros(canSpend) - euros(everydayLeft),
    cautious: euros(canSpend) - euros(everydayLeft),
  );
  var isShort = false;
  final payouts = <PayoutView>[];

  for (var i = 0; i < count; i++) {
    final hasIncome = zeroFrom == null || i < zeroFrom;
    final date = DateTime.utc(first.year, first.month + i, 15);
    final income = Corridor(
      usual: euros(hasIncome ? usual : 0),
      cautious: euros(hasIncome ? cautious : 0),
    );
    final out = euros(rent + everyday);
    free = Corridor(
      usual: free.usual + income.usual - out,
      cautious: free.cautious + income.cautious - out,
    );
    final isFirstShort = !isShort && free.cautious.isNegative;
    isShort = isShort || isFirstShort;
    payouts.add(
      PayoutView(
        expectedDate: LocalDate(date.year, date.month, 15),
        income: income,
        deductions: [
          if (rent > 0)
            PayoutDeduction(
              kind: PayoutDeductionKind.payments,
              amount: euros(-rent),
              items: [
                CanSpendItem(
                  id: rentId,
                  amount: euros(-rent),
                  occurrence: LocalDate(date.year, date.month, 20),
                ),
              ],
            ),
          if (everyday > 0)
            PayoutDeduction(
              kind: PayoutDeductionKind.everyday,
              amount: euros(-everyday),
              items: [CanSpendItem(id: rentId, amount: euros(-everyday))],
            ),
        ],
        freeBalance: free,
        marks: [
          if (delayed && i == 0) const Delayed(),
          if (isFirstShort) ShortBy(euros(0) - free.cautious),
        ],
      ),
    );
  }

  return FeedView(
    rev: feed.rev,
    computedFor: feed.computedFor,
    current: CurrentPeriodView(
      kind: PeriodKind.regular,
      start: LocalDate(2026, 11, 15),
      balances: feed.current.balances,
      everydayLeft: everydayLeft == 0 ? null : euros(everydayLeft),
    ),
    canSpend: canSpendOf(
      [
        CanSpendTerm(
          kind: CanSpendTermKind.balances,
          amount: euros(canSpend),
          items: [
            for (final BalanceView(:accountId) in feed.current.balances.take(1))
              CanSpendItem(id: accountId, amount: euros(canSpend)),
          ],
        ),
      ],
      payout: first,
      delayed: delayed,
    ),
    payouts: payouts,
  );
}

/// With the [payments] that can be marked now. As on the server, the unpaid ones
/// before the next payout are subtracted from "can spend".
FeedView withPayments(
  FeedView feed,
  List<PaymentView> payments, {
  num? spent,
  Hint everyday = const Hint(),
  List<Suggestion> suggestions = const [],
}) {
  final CurrentPeriodView(:kind, :start, :balances, :everydayLeft) =
      feed.current;
  final CanSpendView(:terms, :nextExpectedPayout, :delayed) = feed.canSpend;
  final items = [
    for (final PaymentView(:itemId, :occurrence, :amount, :mark) in payments)
      if (mark == PaymentMark.unpaid &&
          (nextExpectedPayout == null ||
              occurrence.compareTo(nextExpectedPayout) < 0))
        CanSpendItem(
          id: itemId,
          amount: euros(0) - amount,
          occurrence: occurrence,
        ),
  ];

  return FeedView(
    rev: feed.rev,
    computedFor: feed.computedFor,
    current: CurrentPeriodView(
      kind: kind,
      start: start,
      balances: balances,
      everydaySpent: spent == null ? null : euros(spent),
      everydayLeft: everydayLeft,
      payments: payments,
    ),
    canSpend: canSpendOf(
      [
        ...terms,
        if (items.isNotEmpty)
          CanSpendTerm(
            kind: CanSpendTermKind.payments,
            amount: euros(0),
            items: items,
          ),
      ],
      payout: nextExpectedPayout,
      delayed: delayed,
    ),
    payouts: feed.payouts,
    suggestions: suggestions,
    hints: HintsView(everyday: everyday),
  );
}
