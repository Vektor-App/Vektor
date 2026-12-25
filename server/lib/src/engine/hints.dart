import 'dart:math' show max;

import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_core/vektor_core.dart' as plan show EverydaySpending;

import '../limits.dart';
import 'everyday_spending.dart';
import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'savings_ledger.dart';
import 'user_state.dart';

/// Amounts for the plan from the closed periods (UC-4.5, UC-5.4).
abstract final class Hints {
  static HintsView compute(UserState state, LocalDate today) {
    // The periods are in the order of their dates.
    final closed = state.periods
        .where(
          (period) => period.kind == PeriodKind.regular && period.end != null,
        )
        .toList();
    final last = closed.skip(max(0, closed.length - hintPeriods)).toList();

    final people = [
      for (final period in last)
        [
          for (final expense in SavingsLedger.peopleExpenses(state, period))
            expense.amount,
        ],
    ];
    final zero = Money(0, state.currency);

    return HintsView(
      everyday: _average([
        for (final period in last)
          EverydaySpending.actual(state, period, withWaiting: false),
      ]),
      line: people.every((amounts) => amounts.isEmpty)
          ? const Hint()
          : _average([
              for (final amounts in people)
                amounts.fold(zero, (sum, amount) => sum - amount),
            ]),
      cushionSize: _cushionSize(state, today),
    );
  }

  /// Three periods of the current plan (UC-6.2), with a quarter of the payments
  /// of a year, whatever their frequency. Null when nothing is planned.
  static Money? _cushionSize(UserState state, LocalDate today) {
    final start = LocalDate(
      today.month == 12 ? today.year + 1 : today.year,
      today.month % 12 + 1,
      1,
    );
    final end = LocalDate(start.year + 1, start.month, 1);
    var ofYear = Money(0, state.currency);

    for (final item in state.planItems) {
      if (item.isArchived) continue;

      for (final date in PeriodCalendar.occurrences(item, start, end)) {
        if (item.at(date) case MandatoryPayment(:final amount)) {
          ofYear += amount;
        }
      }
    }

    var size = ofYear.divCeil(4);

    for (final data in PlanResolver.current(state, today).items.values) {
      if (data
          case plan.EverydaySpending(:final amount) ||
              PeopleLine(:final amount)) {
        size += amount + amount + amount;
      }
    }

    return size.minor > 0 ? size : null;
  }

  /// Rounded half to even.
  static Hint _average(List<Money> amounts) {
    final count = amounts.length;
    if (count == 0) return const Hint();

    final sum = amounts.reduce((a, b) => a + b);
    final below = sum.divFloor(count);
    final twice = (sum.minor - below.minor * count) * 2;
    final isUp = twice > count || twice == count && below.minor.isOdd;

    return Hint(
      amount: isUp ? below + Money(1, sum.currency) : below,
      periods: count,
    );
  }
}
