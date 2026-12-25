import 'package:vektor_core/vektor_core.dart';

import '../engine/matching.dart';
import '../engine/user_state.dart';

/// The two sides of a transfer between own accounts (spec "Contribution
/// deposited", item 3).
abstract final class TransferMatcher {
  /// The other side of [t], which may be not in [state] yet. It can already be
  /// in a transfer that has only one side. With [otherAccountId] only one of
  /// that account. None of [apart], see `findKeptApart`: but what is in a
  /// transfer already waits for its other side. [withoutEveryday]: no expense that
  /// the user has called everyday in the review. [withOutside]: also a credit that
  /// the user has called money from outside.
  static Transaction? pair(
    UserState state,
    Transaction t, {
    String? otherAccountId,
    Set<(String, LocalDate)> apart = const {},
    bool withoutEveryday = false,
    bool withOutside = false,
  }) {
    if (t.amount.minor == 0 || !_isFree(state, t)) return null;

    final opposite = Money(0, state.currency) - t.amount;

    return nearestTo(t, [
      for (final account in state.activeAccounts)
        if (account.id != t.accountId &&
            (otherAccountId == null || account.id == otherAccountId))
          for (final other in state.transactionsOf(account.id))
            if (other.amount == opposite &&
                !(withoutEveryday && isAnsweredEveryday(other)) &&
                (withOutside || !isFromOutside(state, other)) &&
                isNear(other.occurredOn, t.occurredOn) &&
                (other.transferId != null ||
                    !apart.contains((account.id, other.occurredOn))) &&
                _isFree(state, other) &&
                _isFor(state, other, t.accountId))
              other,
    ]);
  }

  static bool isAnsweredEveryday(Transaction t) =>
      t.amount.isNegative && t.assignment is Everyday;

  static bool isFromOutside(UserState state, Transaction t) =>
      switch (state.transferOf(t)?.assignment) {
        final ToSavings it => it.isFromOutside,
        _ => false,
      };

  /// The transfer of [side] can name the account that it waits for.
  static bool _isFor(UserState state, Transaction side, String accountId) {
    final account = state.transferOf(side)?.otherAccountId;

    return account == null || account == accountId;
  }

  /// Not when the user has said what it was for. An unknown transaction of a
  /// balance is one side only after the user has said so.
  static bool _isFree(UserState state, Transaction t) {
    if (t.transferId != null) {
      return !state.transactions.any(
        (other) => other.id != t.id && other.transferId == t.transferId,
      );
    }

    return t.discrepancyOf == null &&
        (t.assignment == null || t.assignment is Everyday);
  }
}
