import 'package:timezone/data/latest_all.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:vektor_core/vektor_core.dart';

/// The calendar of a user.
class TimeZone {
  /// [name] is an IANA name that [isKnown].
  TimeZone(String name) : _location = _zones[name]!;

  final tz.Location _location;

  static final Map<String, tz.Location> _zones = _load();

  static Map<String, tz.Location> _load() {
    initializeTimeZones();

    return tz.timeZoneDatabase.locations;
  }

  static bool isKnown(String name) => _zones.containsKey(name);

  LocalDate dateOf(DateTime moment) {
    final local = clockAt(moment);

    return LocalDate(local.year, local.month, local.day);
  }

  /// What the clocks show at [moment], as a time in UTC.
  DateTime clockAt(DateTime moment) => moment.toUtc().add(_offsetAt(moment));

  /// The moment when the clocks show [clock]. Of a time that comes twice it is
  /// the first one, a skipped one moves on by the skipped hour.
  DateTime momentOf(DateTime clock) {
    final [first, second] = [
      for (final day in const [Duration(days: -1), Duration(days: 1)])
        clock.subtract(_offsetAt(clock.add(day))),
    ]..sort();

    return clockAt(first) == clock ? first : second;
  }

  /// The first moment of [date]. Where the clock changes at midnight, the day
  /// can start at 01:00, or midnight can come twice: then the first one counts.
  DateTime startOf(LocalDate date) {
    final midnight = DateTime.utc(date.year, date.month, date.day);
    final [first, second] = [
      for (final day in const [Duration(days: -1), Duration(days: 1)])
        midnight.subtract(_offsetAt(midnight.add(day))),
    ]..sort();

    return dateOf(first).compareTo(date) >= 0 ? first : second;
  }

  Duration _offsetAt(DateTime moment) =>
      _location.timeZone(moment.millisecondsSinceEpoch).offset;
}
