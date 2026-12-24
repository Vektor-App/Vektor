import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zones.dart';
import '../app_scope.dart';
import '../choice_screen.dart';
import '../in_language.dart';
import '../labeled_field.dart';

/// Opens the list of time zones.
class TimeZoneField extends StatelessWidget {
  const TimeZoneField({
    required this.value,
    required this.onChanged,
    this.error,
    super.key,
  });

  /// An IANA name, null when nothing is chosen.
  final String? value;
  final ValueChanged<String> onChanged;
  final String? error;

  Future<void> _handleTap(BuildContext context) async {
    final chosen = await openInLanguage<String>(
      context,
      ChoiceScreen(
        title: AppLocalizations.of(context).timeZone,
        values: timeZones,
        selected: value,
        labelOf: timeZoneName,
      ),
    );

    if (chosen != null && context.mounted) onChanged(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final value = this.value;
    final isOfDevice =
        value != null && value == AppScope.of(context).deviceTimeZone;

    return LabeledField.choice(
      label: texts.timeZone,
      value: value == null ? texts.choose : timeZoneName(value),
      hint: isOfDevice ? texts.timeZoneOfDevice : null,
      error: error,
      onTap: () => _handleTap(context),
    );
  }
}

/// As it is shown: `America/New York`.
String timeZoneName(String value) => value.replaceAll('_', ' ');
