import '../errors/domain_error.dart';
import '../json_reader.dart';
import '../limits.dart';
import '../time/local_date.dart';

/// When a mandatory payment is due. A day that a month does not have means its
/// last day.
sealed class PaymentFrequency {
  const PaymentFrequency();

  factory PaymentFrequency.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('frequency'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('type', readString)) {
      'everyPeriod' => EveryPeriod(fields.required('day', readInt)),
      'everyNPeriods' => EveryNPeriods(
        periods: fields.required('periods', readInt),
        day: fields.required('day', readInt),
      ),
      'onceAYear' => OnceAYear(
        month: fields.required('month', readInt),
        day: fields.required('day', readInt),
      ),
      'specificDates' => SpecificDates(
        fields.required('dates', readList(readDate)),
      ),
      _ => throw fields.invalid('type'),
    },
  );

  List<FieldError> validate() => switch (this) {
    EveryPeriod(:final day) => [if (!_isDay(day)) const FieldError('day')],
    EveryNPeriods(:final periods, :final day) => [
      if (periods < 2 || periods > maxFrequencyPeriods)
        const FieldError('periods'),
      if (!_isDay(day)) const FieldError('day'),
    ],
    OnceAYear(:final month, :final day) => [
      if (month < 1 || month > 12)
        const FieldError('month')
      // 2000 is a leap year.
      else if (day < 1 || day > DateTime.utc(2000, month + 1, 0).day)
        const FieldError('day'),
    ],
    SpecificDates(:final dates) => [
      if (dates.isEmpty || dates.toSet().length != dates.length)
        const FieldError('dates'),
    ],
  };

  Map<String, Object?> toJson() => switch (this) {
    EveryPeriod(:final day) => {'type': 'everyPeriod', 'day': day},
    EveryNPeriods(:final periods, :final day) => {
      'type': 'everyNPeriods',
      'periods': periods,
      'day': day,
    },
    OnceAYear(:final month, :final day) => {
      'type': 'onceAYear',
      'month': month,
      'day': day,
    },
    SpecificDates(:final dates) => {
      'type': 'specificDates',
      'dates': [for (final date in dates) '$date'],
    },
  };
}

class EveryPeriod extends PaymentFrequency {
  const EveryPeriod(this.day);

  final int day;
}

/// Counted from `MandatoryPayment.from`, the first payment.
class EveryNPeriods extends PaymentFrequency {
  const EveryNPeriods({required this.periods, required this.day});

  final int periods;
  final int day;
}

class OnceAYear extends PaymentFrequency {
  const OnceAYear({required this.month, required this.day});

  final int month;
  final int day;
}

class SpecificDates extends PaymentFrequency {
  const SpecificDates(this.dates);

  final List<LocalDate> dates;
}

bool _isDay(int day) => day >= 1 && day <= 31;
