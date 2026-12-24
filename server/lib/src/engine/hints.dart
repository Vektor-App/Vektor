import 'dart:math' show max;

import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../limits.dart';
import 'everyday_spending.dart';
import 'savings_ledger.dart';
import 'user_state.dart';

/// Amounts for the plan from the closed periods (UC-4.5, UC-5.4).
abstract final class Hints {
  static HintsView compute(UserState state) {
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
        for (final period in last) EverydaySpending.actual(state, period),
      ]),
      line: people.every((amounts) => amounts.isEmpty)
          ? const Hint()
          : _average([
              for (final amounts in people)
                amounts.fold(zero, (sum, amount) => sum - amount),
            ]),
    );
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
