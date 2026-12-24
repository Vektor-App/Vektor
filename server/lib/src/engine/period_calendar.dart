import 'package:vektor_core/vektor_core.dart';

import 'user_state.dart';

/// Which dates belong to which period (spec "Belonging to a period").
abstract final class PeriodCalendar {
  /// The first payout of [schedule] on [from] or later.
  static LocalDate firstExpected(IncomeSchedule schedule, LocalDate from) =>
      _monthlyFrom(from, schedule.day);

  /// [count] expected payouts: [from], the next one, keeps its date, the later
  /// ones follow [schedule], one in each month (UC-3.1).
  static List<LocalDate> expectedDates(
    IncomeSchedule schedule,
    LocalDate from,
    int count,
  ) => [
    for (var i = 0; i < count; i++)
      i == 0 ? from : _inMonth(_monthOf(from) + i, schedule.day),
  ];

  /// The period that a transaction of [date] belongs to. Null before the first
  /// one.
  static PeriodRef? periodOf(UserState state, LocalDate date) => state.periods
      .where(
        (period) =>
            period.start.compareTo(date) <= 0 &&
            (period.end == null || period.end!.compareTo(date) > 0),
      )
      .firstOrNull;

  /// The dates of a payment or an event from [from] up to [to], without [to].
  /// Each date comes from the version of [item] in force on it.
  static List<LocalDate> occurrences(
    PlanItem item,
    LocalDate from,
    LocalDate to,
  ) => {
    for (final data in item.contents)
      for (final date in _dates(data, from, to))
        if (identical(item.at(date), data)) date,
  }.toList()..sort();

  /// Whether a payment or an event of [itemDate] belongs to the period that
  /// [payout] opens, not to the one before.
  static bool belongsToNew(LocalDate itemDate, PayoutDates payout) =>
      itemDate.compareTo(firstItemDate(payout)) >= 0;

  /// The earlier of the expected and the actual date.
  static LocalDate firstItemDate(PayoutDates payout) => switch (payout.actual) {
    final actual? when actual.compareTo(payout.expected) < 0 => actual,
    _ => payout.expected,
  };
}

/// The same day a month later, or the last day of that month.
LocalDate monthAfter(LocalDate date) => _inMonth(_monthOf(date) + 1, date.day);

Iterable<LocalDate> _dates(PlanItemData data, LocalDate from, LocalDate to) {
  Iterable<LocalDate> monthly(int day) => [
    for (var month = _monthOf(from); month <= _monthOf(to); month++)
      _inMonth(month, day),
  ];

  Iterable<LocalDate> yearly(int month, int day) => [
    for (var year = from.year; year <= to.year; year++)
      _inMonth(year * 12 + month - 1, day),
  ];

  final dates = switch (data) {
    MandatoryPayment(:final frequency, from: final first, to: final last) =>
      switch (frequency) {
        EveryPeriod(:final day) => monthly(day),
        // `from` is required for this frequency.
        EveryNPeriods(:final periods, :final day) => monthly(day).where((date) {
          final start = _monthOf(_monthlyFrom(first!, day));

          return (_monthOf(date) - start) % periods == 0;
        }),
        OnceAYear(:final month, :final day) => yearly(month, day),
        SpecificDates(:final dates) => dates,
      }.where(
        (date) =>
            (first == null || date.compareTo(first) >= 0) &&
            (last == null || date.compareTo(last) <= 0),
      ),
    // An event has a date or the first day of its month.
    YearlyEvent(:final date, :final month, :final repeats) => () {
      final first = (date ?? month)!;

      return repeats
          ? yearly(first.month, first.day).where((d) => d.year >= first.year)
          : [first];
    }(),
    _ => const <LocalDate>[],
  };

  return dates.where(
    (date) => date.compareTo(from) >= 0 && date.compareTo(to) < 0,
  );
}

/// The first [day] of a month on [from] or later.
LocalDate _monthlyFrom(LocalDate from, int day) {
  final date = _inMonth(_monthOf(from), day);

  return date.compareTo(from) >= 0 ? date : _inMonth(_monthOf(from) + 1, day);
}

/// Months are counted from the year 0.
int _monthOf(LocalDate date) => date.year * 12 + date.month - 1;

/// [day] of [month], or the last day of a shorter month.
LocalDate _inMonth(int month, int day) {
  final year = month ~/ 12;
  final last = DateTime.utc(year, month % 12 + 2, 0).day;

  return LocalDate(year, month % 12 + 1, day < last ? day : last);
}
