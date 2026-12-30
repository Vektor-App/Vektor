import 'package:material_ui/material_ui.dart' hide Chip;

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/user_data.dart';
import '../chip.dart';
import '../chip_field.dart';
import 'person_form_screen.dart';

/// Whom a debt is with: one of the [people] or somebody new.
class WhoField extends StatelessWidget {
  const WhoField({
    required this.data,
    required this.people,
    required this.value,
    required this.onChanged,
    this.error,
    super.key,
  });

  final UserData data;
  final List<Counterparty> people;

  /// The id. Null: not chosen yet.
  final String? value;
  final ValueChanged<Counterparty> onChanged;
  final String? error;

  Future<void> _handleNew(BuildContext context) async {
    final person = await Navigator.of(context).push(
      MaterialPageRoute<Counterparty>(
        builder: (_) => PersonFormScreen(data: data),
      ),
    );

    if (person != null && context.mounted) onChanged(person);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ChipField(
      label: texts.debtWho,
      error: error,
      chips: [
        for (final person in people)
          Chip(
            label: person.name,
            isSelected: person.id == value,
            onTap: () => onChanged(person),
          ),
        Chip(
          label: texts.debtSomeoneNew,
          isSelected: false,
          onTap: () => _handleNew(context),
        ),
      ],
    );
  }
}
