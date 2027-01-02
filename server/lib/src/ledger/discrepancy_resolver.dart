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

  static bool isFreshest(UserState state, BalanceSnapshot snapshot) =>
      (state
              .snapshotsOf(snapshot.accountId)
              .lastOrNull
              ?.moment
              .compareTo(snapshot.moment) ??
          0) <=
      0;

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
    for (final account in state.accounts) {
      for (final unknown in _explain(state, account.id, threshold).unknown) {
        yield unknown.resolved;
      }
    }
  }

  /// The lines with only a date that are before the new balance [snapshot] and
  /// can be before or after the other balances of their day: nothing unknown of
  /// those is explained by them, so they came after all of those. Also after a
  /// statement of that day that lacks nothing: it did not have them.
  static Map<BalanceSnapshot, List<Transaction>> linesAfter(
    UserState state,
    BalanceSnapshot snapshot, {
    required int? threshold,
  }) {
    final base = state.snapshotsOf(snapshot.accountId).lastOrNull;
    if (base == null) return const {};

    final after = <BalanceSnapshot, List<Transaction>>{};
    Set<Transaction>? explaining;

    for (final t in state.transactionsOf(snapshot.accountId)) {
      final made = state.purchaseOf(t).made;
      if (t.discrepancyOf != null ||
          made.occurredAt != null ||
          base.moment.date != made.occurredOn && _hasDayOf(state, base, made) ||
          !_hasDayOf(state, snapshot, made)) {
        continue;
      }

      final homes = _homes(state, t);
      if (homes.isEmpty) continue;

      explaining ??= _explain(
        state,
        snapshot.accountId,
        threshold,
        withLinesOfDay: true,
      ).lines;
      if (explaining.contains(t)) continue;

      for (final home in homes) {
        (after[home] ??= []).add(made);
      }
    }

    return after;
  }

  /// The lines with only a date that are not in the calculation for the new
  /// balance [snapshot]: the last one may have them, and did not know them.
  static List<Transaction> linesOfLast(
    UserState state,
    BalanceSnapshot snapshot,
  ) {
    final last = state.snapshotsOf(snapshot.accountId).lastOrNull;

    return [
      if (last != null)
        for (final t in state.transactionsOf(snapshot.accountId))
          if (state.purchaseOf(t).made case final made
              when t.discrepancyOf == null &&
                  !_isSure(state, last, made) &&
                  BalanceCalculator.isIncluded(state, last, t))
            made,
    ];
  }

  /// The lines with only a date that explain something unknown.
  static Set<Transaction> explainingLines(UserState state, String accountId) =>
      _explain(state, accountId, 0).lines;

  /// The unknown ones of an account with what explains them, and the lines with
  /// only a date among that. Such a line can be a part of any difference of its
  /// day, or of the first one after it, so the lines go one after another, in an
  /// order of their own: first those that are exactly what is left, then those
  /// that fit.
  /// [withLinesOfDay]: also the lines that can be only in the statement of their
  /// day, when they fit as a whole into what the others leave of its difference.
  static ({List<_Unknown> unknown, Set<Transaction> lines}) _explain(
    UserState state,
    String accountId,
    int? threshold, {
    bool withLinesOfDay = false,
  }) {
    final ofSnapshot = <String, List<Transaction>>{};

    for (final t in state.unknownOf(accountId)) {
      (ofSnapshot[t.discrepancyOf!] ??= []).add(t);
    }

    if (ofSnapshot.isEmpty) return (unknown: const [], lines: const {});

    final merged = {for (final t in state.transactions) ?t.mergedInto};
    final unknown = {
      for (final snapshot in state.snapshotsOf(accountId))
        if (ofSnapshot[snapshot.id] case final transactions?)
          snapshot: _Unknown(state, snapshot, transactions, merged, threshold),
    };
    var lines = <(Transaction, List<BalanceSnapshot>)>[];
    final linesOfDay = <(Transaction, _Unknown)>[];

    for (final t in state.transactionsOf(accountId)) {
      if (t.discrepancyOf != null) continue;

      final homes = [
        for (final home in _homes(state, t))
          if (!BalanceCalculator.isHoldAt(state, home, t)) home,
      ];

      final made = state.purchaseOf(t).made;

      if (homes.length > 1 ||
          homes.length == 1 && !_isSure(state, homes.single, made)) {
        lines.add((t, homes));
      } else {
        final of = unknown[homes.firstOrNull];

        if (of != null &&
            withLinesOfDay &&
            made.occurredAt == null &&
            made.occurredOn == of.snapshot.moment.date) {
          linesOfDay.add((t, of));
        } else {
          of?.add(t, t.amount.minor);
        }
      }
    }

    String keyOf(Transaction t) => t.statementKey ?? t.id;
    int inOrder((Transaction, Object) a, (Transaction, Object) b) {
      final byAmount = b.$1.amount.minor.abs() - a.$1.amount.minor.abs();

      return byAmount != 0 ? byAmount : keyOf(a.$1).compareTo(keyOf(b.$1));
    }

    lines.sort(inOrder);
    final explaining = <Transaction>{};

    for (final bool Function(_Unknown, Transaction) isFor in [
      (of, t) => of.has(t),
      (of, t) => of.roomFor(t) == t.amount.minor,
      (of, t) => of.roomFor(t) != 0,
    ]) {
      final others = <(Transaction, List<BalanceSnapshot>)>[];

      for (final (t, homes) in lines) {
        final fitting = [
          for (final home in homes)
            if (unknown[home] case final of? when isFor(of, t)) of,
        ];
        final found =
            fitting.where((of) => of.isWaiting).firstOrNull ??
            fitting.firstOrNull;

        if (found == null) {
          others.add((t, homes));
          continue;
        }

        explaining.add(t);
        found.add(
          t,
          // A balance of its day may not have it: it makes no new difference.
          _hasDayOf(state, found.snapshot, state.purchaseOf(t).made)
              ? t.amount.minor
              : found.roomFor(t),
        );
      }

      lines = others;
    }

    // The first balance after the day has it for sure.
    for (final (t, homes) in lines) {
      if (homes.lastOrNull case final last?
          when _hasDayOf(state, last, state.purchaseOf(t).made)) {
        unknown[last]?.add(t, t.amount.minor);
      }
    }

    for (final (t, of) in linesOfDay..sort(inOrder)) {
      if (of.roomFor(t) != t.amount.minor) continue;

      explaining.add(t);
      of.add(t, t.amount.minor);
    }

    return (unknown: [...unknown.values], lines: explaining);
  }

  /// Whether [t] is in [snapshot], and not only on the same day.
  static bool hasSurely(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction t,
  ) =>
      BalanceCalculator.isIncluded(state, snapshot, t) &&
      _isSure(state, snapshot, state.purchaseOf(t).made);

  /// Whether [snapshot], which has [made] in it, has it for sure.
  static bool _isSure(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction made,
  ) => made.occurredAt != null || _hasDayOf(state, snapshot, made);

  /// Whether the whole day of [made] is before [snapshot].
  static bool _hasDayOf(
    UserState state,
    BalanceSnapshot snapshot,
    Transaction made,
  ) => switch (snapshot.moment.date) {
    final date? => date.compareTo(made.occurredOn) >= 0,
    null =>
      snapshot.moment.compareTo(
            SnapshotMoment(state.endOf(made.occurredOn), 0),
          ) >=
          0,
  };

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

    if (!snapshot.unseen.containsKey(record.id)) return true;

    final instead = snapshot.unseen[record.id];
    if (instead == null || instead == record.id) return false;

    // It takes its place, unless the user has called them different.
    // One that is not in the state has its turn later.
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

  /// The balances that did not know [t] although they had it: the earliest one
  /// with [t] in it, of equal moments the one recorded first. That one is the base
  /// of all later ones. One with only a date can be after a balance of its day, so
  /// it has all of those and the first one after the day. Empty when it was known.
  /// Not one that was not compared: the difference is of a later one.
  static List<BalanceSnapshot> _homes(UserState state, Transaction t) {
    final purchase = state.purchaseOf(t);
    final made = purchase.made;
    final days = [for (final record in purchase.records) record.occurredOn]
      ..sort();
    final homes = <BalanceSnapshot>[];
    final start = state.timeZone.startOf(days.first);
    final earliest = [
      start,
      for (final record in purchase.records) ?record.occurredAt,
    ].reduce((a, b) => a.isBefore(b) ? a : b);

    for (final snapshot in state.snapshotsOf(
      t.accountId,
      // Earlier ones do not have it, whatever the time zone of a balance was.
      from: start.subtract(const Duration(days: 2)),
    )) {
      // What rules most of them out: only one with a date can be of another time
      // zone.
      if (snapshot.moment.date == null &&
          snapshot.moment.at.isBefore(earliest) &&
          !purchase.has(snapshot.transactionId)) {
        continue;
      }

      if (!BalanceCalculator.isIncluded(state, snapshot, t) ||
          state.notCompared.contains(snapshot.id)) {
        continue;
      }

      if (_isKnown(state, snapshot, t)) break;

      homes.add(snapshot);
      if (_isSure(state, snapshot, made)) break;
    }

    return homes;
  }

  /// The unknown one that the user has decided about when it can be [late], which
  /// is not in [state] yet: it has the same amount, or is a transfer, whose amount
  /// does not change.
  static Transaction? decidedArrival(UserState state, Transaction late) {
    late final homes = {for (final home in _homes(state, late)) home.id};

    return state
        .unknownOf(late.accountId)
        .where(
          (t) =>
              !t.isDeleted &&
              t.amount.minor != 0 &&
              t.amount.isNegative == late.amount.isNegative &&
              (t.transferId != null || t.amount == late.amount) &&
              state.purchaseOf(t).others.isEmpty &&
              !state.isDismissed(t.id, late.id) &&
              homes.contains(t.discrepancyOf) &&
              !state.waitingUnknown.contains(t.id),
        )
        .firstOrNull;
  }
}

