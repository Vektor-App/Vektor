import 'package:vektor_core/vektor_core.dart';

import 'user_state.dart';

/// What all records say about one transaction: the one that counts, with what is
/// merged into it and what may be the same.
class Purchase {
  Purchase(Transaction first, [this.others = const []]) : first = first.own;

  /// The one that counts, as it was recorded.
  final Transaction first;
  final List<Transaction> others;

  late final List<Transaction> records = [first, ...others];

  bool has(String? id) => records.any((record) => record.id == id);

  /// An entry by hand is not a word of the bank: a hold stays a hold with it.
  TransactionStatus get status =>
      _postings.isEmpty && records.any((record) => record.isCancelled)
      ? TransactionStatus.cancelled
      : _postings.isEmpty && records.any((record) => record.isHold)
      ? TransactionStatus.hold
      : first.isHold
      ? TransactionStatus.posted
      : first.status;

  /// A statement knows it best, then a posting, a hold and the user. An unknown
  /// transaction of a balance is only a difference.
  Money get amount => first.discrepancyOf != null && others.isNotEmpty
      ? others.first.amount
      : (_line ??
                _postings.firstOrNull ??
                records
                    .where(
                      (record) => record.source == BalanceSource.notification,
                    )
                    .firstOrNull ??
                first)
            .amount;

  /// The first line of a statement, or what the bank has corrected it to: of the
  /// lines with its id that of the last import.
  Transaction? get _line {
    final lines = records.where(
      (record) => record.source == BalanceSource.statement,
    );
    final id = lines.firstOrNull?.externalId;

    return id == null
        ? lines.firstOrNull
        : lines
              .where((line) => line.externalId == id)
              .reduce(
                (a, b) => (b.importRev ?? 0) > (a.importRev ?? 0) ? b : a,
              );
  }

  /// The record with the time when the money was spent: the bank knows it
  /// better than the user.
  late final Transaction made = _findMade();

  Transaction _findMade() {
    final notified =
        records
            .where(
              (record) =>
                  record.source == BalanceSource.notification &&
                  record.occurredAt != null,
            )
            .toList()
          ..sort((a, b) => a.occurredAt!.compareTo(b.occurredAt!));
    if (notified.isNotEmpty) return notified.first;

    bool isLine(Transaction record) =>
        record.source == BalanceSource.statement &&
        record.discrepancyOf == null;
    final line = records.where(isLine).firstOrNull;
    if (line?.occurredAt != null) return line!;

    // One with only a day: on that day the others know the time, and so does the
    // balance with an unknown one.
    return line == null
        ? first
        : records
                  .where(
                    (record) =>
                        !isLine(record) && record.occurredOn == line.occurredOn,
                  )
                  .firstOrNull ??
              (first.discrepancyOf == null ? line : first);
  }

  /// The posting of what was a hold: a posted balance has it only from here on.
  late final Transaction? posting = records.any((record) => record.isHold)
      ? _postings.firstOrNull
      : null;

  /// On one day first those with a time.
  late final List<Transaction> _postings =
      records
          .where(
            (record) =>
                record.source != BalanceSource.manual &&
                record.status == TransactionStatus.posted,
          )
          .toList()
        ..sort((a, b) {
          final byDay = a.occurredOn.compareTo(b.occurredOn);
          int hasNoTime(Transaction t) => t.occurredAt == null ? 1 : 0;

          return byDay != 0 ? byDay : hasNoTime(a) - hasNoTime(b);
        });
}
