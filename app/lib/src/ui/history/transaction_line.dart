import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../app_card.dart';
import '../control.dart';
import '../money_text.dart';
import '../pill.dart';
import '../theme.dart';
import '../tone.dart';
import '../whole_words.dart';
import 'transaction_text.dart';

/// A transaction in the list of its day.
class TransactionLine extends StatelessWidget {
  const TransactionLine({
    required this.transaction,
    required this.currency,
    required this.timeZone,
    required this.onTap,
    this.otherAccount,
    this.purpose,
    this.debt,
    super.key,
  });

  final AccountTransaction transaction;

  /// Of the other side of a transfer.
  final String? otherAccount;

  /// Of its transfer.
  final Assignment? purpose;

  /// `You lent: Robin` or `Shared expense: Sam`, when it is for that.
  final String? debt;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final amount = Money(transaction.minor, currency);
    final isIncome = amount.minor > 0;
    final note = [
      ?debt ??
          transactionKindText(
            texts,
            transaction,
            purpose: purpose,
            isAlone: otherAccount == null,
          ),
      ?transactionTimeText(context, transaction, timeZone),
    ].join(', ');

    return Control(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppCard.rowPadding,
        vertical: 4,
      ),
      child: SizedBox(
        width: double.infinity,
        // With a long name or a large font the amount goes to the next line.
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpace.inline,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WholeWords(
                  transactionName(
                    texts,
                    transaction,
                    otherAccount: otherAccount,
                    purpose: purpose,
                  ),
                  style: textTheme.bodyLarge!,
                ),
                if (note.isNotEmpty)
                  Text(
                    note,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                if (transaction.isHold)
                  Pill(label: texts.transactionHold, tone: Tone.warn),
                if (transaction.isWaiting)
                  Pill(label: texts.transactionToReview, tone: Tone.info),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${isIncome ? '+' : ''}${moneyText(context, amount)}',
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isIncome ? AppColors.of(context).ok : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
