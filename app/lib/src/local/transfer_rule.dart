import 'package:vektor_core/vektor_core.dart';

/// A row of `transfer_rules` in the replica: a transfer of exactly [minor] is
/// set aside for [target] without questions (UC-6.5).
typedef TransferRule = ({
  String id,
  String toAccountId,

  /// Null: from any account.
  String? fromAccountId,

  /// In the primary currency.
  int minor,
  SavingsTarget target,
});

/// Throws an [Exception] if the row cannot be read.
TransferRule readTransferRule(Map<String, Object?> json) => switch (json) {
  {
    'id': final String id,
    'to_account': final String toAccountId,
    'from_account': final String? fromAccountId,
    'amount': final int minor,
    'target': final target,
  } =>
    (
      id: id,
      toAccountId: toAccountId,
      fromAccountId: fromAccountId,
      minor: minor,
      target: SavingsTarget.fromJson(target),
    ),
  _ => throw const FormatException('Not a transfer rule'),
};
