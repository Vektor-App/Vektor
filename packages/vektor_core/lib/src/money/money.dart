import 'currency.dart';

class CurrencyMismatch extends Error {
  CurrencyMismatch(this.left, this.right);

  final Currency left;
  final Currency right;

  @override
  String toString() => 'CurrencyMismatch: $left and $right';
}

class MoneyOutOfRange extends RangeError {
  MoneyOutOfRange() : super('Money is out of range');
}

/// Amounts are kept within ±(2^53 − 1), where integers are exact on the web too;
/// a result outside throws [MoneyOutOfRange].
class Money {
  const Money(this.minor, this.currency);

  factory Money.fromBigInt(BigInt minor, Currency currency) =>
      minor.abs() > _maxMinor
      ? throw MoneyOutOfRange()
      : Money(minor.toInt(), currency);

  final int minor;
  final Currency currency;

  bool get isNegative => minor < 0;

  Money operator +(Money other) => Money.fromBigInt(
    BigInt.from(minor) + BigInt.from(_sameCurrency(other).minor),
    currency,
  );

  Money operator -(Money other) => Money.fromBigInt(
    BigInt.from(minor) - BigInt.from(_sameCurrency(other).minor),
    currency,
  );

  Money operator *(int factor) =>
      Money.fromBigInt(BigInt.from(minor) * BigInt.from(factor), currency);

  /// Divides by a positive [n], rounding up.
  Money divCeil(int n) =>
      Money.fromBigInt(-_floor(-BigInt.from(minor), n), currency);

  /// Divides by a positive [n], rounding down.
  Money divFloor(int n) =>
      Money.fromBigInt(_floor(BigInt.from(minor), n), currency);

  Map<String, Object?> toJson() => {'minor': minor, 'currency': currency.code};

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => '$minor $currency (minor units)';

  Money _sameCurrency(Money other) => other.currency == currency
      ? other
      : throw CurrencyMismatch(currency, other.currency);
}

final _maxMinor = BigInt.from(9007199254740991);

BigInt _floor(BigInt minor, int n) {
  if (n <= 0) throw ArgumentError.value(n, 'n', 'Must be positive');
  final divisor = BigInt.from(n);

  // `~/` rounds towards zero, `%` is never negative.
  return (minor - minor % divisor) ~/ divisor;
}
