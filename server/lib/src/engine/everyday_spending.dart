import 'dart:math' show max, min;

import 'package:vektor_core/vektor_core.dart';

import '../ledger/discrepancy_resolver.dart';
import 'balance_calculator.dart';
import 'user_state.dart';

abstract final class EverydaySpending {
  /// What went from the everyday accounts in [period] without a label
  /// (UC-4.6): balance at the start + labelled inflows − labelled outflows −
  /// balance at the end. What waits in the "review" queue counts until the user
  /// says what it was, but not in a hint: [withWaiting] is false there. Of what
  /// is shared with a joint payer only the own part is spending (UC-23).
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
        .fold(_ofLedgers(state, period), (sum, spent) => sum + spent);
  }

  /// The own part of the purchases of the joint payers, and what cash has
  /// settled, in the ledgers in the currency of [state]. Not what the user has
  /// paid from an account in another currency. A record with a transaction counts
  /// where that is, see [_partOf]; one whose transaction waits as a possible
  /// duplicate, or is for something else, is without one here.
  static Money _ofLedgers(UserState state, PeriodRef period) {
    bool isAlone(SharedRecord record) => switch (record.transactionId) {
      null => true,
      final id => switch (state.byId[id]) {
        final t? =>
          !t.isDeleted && !t.isCancelled && state.sharedOf(t)?.id != record.id,
        null => false,
      },
    };

    return state.shared
        .where(
          (record) =>
              record.claim.currency == state.currency &&
              !record.isOtherCurrency &&
              record.date.compareTo(period.start) >= 0 &&
              (period.end == null || record.date.compareTo(period.end!) < 0) &&
              isAlone(record),
        )
        .fold(Money(0, state.currency), (sum, record) => sum - record.claim);
  }

  /// How much of [t], which has a label, was not everyday spending: of a shared
  /// purchase that is the part of the other one. The record can have another
  /// amount than [t], but no more than [t] is of it.
  static Money _partOf(UserState state, Transaction t) {
    if (t.assignment?.sharedRecordId == null) return t.amount;

    final part = -(state.sharedOf(t)?.claim.minor ?? 0);

    return Money(
      t.amount.isNegative
          ? max(part, t.amount.minor)
          : min(part, t.amount.minor),
      state.currency,
    );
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
      isAtStart = (t) => BalanceCalculator.isIncluded(state, first, t)
          ? !later.contains(t)
          // Taken off already: a posted balance lacks what was a hold then.
          : state.purchaseOf(t).posting != null &&
                BalanceCalculator.isBefore(state, t, first.moment);
    }

    final labelled = state
        .transactionsOf(accountId)
        .where(
          (t) =>
              (state.isLabelled(t) || waiting.contains(t.id)) &&
              !isAtStart(t) &&
              (end == null || BalanceCalculator.isBefore(state, t, end)),
        )
        .fold(
          zero,
          (sum, t) =>
              sum + (waiting.contains(t.id) ? t.amount : _partOf(state, t)),
        );

    return startBalance + labelled - endBalance;
  }
}