/// The unknown transactions of [snapshot] and what is late for it.
class _Unknown {
  _Unknown(
    this._state,
    this.snapshot,
    this._transactions,
    this._merged,
    this._threshold,
  ) {
    _transactions.sort((a, b) => a.recordedRev.compareTo(b.recordedRev));
  }

  final UserState _state;
  final BalanceSnapshot snapshot;

  /// The first one is the difference.
  final List<Transaction> _transactions;

  /// The ids of those that others are merged into.
  final Set<String> _merged;
  final int? _threshold;

  late final _late = _Explained(_state, snapshot);
  late final _ofSameSign = _Explained(_state, snapshot);

  /// What the user has called different from an unknown one.
  final _apart = <Transaction, int>{};
  ({Map<Transaction, int> left, int rest})? _resolved;

  int get _whole => _transactions.first.difference.minor;

  void add(Transaction late, int minor) {
    _late.add(late, minor);
    _ofSameSign.add(late, minor.sign == _whole.sign ? minor : 0);

    for (final t in _transactions) {
      if (_isApart(t, late)) _apart[t] = (_apart[t] ?? 0) + minor;
    }

    _resolved = null;
  }

  /// Whether something in it waits for the user.
  bool get isWaiting =>
      _resolve().rest != 0 ||
      _resolve().left.entries.any(
        (entry) => entry.value != 0 && !_isDecided(entry.key),
      );

