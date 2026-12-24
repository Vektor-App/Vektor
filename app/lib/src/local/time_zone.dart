import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vektor_core/vektor_core.dart';

/// Once, at the start of the app. The rules are those of the server, so a day is
/// the same on both. The smaller sets of the package lack a quarter of the names
/// in `time_zones.dart`.
void loadTimeZones() => initializeTimeZones();

/// [moment] on the clocks of the time zone [name]. One that only a newer server
/// knows is that of the device.
DateTime inTimeZone(DateTime moment, String name) =>
    switch (tz.timeZoneDatabase.locations[name]) {
      null => moment.toLocal(),
      final location => tz.TZDateTime.from(moment, location),
    };

/// The moment when the clocks of the time zone [name] show this time.
DateTime atClock(
  LocalDate day,
  String name, {
  required int hour,
  required int minute,
}) {
  final LocalDate(:year, :month, day: date) = day;

  return switch (tz.timeZoneDatabase.locations[name]) {
    null => DateTime(year, month, date, hour, minute),
    final location => tz.TZDateTime(location, year, month, date, hour, minute),
  };
}

/// The day that a clock shows at [time].
LocalDate dayOf(DateTime time) => LocalDate(time.year, time.month, time.day);
