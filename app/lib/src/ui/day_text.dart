import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../l10n/app_localizations.dart';
import '../local/time_zone.dart';

/// `Mar 2`, in another year than [today] `Nov 5, 2025`.
String dayText(
  BuildContext context,
  LocalDate day, {
  required LocalDate today,
}) {
  final locale = Localizations.localeOf(context).toLanguageTag();
  final format = day.year == today.year
      ? DateFormat.MMMd(locale)
      : DateFormat.yMMMd(locale);

  return format.format(DateTime.utc(day.year, day.month, day.day));
}

/// `today 14:20`, on another day only the day. Both are on the clocks of the
/// user.
String momentText(BuildContext context, DateTime moment, DateTime now) {
  final day = dayOf(moment);
  final today = dayOf(now);

  return day == today
      ? AppLocalizations.of(context).todayAt(moment)
      : dayText(context, day, today: today);
}
