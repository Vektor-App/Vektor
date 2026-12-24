import 'package:test/test.dart';
import 'package:vektor_server/src/engine/time_zone.dart';

import '../support/user_state.dart';

void main() {
  test('a day is that of the user, in summer and in winter', () {
    final berlin = TimeZone('Europe/Berlin');

    expect(berlin.dateOf(at('12-15 22:59')), day('12-15'));
    expect(berlin.dateOf(at('12-15 23:00')), day('12-16'));
    expect(berlin.dateOf(at('07-15 21:59')), day('07-15'));
    expect(berlin.dateOf(at('07-15 22:00')), day('07-16'));
    expect(
      TimeZone('America/New_York').dateOf(at('12-16 04:59')),
      day('12-15'),
    );
    // Not the day of the server.
    expect(TimeZone('Asia/Tokyo').dateOf(at('12-15 15:00')), day('12-16'));
  });

  test('a day starts at its first moment', () {
    for (final (zone, date, start) in [
      ('Europe/Berlin', '12-16', '12-15 23:00'),
      // The clock changes during the day.
      ('Europe/Berlin', '03-29', '03-28 23:00'),
      ('Europe/Berlin', '03-30', '03-29 22:00'),
      ('Europe/Berlin', '10-25', '10-24 22:00'),
      ('Europe/Berlin', '10-26', '10-25 23:00'),
      ('Pacific/Kiritimati', '12-16', '12-15 10:00'),
      // No midnight: 00:00 becomes 01:00.
      ('Africa/Cairo', '04-24', '04-23 22:00'),
      // Midnight comes twice.
      ('America/Havana', '11-01', '11-01 04:00'),
    ]) {
      final timeZone = TimeZone(zone);
      final moment = timeZone.startOf(day(date));

      expect(moment, at(start), reason: '$zone $date');
      expect(timeZone.dateOf(moment), day(date));
      expect(
        timeZone.dateOf(moment.subtract(const Duration(seconds: 1))),
        isNot(day(date)),
      );
    }
  });
}
