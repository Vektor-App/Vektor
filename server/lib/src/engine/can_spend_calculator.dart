import 'package:vektor_core/vektor_core.dart';

import 'balance_calculator.dart';
import 'period_calendar.dart';
import 'user_state.dart';

/// "Can spend" until the next payout (UC-8).
abstract final class CanSpendCalculator {
  static CanSpendView compute(UserState state, DateTime now) {
    final today = state.timeZone.dateOf(now);
    final payout = state.openPeriod?.nextExpectedDate;
    final terms = [
      _term(CanSpendTermKind.balances, state, [
        for (final account in state.everydayAccounts)
          if (BalanceCalculator.current(state, account.id) case final balance?)
            CanSpendItem(id: account.id, amount: balance.available),
      ]),
      if (_currentPayments(state, today) case final items when items.isNotEmpty)
        _term(CanSpendTermKind.payments, state, items),
    ];

    return CanSpendView(
      untilPayout: _sum(state, terms.map((term) => term.amount)),
      terms: terms,
      nextExpectedPayout: payout,
      delayed: payout != null && today.compareTo(payout) > 0,
      balanceAsOf: _oldBalance(state, now),
    );
  }

  /// The mandatory payments of the current period that are not settled. Without
  /// a payout schedule the period has no end: those of the month ahead.
  static List<CanSpendItem> _currentPayments(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final opening = state.payouts
        .where((payout) => payout.id == period?.payoutId)
        .firstOrNull;
    final from = opening == null
        ? period?.start ?? today
        : PeriodCalendar.firstItemDate(opening.dates);
    final to = period?.nextExpectedDate ?? monthAfter(today);

    return payments(state, from, to);
  }

  /// The mandatory payments from [from] up to [to], without [to], that are not
  /// settled.
  static List<CanSpendItem> payments(
    UserState state,
    LocalDate from,
    LocalDate to,
  ) => [
    for (final item in state.planItems)
      if (!item.isArchived)
        for (final date in PeriodCalendar.occurrences(item, from, to))
          if (item.at(date) case final MandatoryPayment payment)
            if (_left(state, item, payment, date) case final left?)
              CanSpendItem(
                id: item.id,
                amount: Money(0, state.currency) - left,
                occurrence: date,
              ),
  ];

  /// What is still to pay of [payment] of [date]. Null when nothing is: a mark
  /// closes the payment, whatever was paid. A deviation of the open period
  /// replaces the plan.
  static Money? _left(
    UserState state,
    PlanItem item,
    MandatoryPayment payment,
    LocalDate date,
  ) {
    bool isOf(ItemRef ref) =>
        ref.itemId == item.id &&
        ref.occurrence != null &&
        PeriodCalendar.isSameOccurrence(item, ref.occurrence!, date);

    final isSettled = state.itemMarks.any(
      (mark) =>
          isOf(mark.item) &&
          const {
            MarkKind.paid,
            MarkKind.skipped,
            MarkKind.outside,
          }.contains(mark.kind),
    );

    if (isSettled) return null;

    final change = state.deviations
        .where(
          (deviation) =>
              deviation.periodId == state.openPeriod?.id &&
              isOf(deviation.item),
        )
        .lastOrNull
        ?.change;

    return switch (change) {
      Skip() => null,
      SetAmount(:final amount) => amount,
      _ => payment.amount,
    };
  }

  /// The moment of the oldest balance, if it is too old.
  static DateTime? _oldBalance(UserState state, DateTime now) {
    final moments = [
      for (final account in state.everydayAccounts)
        ?BalanceCalculator.current(state, account.id)?.asOf,
    ]..sort();
    final oldest = moments.firstOrNull;

    return oldest != null && now.difference(oldest) > oldBalanceAfter
        ? oldest
        : null;
  }

  static CanSpendTerm _term(
    CanSpendTermKind kind,
    UserState state,
    List<CanSpendItem> items,
  ) => CanSpendTerm(
    kind: kind,
    amount: _sum(state, items.map((item) => item.amount)),
    items: items,
  );

  static Money _sum(UserState state, Iterable<Money> amounts) =>
      amounts.fold(Money(0, state.currency), (sum, amount) => sum + amount);
}
