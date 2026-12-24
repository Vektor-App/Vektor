import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  for (final (name, clock) in <(String, Clock)>[
    ('SystemClock', const SystemClock()),
    ('FakeClock', FakeClock(DateTime.parse('2026-12-24T03:00:00+03:00'))),
  ]) {
    test('$name returns UTC time that does not go back', () {
      final first = clock.now();
      final second = clock.now();

      expect(first.isUtc, isTrue);
      expect(second.isBefore(first), isFalse);
    });
  }

  test('FakeClock moves only when it is told to', () {
    final start = DateTime.utc(2026, 12, 24);
    final clock = FakeClock(start);
    expect(clock.now(), start);

    clock.advance(const Duration(hours: 1));
    expect(clock.now(), DateTime.utc(2026, 12, 24, 1));
  });
}