  /// Whether [late] is exactly what is left of an unknown one.
  bool has(Transaction late) =>
      _partsFor(late).any((minor) => minor == late.amount.minor);

  /// How much of [late] can be in it.
  int roomFor(Transaction late) => DiscrepancyResolver._within(
    _partsFor(late).fold(0, (sum, minor) => sum + minor),
    late.amount.minor,
  );

  /// With what is not recorded as an unknown one yet.
  Iterable<int> _partsFor(Transaction late) => [
    for (final MapEntry(key: t, value: minor) in _resolve().left.entries)
      if (_canChange(t) && !_isApart(t, late)) minor,
    _resolve().rest,
  ].where((minor) => minor.sign == late.amount.minor.sign);

  Resolved get resolved {
    final (:left, :rest) = _resolve();
    final first = _transactions.first;
    Money money(int minor) => Money(minor, first.amount.currency);

    return (
      snapshot: snapshot,
      first: first,
      unknown: left.map((t, minor) => MapEntry(t, money(minor))),
      rest: money(rest),
    );
  }

  ({Map<Transaction, int> left, int rest}) _resolve() =>
      _resolved ??= _compute();

  ({Map<Transaction, int> left, int rest}) _compute() {
    final [first, ...others] = _transactions;
    final isExact = _transactions.any(_isDecided);
    final left = <Transaction, int>{
      for (final t in others)
        if (!_canChange(t)) t: t.amount.minor,
    };
    var rest = _whole - _late.sum - left.values.fold<int>(0, (a, b) => a + b);

    if (!_canChange(first)) {
      left[first] = first.amount.minor;
    } else {
      left[first] = DiscrepancyResolver._within(
        _whole,
        (_isDecided(first) ? rest : _whole - _ofSameSign.sum) +
            _apartFrom(first),
      );
    }

    rest = isExact ? rest - left[first]! : -_apartFrom(first);

    for (final t in others) {
      if (!_canChange(t) || !_isDecided(t)) continue;

      final part = DiscrepancyResolver._within(
        t.difference.minor,
        rest + _apartFrom(t),
      );
      left[t] = part;
      rest -= part;
    }

    if (_threshold == null || rest.abs() < _threshold) rest = 0;

    for (final t in others.where((t) => !_isDecided(t))) {
      left[t] = rest;
      rest = 0;
    }

    return (left: left, rest: rest);
  }

