import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../choice_screen.dart';
import '../labeled_field.dart';

/// An account whose balance changes, or none.
class AccountChoice extends StatelessWidget {
  const AccountChoice({
    required this.label,
    required this.accounts,
    required this.value,
    required this.error,
    required this.onChanged,
    this.noneNote,
    super.key,
  });

  static const _none = '';

  final String label;
  final List<Account> accounts;

  /// Null: none.
  final Account? value;
  final String? error;
  final ValueChanged<Account?> onChanged;

  /// What it means that there is none, if it is more than that no balance
  /// changes.
  final String? noneNote;

  Future<void> _handleTap(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final byId = {for (final account in accounts) account.id: account};
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: label,
          values: [...byId.keys, _none],
          selected: value?.id ?? _none,
          hasSearch: false,
          labelOf: (id) => byId[id]?.name ?? texts.debtNoAccount,
          noteOf: (_, id) => switch (byId[id]?.type) {
            AccountType.everyday => texts.accountEverydayNote,
            AccountType.savings => texts.accountSavingsNote,
            null => noneNote ?? texts.debtNoAccountNote,
          },
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(byId[chosen]);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: label,
      value: value?.name ?? texts.debtNoAccount,
      hint: value == null ? noneNote ?? texts.debtNoAccountNote : null,
      error: error,
      onTap: () => _handleTap(context),
    );
  }
}
