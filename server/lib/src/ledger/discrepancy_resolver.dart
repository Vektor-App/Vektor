import 'package:vektor_core/vektor_core.dart';

import '../engine/balance_calculator.dart';
import '../engine/user_state.dart';

/// What is unknown of the balance [snapshot] now: what is left of its [unknown]
/// transactions, of which [first] is the difference itself, and what is in none
/// of them.
typedef Resolved = ({
  BalanceSnapshot snapshot,
  Transaction first,
  Map<Transaction, Money> unknown,
  Money rest,
});

/// Spec "Account balance", item 7.
abstract final class DiscrepancyResolver {
  /// The difference of [snapshot], which is not in [state] yet, from the
  /// calculated balance. Null if there is nothing to compare: it is the first
  /// one or not the freshest.
  static Money? compare(UserState state, BalanceSnapshot snapshot) {
    final calculated = BalanceCalculator.calculatedAt(
      state,
      snapshot.accountId,
      snapshot.moment,
    );
    if (!isFreshest(state, snapshot) || calculated == null) return null;

    // A posted balance does not have the open holds in it.
    final available = state
        .transactionsOf(snapshot.accountId)
        .where((t) => BalanceCalculator.isHoldAt(state, snapshot, t))
        .fold(snapshot.amount, (sum, t) => sum + t.amount);

    return available - calculated;
  }

  static bool isFreshest(UserState state, BalanceSnapshot snapshot) => state
      .snapshots
      .where((other) => other.accountId == snapshot.accountId)
      .every((other) => other.moment.compareTo(snapshot.moment) <= 0);

  /// All unknown transactions, computed from the whole difference of each balance
  /// and from what it did not know and what counts now. So the order in which the
  /// late ones came, changed and went does not matter.
  ///
  /// The first unknown one is the difference: a late one of the same sign reduces
  /// it, not below 0. When the user has decided about it, everything late counts:
  /// what does not fit into it any more is a new difference, from [threshold] on.
  static Iterable<Resolved> resolve(
    UserState state, {
    required int? threshold,
  }) sync* {
    final merged = {for (final t in state.transactions) ?t.mergedInto};
    final unknownOf = <String, List<Transaction>>{};

    for (final account in state.accounts) {
      for (final t in state.transactionsOf(account.id)) {
        if (t.discrepancyOf case final id?) (unknownOf[id] ??= []).add(t);
      }
    }

    for (final snapshot in state.snapshots) {
      final unknown = unknownOf[snapshot.id];
      if (unknown == null) continue;

      unknown.sort((a, b) => a.recordedRev.compareTo(b.recordedRev));
      final late = [
        for (final t in state.transactionsOf(snapshot.accountId))
          if (t.discrepancyOf == null &&
              // Also in the last check, this one leaves few for the others.
              !_isKnown(state, snapshot, t) &&
              BalanceCalculator.isIncluded(state, snapshot, t) &&
              !BalanceCalculator.isHoldAt(state, snapshot, t) &&
              _home(state, t)?.id == snapshot.id)
            t,
      ];
      bool isDecided(Transaction t) =>
          merged.contains(t.id) || t.transferId != null || t.assignment != null;
      bool canChange(Transaction t) =>
          !merged.contains(t.id) && _isLoose(state, t);
      int apartFrom(Transaction t) => _sum(
        late.where(
          (other) => state
              .purchaseOf(other)
              .records
              .any((record) => state.isDismissed(t.id, record.id)),
        ),
      );

      final [first, ...others] = unknown;
      final whole = first.difference.minor;
      int explained([bool Function(Transaction)? isMeant]) =>
          _explainedBy(state, snapshot, late, isMeant ?? (_) => true);
      final isExact = isDecided(first) || others.any(isDecided);
      final left = <Transaction, int>{
        for (final t in others)
          if (!canChange(t)) t: t.amount.minor,
      };
      var rest =
          whole - explained() - left.values.fold<int>(0, (a, b) => a + b);

      if (!canChange(first)) {
        left[first] = first.amount.minor;
      } else if (isDecided(first)) {
        left[first] = _within(whole, rest + apartFrom(first));
      } else {
        final same = explained((t) => t.amount.minor.sign == whole.sign);
        left[first] = _within(whole, whole - same + apartFrom(first));
      }

      rest = isExact ? rest - left[first]! : -apartFrom(first);

      for (final t in others) {
        if (!canChange(t) || !isDecided(t)) continue;

        final part = _within(t.difference.minor, rest + apartFrom(t));
        left[t] = part;
        rest -= part;
      }

      if (threshold == null || rest.abs() < threshold) rest = 0;

      for (final t in others.where((t) => !isDecided(t))) {
        left[t] = rest;
        rest = 0;
      }

      Money money(int minor) => Money(minor, first.amount.currency);

      yield (
        snapshot: snapshot,
        first: first,
        unknown: left.map((t, minor) => MapEntry(t, money(minor))),
        rest: money(rest),
      );
    }
  }

  static int _sum(Iterable<Transaction> transactions) =>
      transactions.fold<int>(0, (sum, t) => sum + t.amount.minor);

