import 'package:vektor_core/vektor_core.dart';

import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'user_state.dart';

/// The money that is set aside.
abstract final class SavingsLedger {
  /// The contingency reserve (UC-5.6). Null until the line is set.
  static ReserveView? reserve(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final plan = PlanResolver.current(state, today);
    final accountId =
        plan.reserveAccountId ??
        plan.schedule?.accountId ??
        state.everydayAccounts.firstOrNull?.id;

    if (period == null ||
        accountId == null ||
        plan.line == null && state.reserveEntries.isEmpty) {
      return null;
    }

    final zero = Money(0, state.currency);
    final line = period.kind == PeriodKind.initial ? null : plan.line?.amount;
    var lineLeft = line ?? zero;
    var amount = state.reserveEntries.fold(zero, (sum, entry) => sum + entry);
    final expenses = <CoveredExpense>[];

    for (final expense in peopleExpenses(state, period)) {
      final spent = zero - expense.amount;
      final byLine = _smaller(spent, lineLeft);
      final byReserve = _smaller(spent - byLine, amount);

      lineLeft -= byLine;
      amount -= byReserve;
      expenses.add(
        CoveredExpense(
          transactionId: expense.id,
          byLine: byLine,
          byReserve: byReserve,
        ),
      );
    }

    return ReserveView(
      accountId: accountId,
      amount: amount,
      line: line,
      lineLeft: lineLeft,
      expenses: expenses,
    );
  }

  /// The expenses "for people and the unexpected" of [period], by date.
  static List<Transaction> peopleExpenses(UserState state, PeriodRef period) =>
      state
          .expensesFor((assignment) => assignment is PeopleUnexpected)
          .where(
            (expense) =>
                PeriodCalendar.periodOf(state, expense.occurredOn) == period,
          )
          .toList()
        ..sort((a, b) {
          final byDate = a.occurredOn.compareTo(b.occurredOn);

          return byDate != 0 ? byDate : a.id.compareTo(b.id);
        });

  static Money _smaller(Money a, Money b) => (a - b).isNegative ? a : b;
}
