import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../labeled_field.dart';
import '../picker_scale.dart';

/// Opens the calendar from [first] on, by default without a limit. A day of
/// [taken] cannot be chosen.
Future<LocalDate?> pickDay(
  BuildContext context, {
  required LocalDate initial,
  required LocalDate today,
  LocalDate? first,
  List<LocalDate> taken = const [],
}) async {
  DateTime date(LocalDate day) => DateTime(day.year, day.month, day.day);

  final firstDate = first == null ? DateTime(2000) : date(first);
  var start = initial;
  if (first != null && start.compareTo(first) < 0) start = first;

  while (taken.contains(start)) {
    start = dayOf(DateTime(start.year, start.month, start.day + 1));
  }

  final day = await showDatePicker(
    context: context,
    initialDate: date(start),
    currentDate: date(today),
    firstDate: firstDate,
    lastDate: DateTime(today.year + 10, 12, 31),
    selectableDayPredicate: taken.isEmpty
        ? null
        : (day) => !taken.contains(dayOf(day)),
    builder: (_, child) => PickerScale(child: child!),
  );

  return day == null ? null : dayOf(day);
}

/// A day that is chosen in the calendar.
class DateField extends StatelessWidget {
  const DateField({
    required this.label,
    required this.value,
    required this.today,
    required this.onChanged,
    this.initial,
    this.first,
    this.empty,
    this.hint,
    this.error,
    super.key,
  });

  final String label;
  final LocalDate? value;

  /// Of the user.
  final LocalDate today;
  final ValueChanged<LocalDate> onChanged;

  /// Where the calendar opens without a [value], [today] by default.
  final LocalDate? initial;

  /// The first day that can be chosen.
  final LocalDate? first;

  /// Instead of a [value].
  final String? empty;
  final String? hint;
  final String? error;

  Future<void> _handleTap(BuildContext context) async {
    final day = await pickDay(
      context,
      initial: value ?? initial ?? today,
      today: today,
      first: first,
    );

    if (day != null && context.mounted) onChanged(day);
  }

  @override
  Widget build(BuildContext context) => LabeledField.choice(
    label: label,
    value: switch (value) {
      null => empty ?? AppLocalizations.of(context).choose,
      final day => dayText(context, day, today: today),
    },
    hint: hint,
    error: error,
    onTap: () => _handleTap(context),
  );
}
