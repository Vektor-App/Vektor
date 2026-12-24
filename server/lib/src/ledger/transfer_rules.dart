import 'package:vektor_core/vektor_core.dart';

import '../engine/user_state.dart';

/// "A transfer of [amount] to an account goes to [target]" (UC-6.5).
class TransferRule {
  const TransferRule({
    required this.toAccountId,
    this.fromAccountId,
    required this.amount,
    required this.target,
  });

  final String toAccountId;

  /// Null for a transfer from any account.
  final String? fromAccountId;
  final Money amount;
  final SavingsTarget target;
}

abstract final class TransferRules {
  /// The rule for a transfer with the sides that are known: one that names the
  /// source goes first, then the first of [rules]. A debit alone fits only a
  /// rule with its account, and none when they lead to several accounts.
  static TransferRule? match(
    List<TransferRule> rules, {
    Transaction? debit,
    Transaction? credit,
  }) {
    final matching = rules.where(
      (rule) =>
          (credit == null
              ? rule.fromAccountId != null
              : credit.accountId == rule.toAccountId &&
                    credit.amount == rule.amount) &&
          (rule.fromAccountId == null ||
              rule.fromAccountId == debit?.accountId) &&
          (debit == null ||
              Money(0, rule.amount.currency) - rule.amount == debit.amount),
    );

    if (credit == null &&
        matching.map((rule) => rule.toAccountId).toSet().length > 1) {
      return null;
    }

    return matching.where((rule) => rule.fromAccountId != null).firstOrNull ??
        matching.firstOrNull;
  }
}
