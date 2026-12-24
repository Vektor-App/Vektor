import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  test('SnapshotMoment orders by moment, then by rank', () {
    // A statement for the 15th is valid until the 16th begins.
    final startOf16 = DateTime.utc(2026, 1, 16);
    final statement = SnapshotMoment(startOf16, 0);
    final lateOn15 = SnapshotMoment(
      startOf16.subtract(const Duration(microseconds: 1)),
      1,
    );
    final midnightOn16 = SnapshotMoment(startOf16, 1);

    expect([midnightOn16, statement, lateOn15]..sort(), [
      lateOn15,
      statement,
      midnightOn16,
    ]);
  });

  test('SnapshotMoment is the same in any time zone', () {
    final utc = DateTime.utc(2026, 1, 16);

    expect(SnapshotMoment(utc.toLocal(), 1), SnapshotMoment(utc, 1));
    expect(
      SnapshotMoment(utc.toLocal(), 1).compareTo(SnapshotMoment(utc, 1)),
      0,
    );
  });

  test('LocalDate accepts only existing calendar dates', () {
    expect(LocalDate.parse('2028-02-29'), LocalDate(2028, 2, 29));
    expect(LocalDate(2026, 3, 5).toString(), '2026-03-05');

    for (final text in [
      '2026-02-29',
      '2026-13-01',
      '2026-04-31',
      '0000-01-01',
      '2026-1-1',
      '2026-01-01T00:00',
      '',
    ]) {
      expect(() => LocalDate.parse(text), throwsFormatException, reason: text);
    }
  });

  test('LocalDate orders by year, month and day', () {
    final dates = [
      LocalDate(2026, 2, 1),
      LocalDate(2025, 12, 31),
      LocalDate(2026, 1, 31),
      LocalDate(2026, 1, 2),
    ]..sort();

    expect(dates.join(' '), '2025-12-31 2026-01-02 2026-01-31 2026-02-01');
  });
}
