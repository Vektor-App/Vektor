import 'package:vektor_core/vektor_core.dart';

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
