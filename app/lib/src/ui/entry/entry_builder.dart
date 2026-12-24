import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../feed/feed_builder.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';

/// Gives an entry the feed and its account: the [chosen] one, by default that of
/// the last transaction, else the first everyday one.
class EntryBuilder extends StatelessWidget {
  const EntryBuilder({
    required this.data,
    required this.timeZone,
    required this.title,
    required this.chosen,
    required this.builder,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Of the screen, while there is no account.
  final String title;

  /// An id.
  final String? chosen;
  final Widget Function(BuildContext context, FeedData shown, Account account)
  builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.lastAccount,
    builder: (_, last) => FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final texts = AppLocalizations.of(context);
        final isRead = last.connectionState != ConnectionState.waiting;
        final accounts = shown?.accounts;

        if (shown == null || !isRead || accounts!.isEmpty) {
          return ScreenLayout(
            header: BackHeader(title: title),
            children: [
              AppCard(
                child: Text(
                  shown == null || !isRead
                      ? texts.devicesLoading
                      : texts.accountsNone,
                ),
              ),
            ],
          );
        }

        Account? find(bool Function(Account account) isIt) =>
            accounts.where(isIt).firstOrNull;

        return builder(
          context,
          shown,
          find((account) => account.id == chosen) ??
              find((account) => account.id == last.data) ??
              find((account) => account.type == AccountType.everyday) ??
              accounts.first,
        );
      },
    ),
  );
}

/// Opens the list of accounts.
class AccountField extends StatelessWidget {
  const AccountField({
    required this.accounts,
    required this.value,
    required this.onChanged,
    this.label,
    super.key,
  });

  final List<Account> accounts;
  final Account value;
  final ValueChanged<String> onChanged;

  /// "Account" by default.
  final String? label;

  Future<void> _handleTap(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final byId = {for (final account in accounts) account.id: account};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: label ?? texts.entryAccount,
          values: byId.keys.toList(),
          selected: value.id,
          labelOf: (id) => byId[id]!.name,
          noteOf: (_, id) => switch (byId[id]!.type) {
            AccountType.everyday => texts.accountEverydayNote,
            AccountType.savings => texts.accountSavingsNote,
          },
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) => LabeledField.choice(
    label: label ?? AppLocalizations.of(context).entryAccount,
    value: value.name,
    onTap: () => _handleTap(context),
  );
}
