import 'package:vektor_core/vektor_core.dart';

import 'account_transaction.dart';

/// A row of `review_items`: [laterId] may be the same as [firstId], which counts.
typedef DuplicateItem = ({
  String id,
  bool isWaiting,
  String laterId,
  String firstId,

  /// What the user has said about the later one when it was entered.
  Assignment? purpose,
});

/// Throws an [Exception] if the row cannot be read, also for an item of another
/// kind.
DuplicateItem readDuplicate(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'kind': 'duplicate',
    'status': final String status,
    'transaction_id': final String laterId,
    'other_transaction_id': final String firstId,
  } =>
    (
      id: id,
      isWaiting: status == 'waiting',
      laterId: laterId,
      firstId: firstId,
      purpose: switch (json['purpose']) {
        {'assignment': final assignment?} => Assignment.fromJson(assignment),
        _ => null,
      },
    ),
  _ => throw const FormatException('Not a possible duplicate'),
};

/// A row of `transactions` with what it says itself, also when it does not count
/// on its own.
class TransactionRecord {
  const TransactionRecord._({
    required this.row,
    required this.ownMinor,
    required this.isOwnPosted,
    required this.deviceId,
    required this.holdKeptAt,
    required this.snapshotId,
    required this.recordedRev,
  });

  /// Throws an [Exception] if the row cannot be read.
  factory TransactionRecord.fromJson(Map<String, Object?> json) {
    final row = readTransaction(json);

    return TransactionRecord._(
      row: row,
      ownMinor: json['own_amount'] as int? ?? row.transaction.minor,
      isOwnPosted: (json['own_status'] ?? json['status']) == 'posted',
      deviceId: json['device_id'] as String?,
      holdKeptAt: switch (json['hold_kept_at']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      snapshotId: json['discrepancy_of_snapshot'] as String?,
      recordedRev: json['recorded_rev'] as int?,
    );
  }

  final TransactionRow row;

  /// Before others were merged into it.
  final int ownMinor;
  final bool isOwnPosted;

  /// Of the phone that has caught it.
  final String? deviceId;

  /// When the user has said that the hold stays.
  final DateTime? holdKeptAt;

  /// Of the balance that it is a difference of.
  final String? snapshotId;

  /// Higher than that of one that was recorded before it.
  final int? recordedRev;

  AccountTransaction get transaction => row.transaction;

  String get id => transaction.id;

  bool get isUnknown => transaction.kind == TransactionKind.discrepancy;

  bool get _isPosting =>
      isOwnPosted && transaction.source != BalanceSource.manual;
}

/// A possible duplicate with both of its records.
typedef DuplicatePair = ({
  DuplicateItem item,
  TransactionRecord first,
  TransactionRecord later,
});

/// Those with two records, the last one first.
List<DuplicatePair> pairsOf(
  List<DuplicateItem> items,
  List<TransactionRecord> records,
) {
  final byId = {
    for (final record in records)
      if (!record.row.isGone) record.id: record,
  };

  return [
    for (final item in items)
      if ((byId[item.firstId], byId[item.laterId]) case (
        final first?,
        final later?,
      ))
        (item: item, first: first, later: later),
  ]..sort((a, b) {
    final byDay = b.later.transaction.occurredOn.compareTo(
      a.later.transaction.occurredOn,
    );

    return byDay == 0 ? b.item.id.compareTo(a.item.id) : byDay;
  });
}

/// Why the two may be the same (UC-18).
enum DuplicateReason { hold, unknown, phones, statements, sources }

DuplicateReason reasonOf(DuplicatePair pair) {
  final (item: _, :first, :later) = pair;
  final (a, b) = (first.transaction, later.transaction);
  bool isSettled(AccountTransaction hold, AccountTransaction posting) =>
      hold.isHold && !posting.isHold && posting.source != BalanceSource.manual;

  if (first.isUnknown) return DuplicateReason.unknown;
  if (isSettled(a, b) || isSettled(b, a)) return DuplicateReason.hold;

  return switch ((a.source, b.source)) {
    (BalanceSource.notification, BalanceSource.notification) =>
      DuplicateReason.phones,
    (BalanceSource.statement, BalanceSource.statement) =>
      DuplicateReason.statements,
    _ => DuplicateReason.sources,
  };
}

/// The amount after `ResolveDuplicate(merge)`, by the rule of the server
/// (`Purchase.amount`): a statement knows it best, then a posting, a
/// notification and the user. [all] are the records of every transaction.
int minorAfterMerge(DuplicatePair pair, List<TransactionRecord> all) {
  final (item: _, :first, :later) = pair;
  final others = [
    for (final id in [first.id, later.id])
      for (final record in all)
        if (record.row.mergedInto == id && !record.row.isGone) record,
    later,
  ];
  if (first.isUnknown) return others.first.ownMinor;

  final records = [first, ...others];
  TransactionRecord? from(BalanceSource source) => records
      .where((record) => record.transaction.source == source)
      .firstOrNull;
  final postings = records.where((record) => record._isPosting).toList()
    ..sort(
      (a, b) => a.transaction.occurredOn.compareTo(b.transaction.occurredOn),
    );

  return (from(BalanceSource.statement) ??
          postings.firstOrNull ??
          from(BalanceSource.notification) ??
          first)
      .ownMinor;
}

/// The difference of the same balance that the user has sorted already, when
/// [transaction] is what is left of it with the other sign ("Account balance",
/// item 7).
AccountTransaction? sortedBefore(
  AccountTransaction transaction,
  List<TransactionRecord> records,
) {
  final snapshotId = records
      .where((record) => record.id == transaction.id)
      .firstOrNull
      ?.snapshotId;
  if (snapshotId == null) return null;

  return records
      .where(
        (record) =>
            record.snapshotId == snapshotId &&
            !record.row.isGone &&
            !record.transaction.isWaiting &&
            record.transaction.minor.sign == -transaction.minor.sign,
      )
      .firstOrNull
      ?.transaction;
}

/// What was recorded after the balance of [sorted] and was in it: the reason of
/// what is left with the other sign, see [sortedBefore]. Null when it is not
/// the only one.
AccountTransaction? lateFor(
  AccountTransaction sorted,
  List<AccountTransaction> counted,
  List<TransactionRecord> records,
) {
  final revs = {for (final record in records) record.id: record.recordedRev};
  final (at, rev) = (sorted.occurredAt, revs[sorted.id]);
  if (at == null || rev == null) return null;

  final late = [
    for (final transaction in counted)
      if (transaction.accountId == sorted.accountId &&
          transaction.kind != TransactionKind.discrepancy &&
          transaction.minor.sign == sorted.minor.sign &&
          (revs[transaction.id] ?? 0) > rev &&
          switch (transaction.occurredAt) {
            null => transaction.occurredOn.compareTo(sorted.occurredOn) <= 0,
            final made => !made.isAfter(at),
          })
        transaction,
  ];

  return late.length == 1 ? late.single : null;
}

/// The holds that the bank has not posted for a long time (UC-18), the oldest
/// first. One of a possible duplicate that waits is asked about there.
List<AccountTransaction> staleHoldsOf(
  List<TransactionRecord> records,
  List<AccountTransaction> counted,
  List<DuplicateItem> duplicates, {
  required String accountId,
  required LocalDate today,
}) {
  final keptAt = {for (final record in records) record.id: record.holdKeptAt};
  final undecided = {
    for (final item in duplicates)
      if (item.isWaiting) item.firstId,
  };

  return [
    for (final transaction in counted.reversed)
      if (transaction.accountId == accountId &&
          transaction.isHold &&
          !undecided.contains(transaction.id) &&
          isStaleHold(
            madeOn: transaction.occurredOn,
            today: today,
            keptAt: keptAt[transaction.id],
          ))
        transaction,
  ];
}
