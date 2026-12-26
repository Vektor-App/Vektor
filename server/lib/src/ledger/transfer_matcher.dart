import 'package:vektor_core/vektor_core.dart';

import '../engine/user_state.dart';
import '../limits.dart';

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
    if (t.amount.minor == 0 || !state.isFreeSide(t)) return null;

    bool fits(FreeSideKind kind, Transaction side) =>
        // Only an expense is answered with it.
        !(withoutEveryday && kind.isEveryday && !t.amount.isNegative) &&
        (withOutside || !kind.isFromOutside) &&
        (kind.isInTransfer ||
            !apart.contains((side.accountId, side.occurredOn))) &&
        // The transfer can name the account that it waits for.
        (kind.otherAccountId ?? t.accountId) == t.accountId;

    // The nearest day, then the earlier one, then the smaller id.
    for (var i = 0; i <= matchingDays; i++) {
      for (final shift in {-i, i}) {
        Transaction? first;

        for (final Account(:id) in state.activeAccounts) {
          if (id == t.accountId ||
              otherAccountId != null && id != otherAccountId) {
            continue;
          }

          for (final MapEntry(key: kind, value: sides) in state.freeSidesOf(
            id,
            -t.amount.minor,
            t.occurredOn,
            shift: shift,
          )) {
            final side = sides[sides.firstKey()];
            if (side == null || !fits(kind, side)) continue;

            if (first == null || side.id.compareTo(first.id) < 0) first = side;
          }
        }

        if (first != null) return first;
      }
    }

    return null;
  }

  static bool isAnsweredEveryday(Transaction t) =>
      t.amount.isNegative && t.assignment is Everyday;

  static bool isFromOutside(UserState state, Transaction t) =>
      switch (state.transferOf(t)?.assignment) {
        final ToSavings it => it.isFromOutside,
        _ => false,
      };
}
