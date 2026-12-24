import 'package:vektor_core/vektor_core.dart';

import 'balance_calculator.dart';
import 'user_state.dart';

abstract final class EverydaySpending {
  /// What went from the everyday accounts in [period] without a label
  /// (UC-4.6): balance at the start + labelled inflows − labelled outflows −
  /// balance at the end.
  static Money actual(UserState state, PeriodRef period) {
    SnapshotMoment startOf(LocalDate date) =>
        SnapshotMoment(state.timeZone.startOf(date), 0);

    final start = startOf(period.start);
    final end = period.end == null ? null : startOf(period.end!);

    return state.everydayAccounts
        .map((account) => _ofAccount(state, account.id, start, end))
        .fold(Money(0, state.currency), (sum, spent) => sum + spent);
  }

  static Money _ofAccount(
    UserState state,
    String accountId,
    SnapshotMoment start,
    SnapshotMoment? end,
  ) {
    final zero = Money(0, state.currency);
    final endBalance = end == null
        ? BalanceCalculator.current(state, accountId)?.available
        : BalanceCalculator.calculatedAt(state, accountId, end);
    // The account did not exist yet.
    if (endBalance == null) return zero;

    var startBalance = BalanceCalculator.calculatedAt(state, accountId, start);
    bool Function(Transaction) isAtStart = (t) =>
        BalanceCalculator.isBefore(state, t, start);

    // Created during the period: counted from its first entered balance.
    if (startBalance == null) {
      final first = state.snapshots
          .where((snapshot) => snapshot.accountId == accountId)
          .reduce((a, b) => b.moment.compareTo(a.moment) < 0 ? b : a);
      startBalance = BalanceCalculator.calculatedAt(
        state,
        accountId,
        first.moment,
      )!;
      isAtStart = (t) => BalanceCalculator.isIncluded(state, first, t);
    }

    final labelled = state
        .transactionsOf(accountId)
        .where(
          (t) =>
              state.isLabelled(t) &&
              !isAtStart(t) &&
              (end == null || BalanceCalculator.isBefore(state, t, end)),
        )
        .fold(zero, (sum, t) => sum + t.amount);

    return startBalance + labelled - endBalance;
  }
}
