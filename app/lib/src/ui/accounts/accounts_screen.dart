import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/duplicate.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../entry.dart';
import '../history/history_screen.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'account_form_screen.dart';
import 'account_list.dart';
import 'archive_account_screen.dart';
import 'archived_accounts_screen.dart';
import 'delete_account_screen.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final titleStyle = Theme.of(context).textTheme.titleMedium!;
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));

    return StreamBuilder(
      stream: data.allAccounts,
      builder: (_, all) => StreamBuilder(
        stream: data.records,
        builder: (_, records) => AccountsBuilder(
          data: data,
          builder: (context, accounts, balances) {
            final archived =
                all.data?.where((account) => account.isArchived).length ?? 0;
            // Also a deleted one keeps its account from being deleted.
            final used = {
              for (final record in records.data ?? const <TransactionRecord>[])
                record.transaction.accountId,
            };

            return ScreenLayout(
              header: BackHeader(title: texts.accounts),
              actions: [
                MainButton(
                  label: texts.addAccount,
                  onPressed: () =>
                      open(AccountFormScreen(data: data, currency: currency)),
                ),
              ],
              children: [
                if (accounts == null)
                  AppCard(child: Text(texts.devicesLoading)),
                if (accounts?.isEmpty ?? false)
                  AppCard(child: Text(texts.accountsNone)),
                for (final (type, title) in [
                  (AccountType.everyday, texts.accountsEveryday),
                  (AccountType.savings, texts.accountsSavings),
                  (null, texts.secondCurrency),
                ])
                  if (accounts
                          ?.where(
                            (account) =>
                                type ==
                                (account.isPrimary ? account.type : null),
                          )
                          .toList()
                      case final accounts? when accounts.isNotEmpty)
                    AppCard(
                      hasRows: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpace.inline,
                        children: [
                          Semantics(
                            header: true,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppCard.rowPadding,
                              ),
                              child: WholeWords(
                                switch (balances[accounts.first.id]) {
                                  final balance? when type == null =>
                                    currencyLabel(
                                      title,
                                      balance.available.currency,
                                    ),
                                  _ => title,
                                },
                                style: titleStyle,
                              ),
                            ),
                          ),
                          for (final account in accounts)
                            Row(
                              children: [
                                Expanded(
                                  child: AccountLink(
                                    onTap: () => open(
                                      HistoryScreen(
                                        data: data,
                                        currency: currency,
                                        timeZone: timeZone,
                                        account: account,
                                      ),
                                    ),
                                    account: account,
                                    balance: balances[account.id]?.available,
                                  ),
                                ),
                                if (used.contains(account.id))
                                  IconButton(
                                    tooltip: texts.accountArchiveNamed(
                                      account.name,
                                    ),
                                    icon: const Icon(Icons.archive_outlined),
                                    onPressed: () => open(
                                      ArchiveAccountScreen(
                                        data: data,
                                        currency: currency,
                                        timeZone: timeZone,
                                        account: account,
                                      ),
                                    ),
                                  )
                                else
                                  IconButton(
                                    tooltip: texts.deleteAccountNamed(
                                      account.name,
                                    ),
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                    ),
                                    onPressed: () => open(
                                      DeleteAccountScreen(
                                        data: data,
                                        currency: currency,
                                        timeZone: timeZone,
                                        account: account,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                if (archived > 0)
                  AppCard(
                    hasRows: true,
                    child: Entry(
                      title: texts.archive,
                      text: texts.accountsCount(archived),
                      onTap: () => open(
                        ArchivedAccountsScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
