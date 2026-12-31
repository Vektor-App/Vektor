import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../pill.dart';
import '../review/review_card.dart';
import '../theme.dart';
import '../tone.dart';
import '../whole_words.dart';
import 'transaction_text.dart';

/// What one record of a transaction says: where it is from, how much, when and
/// on which account.
class RecordSummary extends StatelessWidget {
  const RecordSummary({
    required this.transaction,
    required this.amount,
    required this.what,
    required this.isHold,
    required this.accounts,
    required this.now,
    required this.timeZone,
    this.isCounted,
    super.key,
  });

  final AccountTransaction transaction;
  final Money amount;

  /// What it was for. Null: nobody has said it.
  final String? what;
  final bool isHold;
  final List<Account> accounts;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  /// Null: that goes without saying.
  final bool? isCounted;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final account = accounts
        .where((account) => account.id == transaction.accountId)
        .firstOrNull;
    final note = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return MergeSemantics(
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
                  transactionName(texts, transaction),
                  style: textTheme.bodyLarge!,
                ),
                Text(
                  '${accountNameIn(texts, account, amount.currency)} · '
                  '${transactionMomentText(context, transaction, now, timeZone)}',
                  style: note,
                ),
                Text(
                  [sourceText(texts, transaction.source), ?what].join(', '),
                  style: note,
                ),
                Wrap(
                  spacing: AppSpace.inline,
                  children: [
                    if (isCounted case final isCounted?)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Pill(
                          label: isCounted
                              ? texts.duplicateCounted
                              : texts.duplicateNotCounted,
                          tone: isCounted ? Tone.ok : Tone.info,
                        ),
                      ),
                    if (isHold)
                      Pill(label: texts.transactionHold, tone: Tone.warn),
                  ],
                ),
              ],
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                signedText(context, amount),
                style: textTheme.titleLarge,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the later record of a possible duplicate was for. [purpose] was said when
/// it was entered; of what the bank has sent nobody has said anything.
String? laterPurposeText(
  AppLocalizations texts,
  AccountTransaction later,
  Assignment? purpose,
) => purpose == null && later.source != BalanceSource.manual
    ? null
    : transactionKindText(texts, later, purpose: purpose);
