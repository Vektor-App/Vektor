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
/// the last transaction, else the first everyday one. An account that was shown
/// is never replaced with another one, also when it is gone.
class EntryBuilder extends StatefulWidget {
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

  /// With `isGone` the account was deleted or archived.
  final Widget Function(
    BuildContext context,
    FeedData shown,
    Account account, {
    required bool isGone,
  })
  builder;

  @override
  State<EntryBuilder> createState() => _EntryBuilderState();
}

class _EntryBuilderState extends State<EntryBuilder> {
  /// The last account that was given to the builder.
  Account? _shown;

  @override
  Widget build(BuildContext context) {
    final EntryBuilder(:data, :timeZone) = widget;

    return StreamBuilder(
      stream: data.lastAccount,
      builder: (_, last) => StreamBuilder(
        stream: data.allAccounts,
        builder: (_, all) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final isRead =
                last.connectionState != ConnectionState.waiting && all.hasData;

            return _buildEntry(
              context,
              isRead ? shown : null,
              all.data ?? const [],
              last.data,
            );
          },
        ),
      ),
    );
  }

  Widget _buildEntry(
    BuildContext context,
    FeedData? shown,
    List<Account> all,
    String? last,
  ) {
    final texts = AppLocalizations.of(context);
    final account = shown == null ? null : _find(shown.accounts, all, last);

    if (shown == null || account == null) {
      return ScreenLayout(
        header: BackHeader(title: widget.title),
        children: [
          AppCard(
            child: Text(
              shown == null ? texts.devicesLoading : texts.accountsNone,
            ),
          ),
        ],
      );
    }

    _shown = account;

    return widget.builder(
      context,
      shown,
      account,
      isGone: shown.accounts.every((other) => other.id != account.id),
    );
  }

  Account? _find(List<Account> active, List<Account> all, String? last) {
    final id = widget.chosen ?? _shown?.id;
    if (id != null) {
      final account = all.where((account) => account.id == id).firstOrNull;
      if (account != null) return account;
      // Deleted.
      if (_shown?.id == id) return _shown;
    }

    return active.where((account) => account.id == last).firstOrNull ??
        active
            .where((account) => account.type == AccountType.everyday)
            .firstOrNull ??
        active.firstOrNull;
  }
}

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
  final Account value;
  final ValueChanged<String> onChanged;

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
    error: error,
    onTap: () => _handleTap(context),
  );
}
