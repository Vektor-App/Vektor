import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_core/vektor_core.dart' as plan show EverydaySpending;

import '../limits.dart';
import 'can_spend_calculator.dart';
import 'everyday_spending.dart';
import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'savings_forecast.dart';
import 'savings_ledger.dart';
import 'user_state.dart';
import 'yearly_events.dart';

/// The payouts ahead and what is left after each of them (UC-7).
abstract final class Forecaster {
  /// Without payouts when there is no payout schedule or no expected income.
  static (List<PayoutView>, List<SavingsView>) forecast(
    UserState state,
    CanSpendView canSpend,
    Money? everydayLeft,
    LocalDate today,
  ) {
    final next = canSpend.nextExpectedPayout;
    final pots = SavingsLedger.pots(state, today);

    // The calendar ends with the year after `maxPlanYear`.
    if (next == null || next.year > maxPlanYear) {
      return (const [], _savings(state, pots, null));
    }

    // The last period ends with the payout after it.
    final dates = PeriodCalendar.expectedDates(
      state.planItems,
      next,
      forecastPayouts + 1,
    );
    final plans = [
      // A late payout is not confirmed: a change up to today applies to it.
      for (final date in dates.take(forecastPayouts))
        PlanResolver.planAt(state, date.compareTo(today) < 0 ? today : date),
    ];

    if (plans.every((plan) => plan.income == null)) {
      return (const [], _savings(state, pots, null));
    }

    final zero = Money(0, state.currency);
    final start = canSpend.untilPayout - (everydayLeft ?? zero);
    var free = Corridor(usual: start, cautious: start);
    final savings = SavingsForecast(
      state,
      pots,
      next: next,
      free: start,
      today: today,
    );
    var isShort = false;
    final payouts = <PayoutView>[];

    for (final (i, plan) in plans.indexed) {
      final date = dates[i];
      final end = dates.elementAtOrNull(i + 1) ?? monthAfter(date);
      final income = Corridor(
        usual: plan.income?.usual.amount() ?? zero,
        cautious: plan.income?.cautious.amount() ?? zero,
      );
      final others = [
        ?_deduction(
          PayoutDeductionKind.payments,
          CanSpendCalculator.payments(state, date, end),
          zero,
        ),
        ?_deduction(PayoutDeductionKind.everyday, _everyday(plan, zero), zero),
        ?_deduction(
          PayoutDeductionKind.events,
          YearlyEvents.between(state, date, end),
          zero,
        ),
        ?_deduction(PayoutDeductionKind.line, _line(plan, zero), zero),
      ];
      final contributions = savings.add(date, plan, income, {
        for (final PayoutDeduction(:kind, :amount) in others)
          _priorities[kind]!: zero - amount,
      });
      final deductions = [
        ...others,
        ?_deduction(PayoutDeductionKind.contributions, [
          for (final MapEntry(:key, :value) in contributions.entries)
            if (value.minor > 0) CanSpendItem(id: key, amount: zero - value),
        ], zero),
      ];
      final deducted = deductions.fold(zero, (sum, d) => sum + d.amount);

      free = Corridor(
        usual: free.usual + income.usual + deducted,
        cautious: free.cautious + income.cautious + deducted,
      );
      final isFirstShortfall = !isShort && free.cautious.isNegative;
      isShort = isShort || isFirstShortfall;

      payouts.add(
        PayoutView(
          expectedDate: date,
          income: income,
          deductions: deductions,
          freeBalance: free,
          marks: [
            if (i == 0 && canSpend.delayed) const Delayed(),
            if (isFirstShortfall) ShortBy(zero - free.cautious),
            for (final (target, accumulated) in savings.reachedOn(date))
              switch (target.itemId) {
                final id? => GoalReached(id, accumulated),
                null => CushionFull(accumulated),
              },
          ],
        ),
      );
    }

    return (payouts, _savings(state, pots, savings));
  }

  static const _priorities = {
    PayoutDeductionKind.payments: PriorityKind.payments,
    PayoutDeductionKind.everyday: PriorityKind.everyday,
    PayoutDeductionKind.events: PriorityKind.events,
    PayoutDeductionKind.line: PriorityKind.line,
  };

  static List<SavingsView> _savings(
    UserState state,
    List<SavingsPot> pots,
    SavingsForecast? forecast,
  ) => [
    for (final pot in pots)
      SavingsView(
        itemId: pot.itemId,
        target: pot.target,
        accountId: pot.accountId,
        accumulated: pot.accumulated,
        size: pot.size,
        date: switch (pot.data) {
          Goal(:final date) => date,
          _ => null,
        },
        contribution: pot.contribution,
        deposited: pot.deposited,
        left: pot.left,
        payoutsLeft: pot.payoutsLeft,
        forecast: forecast?.datesOf(pot.itemId),
        shortfall: forecast?.shortfallOf(pot.itemId),
        status: SavingsLedger.status(
          state,
          pot,
          forecast?.shortfallOf(pot.itemId),
        ),
      ),
  ];

  /// What is left of the everyday spending of the current period. Until the
  /// payout is confirmed, its plan is that of the day before the payout. Null
  /// without such a plan.
  static Money? everydayLeft(UserState state, LocalDate today) {
    final period = state.openPeriod;
    if (period == null) return null;

    final planned = PlanResolver.current(
      state,
      today,
    ).items.values.whereType<plan.EverydaySpending>().firstOrNull;
    if (planned == null) return null;

    final left = planned.amount - EverydaySpending.actual(state, period);

    return left.isNegative ? Money(0, state.currency) : left;
  }

  static List<CanSpendItem> _everyday(Plan current, Money zero) => [
    for (final MapEntry(:key, :value) in current.items.entries)
      if (value case plan.EverydaySpending(:final amount))
        CanSpendItem(id: key, amount: zero - amount),
  ];

  /// The whole line: only the initial period, which is the open one, has none.
  static List<CanSpendItem> _line(Plan current, Money zero) => [
    for (final MapEntry(:key, :value) in current.items.entries)
      if (value case PeopleLine(:final amount))
        CanSpendItem(id: key, amount: zero - amount),
  ];

  static PayoutDeduction? _deduction(
    PayoutDeductionKind kind,
    List<CanSpendItem> items,
    Money zero,
  ) => items.isEmpty
      ? null
      : PayoutDeduction(
          kind: kind,
          amount: items.fold(zero, (sum, item) => sum + item.amount),
          items: items,
        );
}
