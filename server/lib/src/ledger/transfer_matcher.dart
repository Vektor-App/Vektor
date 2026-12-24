import 'package:vektor_core/vektor_core.dart';

import '../engine/matching.dart';
import '../engine/user_state.dart';

/// The two sides of a transfer between own accounts (spec "Contribution
/// deposited", item 3).
abstract final class TransferMatcher {
  /// The other side of [t], which may be not in [state] yet. It can already be
  /// in a transfer that has only one side.
  static Transaction? pair(UserState state, Transaction t) {
    if (t.amount.minor == 0 || !_isFree(state, t)) return null;

    final opposite = Money(0, state.currency) - t.amount;

    return nearestTo(t, [
      for (final account in state.activeAccounts)
        if (account.id != t.accountId)
          for (final other in state.transactionsOf(account.id))
            if (other.amount == opposite &&
                isNear(other.occurredOn, t.occurredOn) &&
                _isFree(state, other))
              other,
    ]);
  }

  /// Not when the user has said what it was for. An unknown transaction of a
  /// balance is not one side of anything.
  static bool _isFree(UserState state, Transaction t) {
    if (t.discrepancyOf != null) return false;

    if (t.transferId != null) {
      return !state.transactions.any(
        (other) => other.id != t.id && other.transferId == t.transferId,
      );
    }

    return t.assignment == null || t.assignment is Everyday;
  }
}
