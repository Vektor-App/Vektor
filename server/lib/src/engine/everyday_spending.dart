import 'package:vektor_core/vektor_core.dart';

import '../ledger/discrepancy_resolver.dart';
import 'balance_calculator.dart';
import 'user_state.dart';

abstract final class EverydaySpending {
  /// What went from the everyday accounts in [period] without a label
  /// (UC-4.6): balance at the start + labelled inflows − labelled outflows −
  /// balance at the end. What waits in the "review" queue counts until the user
  /// says what it was, but not in a hint: [withWaiting] is false there.
  static Money actual(
    UserState state,
    PeriodRef period, {
    bool withWaiting = true,
  }) {
    SnapshotMoment startOf(LocalDate date) =>
        SnapshotMoment(state.timeZone.startOf(date), 0);

    final start = startOf(period.start);
    final end = period.end == null ? null : startOf(period.end!);
    final waiting = {
      if (!withWaiting)
        for (final item in state.reviewItems) item.transactionId,
    };

    // What was spent from one before it was archived is spent.
    return state.accounts
        .where((account) => account.type == AccountType.everyday)
        .map((account) => _ofAccount(state, account.id, start, end, waiting))
        .fold(Money(0, state.currency), (sum, spent) => sum + spent);
  }

  static Money _ofAccount(
    UserState state,
    String accountId,
    SnapshotMoment start,
    SnapshotMoment? end,
    Set<String?> waiting,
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
      // One that is a part of a later difference was made after it.
      final later = DiscrepancyResolver.explainingLines(state, accountId);
      isAtStart = (t) =>
          BalanceCalculator.isIncluded(state, first, t) && !later.contains(t);
    }

    final labelled = state
        .transactionsOf(accountId)
        .where(
          (t) =>
              (state.isLabelled(t) || waiting.contains(t.id)) &&
              !isAtStart(t) &&
              (end == null || BalanceCalculator.isBefore(state, t, end)),
        )
        .fold(zero, (sum, t) => sum + t.amount);

    return startBalance + labelled - endBalance;
  }
}