  /// What those of [late] that are meant explain of the difference of
  /// [snapshot]. A balance before it that was not compared shows how much was
  /// missing by then: more than that is not of this difference. It says nothing
  /// about what was recorded before it.
  static int _explainedBy(
    UserState state,
    BalanceSnapshot snapshot,
    List<Transaction> late,
    bool Function(Transaction) isMeant,
  ) {
    final earlier = [
      for (final other in state.snapshots)
        if (other.accountId == snapshot.accountId &&
            other.moment.compareTo(snapshot.moment) < 0)
          other,
    ]..sort((a, b) => a.moment.compareTo(b.moment));
    final baseAt = earlier.lastIndexWhere((other) => !_isBeside(state, other));
    var left = late.where(isMeant).toList();
    var explained = 0;
    var missingBefore = 0;

    for (final between in earlier.skip(baseAt + 1)) {
      bool isIn(Transaction t) =>
          BalanceCalculator.isIncluded(state, between, t);
      bool isMissed(Transaction t) =>
          isIn(t) && late.contains(t) && !_isKnown(state, between, t);

      final missing =
          _availableIn(state, between) -
          _availableIn(state, earlier[baseAt]) -
          _sum(
            state
                .transactionsOf(snapshot.accountId)
                .where(
                  (t) =>
                      isIn(t) &&
                      !isMissed(t) &&
                      !BalanceCalculator.isIncluded(state, earlier[baseAt], t),
                ),
          );
      explained += _within(missing - missingBefore, _sum(left.where(isMissed)));
      left = left.where((t) => !isMissed(t)).toList();
      missingBefore = missing;
    }

    return explained + _sum(left);
  }

  static int _availableIn(UserState state, BalanceSnapshot snapshot) =>
      snapshot.amount.minor +
      _sum(
        state
            .transactionsOf(snapshot.accountId)
            .where((t) => BalanceCalculator.isHoldAt(state, snapshot, t)),
      );

  /// [minor], but between 0 and [whole].
  static int _within(int whole, int minor) => minor.sign != whole.sign
      ? 0
      : minor.abs() > whole.abs()
      ? whole
      : minor;

  /// Whether [snapshot] was compared with a balance that had [t] in it. A record
  /// that did not count then is known only when the one that did is gone. One that
  /// was after the balance is late when it is moved before it.
  static bool _isKnown(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction t,
  ) => state.purchaseOf(t).records.any((record) {
    if (record.recordedRev >= snapshot.rev) return false;

    final instead = snapshot.unseen[record.id];
    if (instead == null) return true;
    if (instead == record.id) return false;

    // It takes its place, unless the user has called them different.
    bool isGone(String id) => switch (state.byId[id]) {
      null => false,
      final t => t.isDeleted || t.isCancelled,
    };
    final next = snapshot.unseen.entries
        .where(
          (other) =>
              other.value == instead &&
              !isGone(other.key) &&
              !state.isDismissed(other.key, instead),
        )
        .firstOrNull;

    return isGone(instead) && next?.key == record.id;
  });

  /// The balance that did not know [t] although it had it: the earliest one with
  /// [t] in it, of equal moments the one recorded first. That one is the base of
  /// all later ones. Null when it knew [t].
  static BalanceSnapshot? _home(UserState state, Transaction t) {
    BalanceSnapshot? earliest;

    for (final snapshot in state.snapshots) {
      if (snapshot.accountId != t.accountId ||
          earliest != null && snapshot.moment.compareTo(earliest.moment) >= 0 ||
          !BalanceCalculator.isIncluded(state, snapshot, t) ||
          _isBeside(state, snapshot)) {
        continue;
      }

      earliest = snapshot;
    }

    return earliest == null || _isKnown(state, earliest, t) ? null : earliest;
  }

  /// Whether [snapshot] was not the freshest when it was recorded: it was not
  /// compared, the difference is of a later one.
  static bool _isBeside(UserState state, BalanceSnapshot snapshot) =>
      state.snapshots.any(
        (other) =>
            other.accountId == snapshot.accountId &&
            other.rev < snapshot.rev &&
            other.moment.compareTo(snapshot.moment) > 0,
      );

  /// Not a part of a payment, a payout, a transfer, the savings or a closed
  /// period.
  static bool _isLoose(UserState state, Transaction t) {
    if (t.transferId != null) return false;

    return switch (t.assignment) {
      null => true,
      Everyday() || LargeOther() || OtherIncome() => switch (state.openPeriod) {
        null => true,
        final period => t.occurredOn.compareTo(period.start) >= 0,
      },
      _ => false,
    };
  }

  /// The unknown one that the user has decided about when it can be [late], which
  /// is not in [state] yet: it has the same amount, or is a transfer, whose amount
  /// does not change.
  static Transaction? decidedArrival(UserState state, Transaction late) {
    final home = _home(state, late);
    if (home == null) return null;

    final waiting = {
      for (final item in state.reviewItems)
        if (item.kind == ReviewItemKind.discrepancy) item.transactionId,
    };

    return state
        .transactionsOf(late.accountId)
        .where(
          (t) =>
              t.discrepancyOf == home.id &&
              !waiting.contains(t.id) &&
              t.amount.minor != 0 &&
              t.amount.isNegative == late.amount.isNegative &&
              (t.transferId != null || t.amount == late.amount) &&
              state.purchaseOf(t).others.isEmpty &&
              !state.isDismissed(t.id, late.id),
        )
        .firstOrNull;
  }
}
