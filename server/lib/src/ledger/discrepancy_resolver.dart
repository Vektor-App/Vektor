import 'package:vektor_core/vektor_core.dart';

import '../engine/balance_calculator.dart';
import '../engine/user_state.dart';

/// Spec "Account balance", item 7.
abstract final class DiscrepancyResolver {
  /// The difference of [snapshot], which is not in [state] yet, from the
  /// calculated balance. Null if there is nothing to compare: it is the first
  /// one or not the freshest.
  static Money? compare(UserState state, BalanceSnapshot snapshot) {
    final isFreshest = _snapshotsOf(
      state,
      snapshot.accountId,
    ).every((other) => other.moment.compareTo(snapshot.moment) <= 0);
    final calculated = BalanceCalculator.calculatedAt(
      state,
      snapshot.accountId,
      snapshot.moment,
    );
    if (!isFreshest || calculated == null) return null;

    // A posted balance does not have the open holds in it.
    final available = state
        .transactionsOf(snapshot.accountId)
        .where(
          (t) =>
              snapshot.isPosted &&
              t.status == TransactionStatus.hold &&
              BalanceCalculator.isIncluded(state, snapshot, t),
        )
        .fold(snapshot.amount, (sum, t) => sum + t.amount);

    return available - calculated;
  }

  /// The unknown transaction that [late], which is not in [state] yet, explains.
  /// It is a part of the difference of the earliest snapshot with [late] in it,
  /// of equal moments the one recorded first: the balance of that one already
  /// had it, so it explains nothing later.
  static Transaction? lateArrival(UserState state, Transaction late) {
    BalanceSnapshot? earliest;

    for (final snapshot in _snapshotsOf(state, late.accountId)) {
      if (BalanceCalculator.isIncluded(state, snapshot, late) &&
          (earliest == null ||
              snapshot.moment.compareTo(earliest.moment) < 0)) {
        earliest = snapshot;
      }
    }

    if (earliest == null) return null;

    final waiting = {
      for (final item in state.reviewItems)
        if (item.kind == ReviewItemKind.discrepancy) item.transactionId,
    };

    return state
        .transactionsOf(late.accountId)
        .where(
          (t) =>
              t.discrepancyOf == earliest!.id &&
              waiting.contains(t.id) &&
              t.amount.isNegative == late.amount.isNegative,
        )
        .firstOrNull;
  }

  static Iterable<BalanceSnapshot> _snapshotsOf(
    UserState state,
    String accountId,
  ) => state.snapshots.where((snapshot) => snapshot.accountId == accountId);
}
