import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../feed/feed_builder.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_effect.dart';
import 'transaction_summary.dart';

/// Asks before a transaction is deleted. Closes with true when it is.
class DeleteTransactionScreen extends StatelessWidget {
  const DeleteTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// One that can be corrected.
  final AccountTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final AccountTransaction(:id, :accountId, :minor, :occurredAt) =
        transaction;

    return FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) => CommandForm(
        data: data,
        command: (command) => DeleteTransaction(command, transactionId: id),
        header: (_) => BackHeader(title: texts.transactionDeleteTitle),
        label: texts.deleteAction,
        runningLabel: texts.deleteRunning,
        isDestructive: true,
        onDone: () => Navigator.of(context).pop(true),
        secondary: ({required mayBeApplied}) => TextButton(
          onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
          child: Text(texts.endDeviceKeep),
        ),
        builder: (_, _) => [
          if (shown != null) ...[
            TransactionSummary(
              transaction: transaction,
              accountName:
                  shown.accounts
                      .where((account) => account.id == accountId)
                      .firstOrNull
                      ?.name ??
                  texts.transactionNoAccount,
              currency: currency,
              now: shown.now,
              timeZone: timeZone,
            ),
            BalanceEffect(
              shown: shown,
              timeZone: timeZone,
              was: (
                accountId: accountId,
                amount: Money(minor, currency),
                at: occurredAt!,
              ),
              becomes: null,
            ),
            if (isInClosedPeriod(shown.feed, transaction.occurredOn))
              const ClosedPeriodNote(),
          ],
          WarningBlock(tone: Tone.warn, title: texts.transactionDeleteText),
        ],
      ),
    );
  }
}
