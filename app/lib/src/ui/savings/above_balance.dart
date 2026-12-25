import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../entry/balance_screen.dart';
import '../money_text.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_text.dart';

/// More is set aside than there is on the account (UC-6.3).
class AboveBalanceBlock extends StatelessWidget {
  const AboveBalanceBlock({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.warning,
    required this.accounts,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final SetAsideMoreThanBalance warning;
  final List<Account> accounts;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final account = accounts
        .where((account) => account.id == warning.accountId)
        .firstOrNull;

    return WarningBlock(
      tone: Tone.warn,
      title: texts.feedAboveBalance(moneyText(context, warning.amount)),
      text: texts.feedAboveBalanceText(
        accountName(texts, accounts, warning.accountId),
      ),
      actions: [
        if (account != null)
          TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BalanceScreen(
                  data: data,
                  currency: currency,
                  timeZone: timeZone,
                  account: account,
                ),
              ),
            ),
            child: Text(texts.balanceTitle),
          ),
      ],
    );
  }
}
