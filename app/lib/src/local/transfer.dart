import 'package:vektor_core/vektor_core.dart';

import 'account_transaction.dart';

/// A row of `transfers` in the replica: money that stays with the user.
typedef Transfer = ({
  /// The ids of the transactions. At least one of them is known.
  String? debitId,
  String? creditId,

  /// Of the side that is not known.
  String? otherAccountId,

  /// Null while it waits for the user.
  Assignment? assignment,

  /// A rule has set it aside.
  bool isByRule,
});

/// The one that the [transaction] is a side of.
Transfer? transferOf(
  List<Transfer> transfers,
  AccountTransaction transaction,
) => transfers
    .where(
      (transfer) =>
          transfer.debitId == transaction.id ||
          transfer.creditId == transaction.id,
    )
    .firstOrNull;

/// Only the credit is known, so it can be money from outside.
bool isAlone(Transfer transfer) =>
    transfer.debitId == null && transfer.creditId != null;

/// Where the money of [transfer] is from. Null: the user has not said it.
MoneyOrigin? originOf(Transfer transfer) => switch (transfer.assignment) {
  ToSavings(:final from?) => from,
  _ => transfer.isByRule ? MoneyOrigin.own : null,
};

/// The money was taken from a savings pot or from the cushion.
bool isTaken(Assignment? assignment) =>
    assignment is FromGoal || assignment is FromCushion;

/// Throws an [Exception] if the row cannot be read.
Transfer readTransfer(Map<String, Object?> json) => switch (json) {
  {
    'debit_tx': final String? debitId,
    'credit_tx': final String? creditId,
    'other_account': final String? otherAccountId,
    'assignment': final assignment,
    'by_rule': final bool isByRule,
  } =>
    (
      debitId: debitId,
      creditId: creditId,
      otherAccountId: otherAccountId,
      assignment: assignment == null ? null : Assignment.fromJson(assignment),
      isByRule: isByRule,
    ),
  _ => throw const FormatException('Not a transfer'),
};
