import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/time_zones.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:yaml/yaml.dart';

void main() {
  setUpAll(loadTimeZones);

  test('a day and a time are those of the user', () {
    for (final (zone, moment, day, hour) in [
      ('Europe/Berlin', '2026-12-15T22:59:00Z', '2026-12-15', 23),
      ('Europe/Berlin', '2026-12-15T23:00:00Z', '2026-12-16', 0),
      ('Europe/Berlin', '2026-07-15T22:00:00Z', '2026-07-16', 0),
      ('America/New_York', '2026-12-16T04:59:00Z', '2026-12-15', 23),
      ('Asia/Tokyo', '2026-12-15T15:00:00Z', '2026-12-16', 0),
    ]) {
      final time = inTimeZone(DateTime.parse(moment), zone);

      expect('${dayOf(time)}', day, reason: '$zone $moment');
      expect(time.hour, hour, reason: '$zone $moment');
      expect(time.isAtSameMomentAs(DateTime.parse(moment)), isTrue);
    }
  });

  test('every name that can be chosen has its rules', () {
    // Not a time that the device gives by accident.
    for (final name in timeZones) {
      expect(
        '${inTimeZone(DateTime.utc(2026), name).runtimeType}',
        'TZDateTime',
        reason: name,
      );
    }
  });

  test('a name of a newer server is the time zone of the device', () {
    final moment = DateTime.utc(2026, 12, 24, 12);

    expect(inTimeZone(moment, 'Mars/Base'), moment.toLocal());
    expect(dayOf(inTimeZone(moment, 'Mars/Base')), isA<LocalDate>());
  });

  test('the rules are those of the server', () {
    Object? versionIn(String path) =>
        ((loadYaml(File(path).readAsStringSync()) as Map)['dependencies']
            as Map)['timezone'];

    expect(versionIn('pubspec.yaml'), versionIn('../server/pubspec.yaml'));
  });
}
