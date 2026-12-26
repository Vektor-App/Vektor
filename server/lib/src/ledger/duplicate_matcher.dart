import 'package:vektor_core/vektor_core.dart';

import '../engine/matching.dart';
import '../engine/user_state.dart';
import '../limits.dart';

/// One purchase that came from several sources (UC-18). The transaction in
/// question may be not in the state yet.
abstract final class DuplicateMatcher {
  /// The one of [among], all of the account by default, that may be the same
  /// as [t].
  static Transaction? candidate(
    UserState state,
    Transaction t, {
    List<Transaction>? among,
  }) => _nearest(
    state,
    t,
    among,
    (own, other) =>
        other.source == own.source &&
            (other.source != BalanceSource.notification ||
                !_isOtherPhone(other, own))
        ? _isReissued(other, own)
        : isNear(other.occurredOn, own.occurredOn) && _isSameAmount(other, own),
  );

  /// The hold that [t], a posting of a statement or a notification, settles. For
  /// a hold that comes later than its posting, that posting.
  static Transaction? holdFor(
    UserState state,
    Transaction t, {
    List<Transaction>? among,
  }) => _nearest(
    state,
    t,
    among,
    (own, other) => own.isHold ? _settles(other, own) : _settles(own, other),
  );

  static bool _settles(Transaction posting, Transaction hold) =>
      posting.status == TransactionStatus.posted &&
      hold.isHold &&
      switch (posting.source) {
        BalanceSource.statement =>
          isNear(hold.occurredOn, posting.occurredOn) &&
              isWithin(maxFxDifference, hold.amount, posting.amount),
        // The key has the package of the app in it. The app can use it again.
        BalanceSource.notification =>
          posting.notificationKey != null &&
              hold.notificationKey == posting.notificationKey &&
              hold.amount == posting.amount &&
              !_isAfter(hold, posting),
        BalanceSource.manual => false,
      };

  static bool _isAfter(Transaction a, Transaction b) =>
      switch ((a.occurredAt, b.occurredAt)) {
        (final a?, final b?) => a.isAfter(b),
        _ => a.occurredOn.compareTo(b.occurredOn) > 0,
      };

  /// Of the transactions of the account the one that [t] can still be the same
  /// as, by any of the records of both. An unknown one of a balance is only a
  /// difference: it is compared by what is known to be the same.
  static Transaction? _nearest(
    UserState state,
    Transaction t,
    List<Transaction>? among,
    bool Function(Transaction own, Transaction other) isMatch,
  ) {
    final own = state.purchaseOf(t).records;
    bool isApart(Transaction other) =>
        own.any((a) => _isLike(a, other) || state.isDismissed(a.id, other.id));
    final firstOf = <Transaction, Transaction>{};
    // The key of a notification says more than its day.
    final others =
        among ??
        (own.any((a) => a.source == BalanceSource.notification)
            ? state.transactionsOf(t.accountId)
            : {
                for (final Transaction(:occurredOn) in own)
                  ...state.transactionsNear(t.accountId, occurredOn),
              });

    for (final other in others) {
      if (other.id == t.id) continue;

      final purchase = state.purchaseOf(other);
      final isUnknown = other.discrepancyOf != null;
      if (isUnknown && own.any((a) => state.isDismissed(a.id, other.id))) {
        continue;
      }

      final records = isUnknown ? purchase.others : purchase.records;
      // First what rules most of them out.
      final matching = records
          .where((record) => own.any((a) => isMatch(a, record)))
          .toList();

      if (matching.isNotEmpty && !records.any(isApart)) {
        for (final record in matching) {
          firstOf[record] = other;
        }
      }
    }

    return firstOf[nearestTo(t, firstOf.keys)];
  }

  /// Two records of one kind from one source are two purchases, such as two
  /// lines of a statement.
  static bool _isLike(Transaction a, Transaction b) =>
      a.source == b.source &&
      a.importId == b.importId &&
      a.deviceId == b.deviceId &&
      a.isHold == b.isHold;

  /// Both phones of the user show the notifications of the bank.
  static bool _isOtherPhone(Transaction a, Transaction b) =>
      a.deviceId != null && b.deviceId != null && a.deviceId != b.deviceId;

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
