import 'dart:collection';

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

  /// The line of another statement that the bank has corrected with [t], or the
  /// other way round: they have the same id and different amounts. An id that
  /// comes twice in a statement is no id. Money that comes back is not a
  /// correction, nor is one of other days: the id can be only the number of the
  /// line.
  static Transaction? corrected(
    UserState state,
    Transaction t, {
    List<Transaction>? among,
  }) => _nearest(
    state,
    t,
    among,
    (own, other) =>
        own.externalId != null &&
        own.externalId == other.externalId &&
        _isCorrected(own, other),
  );

  static bool _isCorrected(Transaction a, Transaction b) =>
      isNear(a.occurredOn, b.occurredOn) &&
      a.amount != b.amount &&
      a.amount.isNegative == b.amount.isNegative;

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

/// [DuplicateMatcher] for the lines of one import, which can have thousands of
/// equal ones: finds the best without a look at all of them. A transaction can
/// be the same as only one line of it.
class LineMatcher {
  LineMatcher(this._state, String accountId, String importId) {
    for (final first in _state.transactionsOf(accountId)) {
      final records = _recordsOf(first);
      if (records.any((record) => record.importId == importId)) continue;

      for (final record in records) {
        for (final sorted in _of(record)) {
          (sorted[_dayOf(record)] ??= SplayTreeMap(_compare))[_keyOf(record)] =
              (record: record, first: first);
        }

        if (record.externalId case final id?) {
          (_byBankId[id] ??= {})[record.id] = (record: record, first: first);
        }
      }
    }
  }

  final UserState _state;

  /// The records by their day, then by the amount and the id.
  final _Sorted _manual = {};
  final _Sorted _lines = {};
  final _Sorted _notified = {};
  final _Sorted _holds = {};

  /// The lines with an id of the bank, by it.
  final Map<String, Map<String, _Record>> _byBankId = {};

  /// See [DuplicateMatcher.corrected].
  Transaction? corrected(Transaction line) => _best(line, [
    ...?_byBankId[line.externalId]?.values.where(
      (each) => DuplicateMatcher._isCorrected(each.record, line),
    ),
  ]);

  /// See [DuplicateMatcher.holdFor].
  Transaction? holdFor(Transaction line) =>
      _best(line, [_near(_holds, line, isExact: false)]);

  /// See [DuplicateMatcher.candidate].
  Transaction? candidate(Transaction line) => _best(line, [
    _near(_manual, line, isExact: true),
    _near(_notified, line, isExact: false),
    // Only of the same day, see [DuplicateMatcher._isReissued].
    _nearestIn(_lines[_dayOf(line)], line, isExact: true),
  ]);

  /// A line may be the same as [first] now: no other one is.
  void take(Transaction first) {
    for (final record in _recordsOf(first)) {
      for (final sorted in _of(record)) {
        sorted[_dayOf(record)]?.remove(_keyOf(record));
      }

      _byBankId[record.externalId]?.remove(record.id);
    }
  }

  List<Transaction> _recordsOf(Transaction first) {
    final purchase = _state.purchaseOf(first);

    return first.discrepancyOf == null ? purchase.records : purchase.others;
  }

  List<_Sorted> _of(Transaction record) => [
    switch (record.source) {
      BalanceSource.manual => _manual,
      BalanceSource.statement => _lines,
      BalanceSource.notification => _notified,
    },
    if (record.isHold) _holds,
  ];

  static _Record? _near(
    _Sorted sorted,
    Transaction line, {
    required bool isExact,
  }) {
    final day = _dayOf(line);

    return _nearest(line, [
      for (var i = day - matchingDays; i <= day + matchingDays; i++)
        ?_nearestIn(sorted[i], line, isExact: isExact),
    ]);
  }

  /// Of one day: with the next amount up or down, of equal ones the smallest id.
  static _Record? _nearestIn(
    SplayTreeMap<_Key, _Record>? sorted,
    Transaction line, {
    required bool isExact,
  }) {
    if (sorted == null) return null;

    final amount = line.amount;
    final below = sorted.lastKeyBefore((amount.minor, ''));

    return _nearest(line, [
      for (final key in [
        sorted.firstKeyAfter((amount.minor, '')),
        if (below != null) sorted.firstKeyAfter((below.$1, '')),
      ])
        if (sorted[key] case final found?
            when isExact
                ? found.record.amount == amount
                : isWithin(maxFxDifference, found.record.amount, amount))
          found,
    ]);
  }

  static Transaction? _best(Transaction line, List<_Record?> found) =>
      _nearest(line, found.nonNulls)?.first;

  static _Record? _nearest(Transaction line, Iterable<_Record> found) {
    final best = nearestTo(line, found.map((each) => each.record));

    return found.where((each) => each.record == best).firstOrNull;
  }

  static int _dayOf(Transaction t) => _epoch.daysUntil(t.occurredOn);

  static _Key _keyOf(Transaction t) => (t.amount.minor, t.id);

  static int _compare(_Key a, _Key b) {
    final byAmount = a.$1.compareTo(b.$1);

    return byAmount != 0 ? byAmount : a.$2.compareTo(b.$2);
  }

  static final _epoch = LocalDate(1970, 1, 1);
}

typedef _Key = (int, String);
typedef _Record = ({Transaction record, Transaction first});
typedef _Sorted = Map<int, SplayTreeMap<_Key, _Record>>;
