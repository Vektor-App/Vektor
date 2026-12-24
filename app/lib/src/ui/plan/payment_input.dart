import 'package:flutter/widgets.dart';
import 'package:vektor_core/vektor_core.dart';

import '../amount_field.dart';
import '../money_text.dart';

enum PaymentKind { everyPeriod, everyNPeriods, onceAYear, specificDates }

/// What is typed into the fields of a payment. Whoever makes it disposes of it.
class PaymentInput {
  PaymentInput();

  /// With the values of [payment].
  factory PaymentInput.of(BuildContext context, MandatoryPayment payment) {
    final MandatoryPayment(:frequency, :accountId, :from, :to) = payment;
    final input = PaymentInput()
      ..accountId = accountId
      ..start = from
      ..until = to;
    input.amount.text = moneyInputText(context, payment.amount);
    input.name.text = payment.name;

    switch (frequency) {
      case EveryPeriod(:final day):
        input.day = day;
      case EveryNPeriods(:final periods, :final day):
        input
          ..kind = PaymentKind.everyNPeriods
          ..periods = periods
          ..day = day;
      case OnceAYear(:final month, :final day):
        input
          ..kind = PaymentKind.onceAYear
          ..month = month
          ..day = day;
      case SpecificDates(:final dates):
        input
          ..kind = PaymentKind.specificDates
          ..dates = [...dates]
          ..dates.sort();
    }

    return input;
  }

  final amount = TextEditingController();
  final name = TextEditingController();
  var kind = PaymentKind.everyPeriod;
  var periods = 2;
  int? month;
  int? day;
  List<LocalDate> dates = [];

  /// The payments before it do not count. Every few periods are counted from it.
  LocalDate? start;
  LocalDate? until;
  String? accountId;

  /// Null while something is missing. [from] is the first day of a payment that
  /// has no start of its own.
  MandatoryPayment? read(
    Currency currency, {
    required String accountId,
    required LocalDate from,
  }) {
    final amount = AmountField.parse(this.amount.text, currency);
    final frequency = _frequency;
    if (amount == null || amount.minor == 0 || frequency == null) return null;

    return MandatoryPayment(
      name: name.text.trim(),
      amount: amount,
      frequency: frequency,
      accountId: accountId,
      from: start ?? (kind == PaymentKind.everyNPeriods ? from : null),
      to: until,
    );
  }

  PaymentFrequency? get _frequency => switch ((kind, day, month)) {
    (PaymentKind.specificDates, _, _) =>
      dates.isEmpty ? null : SpecificDates(dates),
    (PaymentKind.everyPeriod, final day?, _) => EveryPeriod(day),
    (PaymentKind.everyNPeriods, final day?, _) => EveryNPeriods(
      periods: periods,
      day: day,
    ),
    (PaymentKind.onceAYear, final day?, final month?) => OnceAYear(
      month: month,
      day: day,
    ),
    _ => null,
  };

  /// The first date of the payment when it begins on [from]. Null while its day
  /// is not chosen, and when it has ended before.
  LocalDate? firstFrom(LocalDate from) {
    final date = kind == PaymentKind.specificDates
        ? dates.firstOrNull
        : switch (_near(from)) {
            final date? when date.compareTo(from) < 0 => _near(from, next: 1),
            final date => date,
          };

    return date != null && until != null && date.compareTo(until!) > 0
        ? null
        : date;
  }

  /// The last date before [day] of a payment that has a rhythm.
  LocalDate? lastBefore(LocalDate day) => switch (_near(day)) {
    final date? when date.compareTo(day) >= 0 => _near(day, next: -1),
    final date => date,
  };

  /// In the month or the year of [near], or in the [next] one. In a shorter
  /// month the last day.
  LocalDate? _near(LocalDate near, {int next = 0}) {
    final isYearly = kind == PaymentKind.onceAYear;
    final month = isYearly ? this.month : near.month;
    final day = this.day;
    if (kind == PaymentKind.specificDates || month == null || day == null) {
      return null;
    }

    final last = DateTime.utc(
      near.year + (isYearly ? next : 0),
      month + (isYearly ? 0 : next) + 1,
      0,
    );

    return LocalDate(last.year, last.month, day < last.day ? day : last.day);
  }

  void dispose() {
    amount.dispose();
    name.dispose();
  }
}
