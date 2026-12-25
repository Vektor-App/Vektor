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
      : (records
                    .where((record) => record.source == BalanceSource.statement)
                    .firstOrNull ??
                _postings.firstOrNull ??
                records
                    .where(
                      (record) => record.source == BalanceSource.notification,
                    )
                    .firstOrNull ??
                first)
            .amount;

  /// The record with the time when the money was spent: the bank knows it
  /// better than the user.
  Transaction get made {
    final notified =
        records
            .where(
              (record) =>
                  record.source == BalanceSource.notification &&
                  record.occurredAt != null,
            )
            .toList()
          ..sort((a, b) => a.occurredAt!.compareTo(b.occurredAt!));
    final line = others
        .where((record) => record.source == BalanceSource.statement)
        .firstOrNull;

    return notified.firstOrNull ??
        // A line has only a day.
        (line != null && line.occurredOn != first.occurredOn ? line : first);
  }

  /// The posting of what was a hold: a posted balance has it only from here on.
  Transaction? get posting =>
      records.any((record) => record.isHold) ? _postings.firstOrNull : null;

  late final List<Transaction> _postings =
      records
          .where(
            (record) =>
                record.source != BalanceSource.manual &&
                record.status == TransactionStatus.posted,
          )
          .toList()
        ..sort((a, b) => a.occurredOn.compareTo(b.occurredOn));
}
