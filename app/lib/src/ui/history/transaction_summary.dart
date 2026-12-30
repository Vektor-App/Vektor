import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../feed/can_spend.dart';
import '../money_text.dart';
import '../sun_block.dart';
import 'transaction_text.dart';

/// Which transaction the screen is about.
class TransactionSummary extends StatelessWidget {
  const TransactionSummary({
    required this.transaction,
    required this.accountName,
    required this.currency,
    required this.now,
    required this.timeZone,
    this.otherAccount,
    this.purpose,
    this.showsCode = false,
    super.key,
  });

  final AccountTransaction transaction;
  final String accountName;

  /// Of the other side of a transfer.
  final String? otherAccount;

  /// Of its transfer.
  final Assignment? purpose;

  /// Of the account.
  final Currency currency;

  /// Of the [currency], see `Settings.showsCode`.
  final bool showsCode;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;
        final account = showsCode
            ? currencyLabel(accountName, currency)
            : accountName;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                transactionName(
                  AppLocalizations.of(context),
                  transaction,
                  otherAccount: otherAccount,
                  purpose: purpose,
                ),
                style: textTheme.bodyLarge,
              ),
              MainNumber(
                amount: Money(transaction.minor, currency),
                style: textTheme.displayMedium,
              ),
              Text(
                '$account\n'
                '${transactionMomentText(context, transaction, now, timeZone)}',
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}
