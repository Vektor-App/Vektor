import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../feed/feed_builder.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';

/// Gives an entry the feed and its account: the [chosen] one, else [ownId]. It is
/// never replaced with another one, also when it is gone.
class EntryBuilder extends StatelessWidget {
  const EntryBuilder({
    required this.data,
    required this.timeZone,
    required this.title,
    required this.chosen,
    required this.builder,
    this.ownId,
    super.key,
  }) : assert(chosen != null || ownId != null, 'There is an account');

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// Of the screen, while there is no account.
  final String title;

  /// As it was when it was chosen.
  final Account? chosen;

  /// The account of the transaction that is edited. It can stay, also in the
  /// archive.
  final String? ownId;

  /// With `isGone` the account was deleted or archived.
  final Widget Function(
    BuildContext context,
    FeedData shown,
    Account account, {
    required bool isGone,
  })
  builder;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    // A form stays when its account is hidden meanwhile (UC-24).
    stream: data.everyAccount,
    builder: (_, all) => FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) => _buildEntry(
        context,
        all.hasData ? shown : null,
        all.data ?? const [],
      ),
    ),
  );

  Widget _buildEntry(BuildContext context, FeedData? shown, List<Account> all) {
    final texts = AppLocalizations.of(context);
    final active = shown?.accounts ?? const [];
    final id = chosen?.id ?? ownId;
    final account =
        all.where((account) => account.id == id).firstOrNull ?? chosen;
    final isGone = id != ownId && active.every((account) => account.id != id);

    if (shown == null || account == null || isGone && active.isEmpty) {
      return ScreenLayout(
        header: BackHeader(title: title),
        children: [
          AppCard(
            child: Text(
              shown == null ? texts.devicesLoading : texts.accountsNone,
            ),
          ),
        ],
      );
    }

    return builder(context, shown, account, isGone: isGone);
  }
}

/// `savings, in the second currency`.
String accountNote(AppLocalizations texts, Account account) => [
  switch (account.type) {
    AccountType.everyday => texts.accountEverydayNote,
    AccountType.savings => texts.accountSavingsNote,
  },
  if (!account.isPrimary) texts.accountSecondNote,
].join(', ');

/// Why the account of an entry in [currency] cannot be used any more.
String accountGoneText(
  AppLocalizations texts,
  Settings? settings,
  Currency currency,
) => settings?.hides(currency) ?? false
    ? texts.moduleOff(texts.secondCurrency)
    : texts.entryAccountGone;

/// Opens the list of accounts.
class AccountField extends StatelessWidget {
  const AccountField({
    required this.accounts,
    required this.value,
    required this.onChanged,
    this.label,
    this.error,
    super.key,
  });

  final List<Account> accounts;

  /// Null: not chosen yet.
  final Account? value;
  final ValueChanged<Account> onChanged;

  /// "Account" by default.
  final String? label;
  final String? error;

  Future<void> _handleTap(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final byId = {for (final account in accounts) account.id: account};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: label ?? texts.entryAccount,
          values: byId.keys.toList(),
          selected: value?.id,
          labelOf: (id) => byId[id]!.name,
          noteOf: (_, id) => accountNote(texts, byId[id]!),
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(byId[chosen]!);
  }

  @override
  Widget build(BuildContext context) => LabeledField.choice(
    label: label ?? AppLocalizations.of(context).entryAccount,
    value: value?.name ?? AppLocalizations.of(context).choose,
    error: error,
    onTap: () => _handleTap(context),
  );
}
