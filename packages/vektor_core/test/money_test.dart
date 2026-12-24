import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;
final _usd = currencies['USD']!;

void main() {
  test('Money adds, subtracts and multiplies in minor units', () {
    expect(Money(1050, _eur) + Money(-50, _eur), Money(1000, _eur));
    expect(Money(100, _eur) - Money(250, _eur), Money(-150, _eur));
    expect(Money(333, _eur) * 3, Money(999, _eur));
    expect(Money(-1, _eur).isNegative, isTrue);
    expect(Money(0, _eur).isNegative, isFalse);
    expect(Money(100, _eur), isNot(Money(100, _usd)));
  });

  test('Money division rounds up or down, also below zero', () {
    for (final (minor, n, floor, ceil) in [
      (1000, 3, 333, 334),
      (999, 3, 333, 333),
      (-1000, 3, -334, -333),
      (-999, 3, -333, -333),
      (0, 7, 0, 0),
    ]) {
      expect(Money(minor, _eur).divFloor(n), Money(floor, _eur));
      expect(Money(minor, _eur).divCeil(n), Money(ceil, _eur));
    }
  });

  test('Money outside ±(2^53 − 1) is an error, not a wrong number', () {
    const max = 9007199254740991;

    expect(Money(max - 1, _eur) + Money(1, _eur), Money(max, _eur));
    expect(Money(1 - max, _eur) - Money(1, _eur), Money(-max, _eur));
    expect(Money(max, _eur) * -1, Money(-max, _eur));

    for (final compute in [
      () => Money(max, _eur) + Money(1, _eur),
      () => Money(-max, _eur) - Money(1, _eur),
      () => Money(max, _eur) * 2,
      // 2^80, wraps around to 0 in 64 bits.
      () => Money(1099511627776, _eur) * 1099511627776,
    ]) {
      expect(compute, throwsA(isA<MoneyOutOfRange>()));
    }
  });

  // On the web an int is a double: 0 could become -0.0,
  // large numbers could lose their last digit.
  test('Money division is exact up to the limit', () {
    const max = 9007199254740991;

    expect(Money(-max, _eur).divFloor(3), Money(-3002399751580331, _eur));
    expect(Money(max, _eur).divCeil(3), Money(3002399751580331, _eur));
    expect(Money(0, _eur).divCeil(7).minor.isNegative, isFalse);
    expect(Money(0, _eur).divFloor(7).minor.isNegative, isFalse);
  });

  test('Money is divided only by a positive number', () {
    for (final n in [0, -1]) {
      expect(() => Money(100, _eur).divFloor(n), throwsArgumentError);
      expect(() => Money(100, _eur).divCeil(n), throwsArgumentError);
    }
  });

  test('Money of different currencies cannot be mixed', () {
    final throwsMismatch = throwsA(isA<CurrencyMismatch>());

    expect(() => Money(1, _eur) + Money(1, _usd), throwsMismatch);
    expect(() => Money(1, _eur) - Money(1, _usd), throwsMismatch);
  });
}
