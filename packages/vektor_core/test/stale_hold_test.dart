import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  test('S-19d: a hold is marked from the 15th day after its date', () {
    bool on(int day, {DateTime? keptAt}) => isStaleHold(
      madeOn: LocalDate(2026, 12, 1),
      today: LocalDate(2026, 12, day),
      keptAt: keptAt,
    );

    expect(on(1), isFalse);
    expect(on(15), isFalse);
    expect(on(16), isTrue);
    expect(on(31), isTrue);
    expect(on(31, keptAt: DateTime.utc(2026, 12, 16)), isFalse);
  });
}