  int _apartFrom(Transaction t) => _apart[t] ?? 0;

  bool _isApart(Transaction t, Transaction late) =>
      _state.dismissedPairs.isNotEmpty &&
      _state
          .purchaseOf(late)
          .records
          .any((record) => _state.isDismissed(t.id, record.id));

  bool _isDecided(Transaction t) =>
      t.isDeleted ||
      _merged.contains(t.id) ||
      t.transferId != null ||
      t.assignment != null;

  bool _canChange(Transaction t) =>
      t.isDeleted || !_merged.contains(t.id) && _isLoose(_state, t);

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
}

/// What late transactions explain of the difference of a balance. One before it
/// that was not compared shows how much was missing by then: more than that is
/// not of this difference. It says nothing about what was recorded before it.
class _Explained {
  _Explained(this._state, BalanceSnapshot snapshot) {
    final earlier = [
      for (final other in _state.snapshotsOf(snapshot.accountId))
        if (other.moment.compareTo(snapshot.moment) < 0) other,
    ];
    final baseAt = earlier.lastIndexWhere(
      (other) => !_state.notCompared.contains(other.id),
    );

    for (final between in earlier.skip(baseAt + 1)) {
      _between.add(_Between(_state, earlier[baseAt], between));
    }
  }

  final UserState _state;
  final _between = <_Between>[];

  /// Of those that no balance in between says anything about.
  int _others = 0;

  void add(Transaction late, int minor) {
    _Between? first;

    for (final between in _between) {
      if (DiscrepancyResolver.hasSurely(_state, between.snapshot, late) &&
          !DiscrepancyResolver._isKnown(_state, between.snapshot, late)) {
        between.missing += late.amount.minor;
        first ??= between;
      }
    }

    if (first == null) {
      _others += minor;
    } else {
      first.late += minor;
    }
  }

  int get sum {
    var explained = _others;
    var missingBefore = 0;

    for (final _Between(:missing, :late) in _between) {
      explained += DiscrepancyResolver._within(missing - missingBefore, late);
      missingBefore = missing;
    }

    return explained;
  }
}

/// A balance that was not compared, after one that was.
class _Between {
  _Between(UserState state, BalanceSnapshot base, this.snapshot)
    : missing =
          _availableIn(state, snapshot) -
          _availableIn(state, base) -
          state
              .transactionsOf(snapshot.accountId)
              .where(
                (t) =>
                    DiscrepancyResolver.hasSurely(state, snapshot, t) &&
                    !BalanceCalculator.isIncluded(state, base, t) &&
                    // Taken off in what is available in it already.
                    !BalanceCalculator.isHoldAt(state, base, t),
              )
              .fold(0, (sum, t) => sum + t.amount.minor);

  final BalanceSnapshot snapshot;

  /// What was not known by then: without the late ones that it did not know.
  int missing;

  /// What those explain.
  int late = 0;

  static int _availableIn(UserState state, BalanceSnapshot snapshot) => state
      .transactionsOf(snapshot.accountId)
      .where((t) => BalanceCalculator.isHoldAt(state, snapshot, t))
      .fold(snapshot.amount.minor, (sum, t) => sum + t.amount.minor);
}
