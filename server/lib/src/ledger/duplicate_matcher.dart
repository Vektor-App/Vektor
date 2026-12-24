import 'package:vektor_core/vektor_core.dart';

import '../engine/matching.dart';
import '../engine/user_state.dart';
import '../limits.dart';

/// One purchase that came from several sources (UC-18). The transaction in
/// question may be not in the state yet.
abstract final class DuplicateMatcher {
  /// The transaction that may be the same as [t].
  static Transaction? candidate(UserState state, Transaction t) => _nearest(
    state,
    t,
    (other) => other.source == t.source
        ? _isReissued(other, t)
        : isNear(other.occurredOn, t.occurredOn) && _isSameAmount(other, t),
  );

  /// The hold that [posting] of a statement or a notification settles.
  static Transaction? holdFor(UserState state, Transaction posting) {
    if (posting.status != TransactionStatus.posted) return null;

    return _nearest(
      state,
      posting,
      (hold) =>
          hold.status == TransactionStatus.hold &&
          switch (posting.source) {
            BalanceSource.statement =>
              isNear(hold.occurredOn, posting.occurredOn) &&
                  isWithin(maxFxDifference, hold.amount, posting.amount),
            // The key has the package of the app in it.
            BalanceSource.notification =>
              posting.notificationKey != null &&
                  hold.notificationKey == posting.notificationKey &&
                  hold.amount == posting.amount,
            BalanceSource.manual => false,
          },
    );
  }

  /// Of the transactions of the account that [t] can still be the same as. An
  /// unknown one of a balance is explained by its own rule.
  static Transaction? _nearest(
    UserState state,
    Transaction t,
    bool Function(Transaction other) isMatch,
  ) => nearestTo(
    t,
    state
        .transactionsOf(t.accountId)
        .where(
          (other) =>
              other.discrepancyOf == null &&
              isMatch(other) &&
              !state.isDismissed(other.id, t.id) &&
              !_hasRecordLike(state, other, t),
        ),
  );

  /// Whether [other] is merged with, or waits for a decision about, another
  /// record from the source of [t]: two lines of a statement are two purchases.
  static bool _hasRecordLike(
    UserState state,
    Transaction other,
    Transaction t,
  ) {
    final waiting = {
      for (final item in state.reviewItems)
        if (item.kind == ReviewItemKind.duplicate)
          if (item.otherTransactionId == other.id)
            item.transactionId
          else if (item.transactionId == other.id)
            item.otherTransactionId,
    };

    return state.transactions.any(
      (record) =>
          record.id != t.id &&
          (record.mergedInto == other.id || waiting.contains(record.id)) &&
          record.source == t.source &&
          record.importId == t.importId,
    );
  }

  /// The same line with another description in a statement of another import.
  static bool _isReissued(Transaction a, Transaction b) =>
      a.source == BalanceSource.statement &&
      a.importId != b.importId &&
      a.statementKey != b.statementKey &&
      a.occurredOn == b.occurredOn &&
      a.amount == b.amount;

  /// A notification can have the amount in the currency of the purchase, the
  /// posting is that of the statement.
  static bool _isSameAmount(Transaction a, Transaction b) =>
      switch ((a.source, b.source)) {
        (BalanceSource.notification, BalanceSource.statement) => isWithin(
          maxFxDifference,
          a.amount,
          b.amount,
        ),
        (BalanceSource.statement, BalanceSource.notification) => isWithin(
          maxFxDifference,
          b.amount,
          a.amount,
        ),
        _ => a.amount == b.amount,
      };
}
