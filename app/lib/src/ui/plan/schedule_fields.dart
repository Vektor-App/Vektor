import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../choice_screen.dart';
import '../entry/entry_builder.dart';
import '../labeled_field.dart';
import '../theme.dart';

/// The day of the month and the account of the payouts (UC-3).
class ScheduleFields extends StatelessWidget {
  const ScheduleFields({
    required this.day,
    required this.account,
    required this.accounts,
    required this.onDay,
    required this.onAccount,
    super.key,
  });

  /// Null until it is chosen.
  final int? day;
  final Account account;
  final List<Account> accounts;
  final ValueChanged<int> onDay;

  /// Gets an id.
  final ValueChanged<String> onAccount;

  Future<void> _handleTap(BuildContext context) async {
    final texts = AppLocalizations.of(context);
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.payoutDay,
          values: [for (var day = 1; day <= 31; day++) '$day'],
          selected: '$day',
          labelOf: texts.payoutDayOf,
        ),
      ),
    );

    if (chosen != null && context.mounted) onDay(int.parse(chosen));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final day = this.day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        LabeledField.choice(
          label: texts.payoutDay,
          value: day == null ? texts.choose : texts.payoutDayOf('$day'),
          hint: day != null && day > 28 ? texts.payoutDayShort : null,
          onTap: () => _handleTap(context),
        ),
        AccountField(
          label: texts.payoutAccount,
          accounts: accounts,
          value: account,
          onChanged: (account) => onAccount(account.id),
        ),
      ],
    );
  }
}
