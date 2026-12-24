import '../json_reader.dart';
import '../money/currency.dart';
import '../money/decimal.dart';
import '../money/money.dart';

/// Expected income of one payout.
sealed class IncomeValue {
  const IncomeValue();

  factory IncomeValue.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('income'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'incomeAmount' => IncomeAmount(fields.required('value', readMoney)),
      'incomeRate' => IncomeRate(
        rate: fields.required('rate', readParsed(Decimal.parse)),
        hours: fields.required('hours', readParsed(Decimal.parse)),
        currency: fields.required('currency', readCurrency),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  Money amount();

  Map<String, Object?> toJson();
}

class IncomeAmount extends IncomeValue {
  const IncomeAmount(this.value);

  final Money value;

  @override
  Money amount() => value;

  @override
  Map<String, Object?> toJson() => {
    'type': 'incomeAmount',
    'value': value.toJson(),
  };
}

class IncomeRate extends IncomeValue {
  const IncomeRate({
    required this.rate,
    required this.hours,
    required this.currency,
  });

  /// Money per hour, in whole units of [currency].
  final Decimal rate;
  final Decimal hours;
  final Currency currency;

  /// Rounded half to even to the minor unit (AC-160).
  @override
  Money amount() {
    // rate × hours × 10^minorDigits is numerator / denominator.
    final numerator =
        rate.unscaled * hours.unscaled * _ten.pow(currency.minorDigits);
    final denominator = _ten.pow(rate.scale + hours.scale);
    final whole = numerator ~/ denominator;
    final twiceRest = (numerator - whole * denominator) * BigInt.two;
    final comparison = twiceRest.compareTo(denominator);
    final roundsUp = comparison > 0 || comparison == 0 && whole.isOdd;

    return Money.fromBigInt(roundsUp ? whole + BigInt.one : whole, currency);
  }

  @override
  Map<String, Object?> toJson() => {
    'type': 'incomeRate',
    'rate': '$rate',
    'hours': '$hours',
    'currency': currency.code,
  };
}

final _ten = BigInt.from(10);
