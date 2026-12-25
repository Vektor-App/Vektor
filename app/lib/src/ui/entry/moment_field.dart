import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../labeled_field.dart';
import '../picker_scale.dart';
import '../theme.dart';

/// The day and the time of a transaction. Opens the calendar, then the clock.
class MomentField extends StatelessWidget {
  const MomentField({
    required this.moment,
    required this.now,
    required this.timeZone,
    required this.isFuture,
    this.hint,
    this.error,
    required this.onChanged,
    super.key,
  });

  /// On the clocks of the user, like [now].
  final DateTime moment;
  final DateTime now;

  /// Of the user.
  final String timeZone;

  /// Only the past can be entered.
  final bool isFuture;
  final String? hint;

  /// Of a day in the past.
  final String? error;
  final ValueChanged<DateTime> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    final day = await showDatePicker(
      context: context,
      initialDate: DateTime(moment.year, moment.month, moment.day),
      currentDate: DateTime(now.year, now.month, now.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
      builder: (_, child) => PickerScale(child: child!),
    );
    if (day == null || !context.mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(moment),
      // On a narrow clock face the chosen hour covers the ones beside it.
      initialEntryMode: PickerScale.isNarrow(context)
          ? TimePickerEntryMode.input
          : TimePickerEntryMode.dial,
      builder: (context, child) => MediaQuery(
        // As every time in the app.
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: TimePickerTheme(
          // With the usual one its left edge is cut.
          data: TimePickerTheme.of(context).copyWith(
            padding: PickerScale.isNarrow(context)
                ? const EdgeInsets.all(AppSpace.cardPadding)
                : null,
          ),
          child: PickerScale(child: child!),
        ),
      ),
    );
    if (time == null || !context.mounted) return;

    onChanged(
      atClock(dayOf(day), timeZone, hour: time.hour, minute: time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: texts.entryWhen,
      value: dayAndTimeText(texts, moment, now),
      hint: hint,
      error: isFuture ? texts.entryFuture : error,
      onTap: () => _handleTap(context),
    );
  }
}

/// `Today, 14:20` or `Mar 2, 17:40`. Both are on the clocks of the user.
String dayAndTimeText(AppLocalizations texts, DateTime moment, DateTime now) {
  if (dayOf(moment) == dayOf(now)) return texts.entryToday(moment);

  return moment.year == now.year
      ? texts.devicesLastSeen(moment, moment)
      : texts.devicesLastSeenYear(moment, moment);
}
