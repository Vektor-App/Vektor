import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../history/transaction_text.dart';
import '../money_text.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Those of [transactions] that a payment can be marked as paid with.
List<AccountTransaction> payingOf(
  List<AccountTransaction> transactions,
  List<Account> accounts,
) {
  final primary = {
    for (final Account(:id, :isPrimary) in accounts)
      if (isPrimary) id,
  };

  return [
    for (final transaction in transactions)
      if (transaction.canPay && primary.contains(transaction.accountId))
        transaction,
  ];
}

/// Where the money went, else from which account, and when.
({String name, String note}) expenseText(
  BuildContext context,
  AccountTransaction transaction,
  List<Account> accounts, {
  required DateTime now,
  required String timeZone,
}) {
  final texts = AppLocalizations.of(context);
  final account = accounts
      .where((account) => account.id == transaction.accountId)
      .firstOrNull
      ?.name;
  final moment = transactionMomentText(context, transaction, now, timeZone);
  final name = transactionName(texts, transaction);

  return name == texts.entryExpense && account != null
      ? (name: texts.paymentExpenseOn(account), note: moment)
      : (
          name: name,
          note: '${account ?? texts.transactionNoAccount} · $moment',
        );
}

/// A transaction that pays a payment.
class PaymentExpense extends StatelessWidget {
  const PaymentExpense({
    required this.transaction,
    required this.accounts,
    required this.currency,
    required this.now,
    required this.timeZone,
    this.looksRight = false,
    super.key,
  });

  final AccountTransaction transaction;
  final List<Account> accounts;

  /// Of the account.
  final Currency currency;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  /// The server has found it.
  final bool looksRight;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final (:name, :note) = expenseText(
      context,
      transaction,
      accounts,
      now: now,
      timeZone: timeZone,
    );

    return MergeSemantics(
      child: SizedBox(
        width: double.infinity,
        // With a long name or a large font the amount goes to the next line.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.inline,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(name, style: textTheme.bodyLarge!),
                Text(
                  looksRight ? '$note · ${texts.paymentLooksRight}' : note,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                moneyText(context, Money(transaction.minor, currency)),
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
