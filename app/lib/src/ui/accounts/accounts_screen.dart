import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'account_form_screen.dart';
import 'account_list.dart';
import 'delete_account_screen.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({required this.data, required this.currency, super.key});

  final UserData data;

  /// The primary one.
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final titleStyle = Theme.of(context).textTheme.titleMedium!;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    return AccountsBuilder(
      data: data,
      builder: (context, accounts, balances) => ScreenLayout(
        header: BackHeader(title: texts.accounts),
        actions: [
          MainButton(
            label: texts.addAccount,
            onPressed: () =>
                open(AccountFormScreen(data: data, currency: currency)),
          ),
        ],
        children: [
          if (accounts == null) AppCard(child: Text(texts.devicesLoading)),
          if (accounts?.isEmpty ?? false)
            AppCard(child: Text(texts.accountsNone)),
          for (final (type, title) in [
            (AccountType.everyday, texts.accountsEveryday),
            (AccountType.savings, texts.accountsSavings),
          ])
            if (accounts?.where((account) => account.type == type).toList()
                case final accounts? when accounts.isNotEmpty)
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.inline,
                  children: [
                    Semantics(
                      header: true,
                      child: WholeWords(title, style: titleStyle),
                    ),
                    for (final account in accounts)
                      AccountRow(
                        account: account,
                        balance: balances[account.id]?.available,
                        trailing: IconButton(
                          tooltip: texts.deleteAccountNamed(account.name),
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () => open(
                            DeleteAccountScreen(data: data, account: account),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
