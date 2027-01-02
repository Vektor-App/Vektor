import 'package:vektor_core/vektor_core.dart';

import 'period_calendar.dart';
import 'purchase.dart';
import 'user_state.dart';

class AccountBalance {
  const AccountBalance({
    required this.available,
    this.posted,
    required this.source,
    required this.asOf,
    required this.holds,
    required this.firstAt,
  });

  final Money available;

  /// Known only when the last snapshot is a posted one.
  final Money? posted;
  final BalanceSource source;

  /// The moment of the last snapshot. For a statement it is the last second of
  /// its day, so that it has the date of the statement.
  final DateTime asOf;

  /// The sum of the open holds with its sign.
  final Money holds;

  /// The moment of the first snapshot, as [asOf].
  final DateTime firstAt;
}

/// Spec "Account balance", items 1–6.
abstract final class BalanceCalculator {
  /// Null while the account has no balance snapshot.
  static AccountBalance? current(UserState state, String accountId) {
    final snapshot = _freshest(state, accountId, null);
    if (snapshot == null) return null;

    final transactions = state.transactionsOf(accountId);
    final holds = transactions.where((t) => t.status == TransactionStatus.hold);
    final zero = Money(0, snapshot.amount.currency);

    return AccountBalance(
      available: _from(state, snapshot, null),
      posted: snapshot.isPosted
          ? transactions
                .where(
                  (t) =>
                      t.status == TransactionStatus.posted &&
                      !isIncluded(state, snapshot, t),
                )
                .fold<Money>(snapshot.amount, (sum, t) => sum + t.amount)
          : null,
      source: snapshot.source,
      asOf: _shownAt(state, snapshot.moment),
      holds: holds.fold(zero, (sum, t) => sum + t.amount),
      firstAt: _shownAt(state, state.snapshotsOf(accountId).first.moment),
    );
  }

  static DateTime _shownAt(UserState state, SnapshotMoment moment) =>
      moment.rank == 0
      ? state.timeZone
            .startOf(dayAfter(_dayOf(state, moment)))
            .subtract(const Duration(seconds: 1))
      : moment.at;

  /// The available balance at [moment], without what came later. Null before
  /// the first snapshot.
  static Money? calculatedAt(
    UserState state,
    String accountId,
    SnapshotMoment moment,
  ) {
    final snapshot = _freshest(state, accountId, moment);

    return snapshot == null ? null : _from(state, snapshot, moment);
  }

  /// Whether [snapshot] already has [transaction] in it (item 4).
  static bool isIncluded(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction transaction,
  ) {
    final purchase = state.purchaseOf(transaction);
    final posting = snapshot.isPosted ? purchase.posting : null;
    final made = purchase.made;
    if (posting == null && _isLineAfter(state, snapshot, made)) return false;

    return posting == null
        ? purchase.has(snapshot.transactionId) ||
              _isBefore(state, made, snapshot.moment)
        : snapshot.transactionId == posting.id ||
              _isBefore(state, posting, snapshot.moment) &&
                  !_isPostedAfter(state, snapshot, purchase, posting);
  }

  /// Whether [posting], a line with only a date, came after the posted
  /// [snapshot] of its day: the hold did, or the balance was compared with it.
  static bool _isPostedAfter(
    UserState state,
    BalanceSnapshot snapshot,
    Purchase purchase,
    Transaction posting,
  ) =>
      posting.occurredAt == null &&
      (!_isBefore(state, purchase.made, snapshot.moment) ||
          posting.recordedRev >= snapshot.rev &&
              posting.occurredOn == _dayOf(state, snapshot.moment) &&
              purchase.records.any(
                (record) => record.isHold && record.recordedRev < snapshot.rev,
              ));

  /// Whether [made] is a line with only a date that came after [snapshot], a
  /// balance of its day.
  static bool _isLineAfter(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction made,
  ) =>
      made.occurredAt == null &&
      snapshot.unseen[made.id] == made.id &&
      // The user can have moved it to an earlier day.
      made.occurredOn.compareTo(_dayOf(state, snapshot.moment)) >= 0;

  /// Whether the posted [snapshot] lacks [transaction] because it was a hold
  /// then.
  static bool isHoldAt(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction transaction,
  ) =>
      snapshot.isPosted &&
      isBefore(state, transaction, snapshot.moment) &&
      (transaction.isHold || !isIncluded(state, snapshot, transaction));

  /// Whether [transaction] was made no later than [moment], by what all its
  /// records say.
  static bool isBefore(
    UserState state,
    Transaction transaction,
    SnapshotMoment moment,
  ) => _isBefore(state, state.purchaseOf(transaction).made, moment);

  /// One with only a date belongs to the whole day, a discrepancy to the moment
  /// of its snapshot.
  static bool _isBefore(
    UserState state,
    Transaction transaction,
    SnapshotMoment moment,
  ) {
    if (transaction.discrepancyOf case final id?) {
      return state.momentOf(id).compareTo(moment) <= 0;
    }

    // Two statements of a bank agree about the day, whatever the time is.
    final isOfStatements =
        moment.date != null && transaction.source == BalanceSource.statement;

    if (transaction.occurredAt case final at? when !isOfStatements) {
      return SnapshotMoment(at, 1).compareTo(moment) <= 0;
    }

    return transaction.occurredOn.compareTo(_dayOf(state, moment)) <= 0;
  }

  /// The end of a day is the start of the next one.
  static LocalDate _dayOf(UserState state, SnapshotMoment moment) =>
      moment.date ??
      state.dateOf(
        moment.rank == 0
            ? moment.at.subtract(const Duration(seconds: 1))
            : moment.at,
      );

  static BalanceSnapshot? _freshest(
    UserState state,
    String accountId,
    SnapshotMoment? until,
  ) {
    BalanceSnapshot? freshest;

    for (final snapshot in state.snapshots) {
      if (snapshot.accountId != accountId ||
          until != null && snapshot.moment.compareTo(until) > 0) {
        continue;
      }

      if (freshest == null || _compare(snapshot, freshest) >= 0) {
        freshest = snapshot;
      }
    }

    return freshest;
  }

  static int _compare(BalanceSnapshot a, BalanceSnapshot b) {
    final byMoment = a.moment.compareTo(b.moment);

    return byMoment != 0 ? byMoment : a.recordedAt.compareTo(b.recordedAt);
  }

  /// [snapshot] with the transactions after it, up to [until]. A posted one does
  /// not have the holds before it, so they are added too (item 3).
  static Money _from(
    UserState state,
    BalanceSnapshot snapshot,
    SnapshotMoment? until,
  ) => state
      .transactionsOf(snapshot.accountId)
      .where(
        (t) => isIncluded(state, snapshot, t)
            ? snapshot.isPosted && t.status == TransactionStatus.hold
            : until == null ||
                  isBefore(state, t, until) &&
                      // Another balance of its day.
                      !(until.rank == 1 &&
                          _dayOf(state, until) == t.occurredOn &&
                          _isLineAfter(
                            state,
                            snapshot,
                            state.purchaseOf(t).made,
                          )),
      )
      .fold(snapshot.amount, (sum, t) => sum + t.amount);
}
