import 'dart:math' show max, min;

import 'package:vektor_core/vektor_core.dart';

import 'user_state.dart';

/// Which dates belong to which period (spec "Belonging to a period").
abstract final class PeriodCalendar {
  /// The first payout of [schedule] on [from] or later.
  static LocalDate firstExpected(IncomeSchedule schedule, LocalDate from) =>
      _monthlyFrom(from, schedule.day);

  /// The next payout of a user who had no schedule so far: the first one of
  /// [items] from [today], or from the start of a schedule that is planned for
  /// later. One after the deletion of its schedule does not count.
  static LocalDate? firstPayout(Iterable<PlanItem> items, LocalDate today) => ([
    for (final item in items) ?_firstPayoutOf(item, today),
  ]..sort()).firstOrNull;

  static LocalDate? _firstPayoutOf(PlanItem item, LocalDate today) {
    final start = item.versions.firstOrNull?.effectiveFrom;
    if (start == null) return null;

    final from = start.compareTo(today) > 0 ? start : today;
    final date = switch (item.at(from)) {
      final IncomeSchedule data => firstExpected(data, from),
      _ => null,
    };
    final end = item.deletedFrom;

    return date != null && end != null && date.compareTo(end) >= 0
        ? null
        : date;
  }

  /// [count] expected payouts: [from], the next one, keeps its date, the later
  /// ones follow the schedule of [items] that is in force on their dates, one
  /// in each month (UC-3.1). Fewer when the schedule ends.
  static List<LocalDate> expectedDates(
    Iterable<PlanItem> items,
    LocalDate from,
    int count,
  ) {
    final schedules = [
      for (final item in items)
        if (item.versions.firstOrNull?.data is IncomeSchedule) item,
    ];
    // Nothing changes after the last version.
    final last = [
      from,
      for (final item in schedules) item.versions.last.effectiveFrom,
    ].map(_monthOf).reduce(max);
    final dates = [from];

    for (
      var month = _monthOf(from) + 1;
      dates.length < count && month < last + count;
      month++
    ) {
      if (_payoutIn(schedules, month) case final date?) dates.add(date);
    }

    return dates;
  }

  /// How many expected payouts there are from [from] to [to], both included:
  /// [next] keeps its date, the later ones follow the schedule of [items], one
  /// in each month. A goal can be thousands of years ahead, so the months without
  /// a change are not looked at one by one.
  static int countPayouts(
    Iterable<PlanItem> items,
    LocalDate next, {
    required LocalDate from,
    required LocalDate to,
  }) {
    bool isCounted(LocalDate date) =>
        date.compareTo(from) >= 0 && date.compareTo(to) <= 0;

    final schedules = [
      for (final item in items)
        if (item.versions.firstOrNull?.data is IncomeSchedule) item,
    ];
    final last = _monthOf(to);
    // Only in these the day matters.
    final special = {
      _monthOf(from),
      last,
      for (final item in schedules)
        for (final version in item.versions) _monthOf(version.effectiveFrom),
    };
    var count = isCounted(next) ? 1 : 0;
    var month = max(_monthOf(next) + 1, _monthOf(from));

    while (month <= last) {
      final date = _payoutIn(schedules, month);

      if (special.contains(month)) {
        if (date != null && isCounted(date)) count++;
        month++;
      } else {
        final end = special.where((other) => other > month).reduce(min);
        if (date != null) count += end - month;
        month = end;
      }
    }

    return count;
  }

  static LocalDate? _payoutIn(List<PlanItem> schedules, int month) => ([
    for (final item in schedules) ..._occurrencesIn(item, month),
  ]..sort()).firstOrNull;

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
  static List<LocalDate> occurrences(
    PlanItem item,
    LocalDate from,
    LocalDate to,
  ) => [
    for (var month = _monthOf(from); month <= _monthOf(to); month++)
      for (final date in _occurrencesIn(item, month))
        if (date.compareTo(from) >= 0 && date.compareTo(to) < 0) date,
  ];

  /// Whether [a] and [b] are dates of the same occurrence of [item]. One that
  /// is due once a month keeps its marks when its day changes.
  static bool isSameOccurrence(PlanItem item, LocalDate a, LocalDate b) =>
      a == b ||
      _monthOf(a) == _monthOf(b) &&
          _isOnceAMonth(item.at(a)) &&
          _isOnceAMonth(item.at(b));

  /// Whether [ref] is the occurrence of [item] on [date].
  static bool isOf(PlanItem item, LocalDate date, ItemRef ref) =>
      ref.itemId == item.id &&
      ref.occurrence != null &&
      isSameOccurrence(item, ref.occurrence!, date);

  /// The payments and events of the last period that were carried to the open
  /// one, with their dates.
  static List<(PlanItem, LocalDate)> carried(UserState state) => [
    for (final ItemMark(:item, :carriedTo) in state.itemMarks)
      if (carriedTo != null && carriedTo == state.openPeriod?.id)
        for (final planned in state.planItems)
          if (planned.id == item.itemId) (planned, item.occurrence!),
  ];

  static ItemMark? markOf(UserState state, PlanItem item, LocalDate date) =>
      state.itemMarks.where((mark) => isOf(item, date, mark.item)).firstOrNull;

  /// The last deviation of the open period for [item] on [date], besides the
  /// other day of an event.
  static DeviationChange? changeOf(
    UserState state,
    PlanItem item,
    LocalDate date,
  ) => state.deviations
      .where(
        (deviation) =>
            deviation.periodId == state.openPeriod?.id &&
            deviation.change is! MoveDate &&
            isOf(item, date, deviation.item),
      )
      .lastOrNull
      ?.change;

  /// The deviation of the open period for an item without a day.
  static Deviation? deviationOf(UserState state, String itemId) => state
      .deviations
      .where(
        (deviation) =>
            deviation.periodId == state.openPeriod?.id &&
            deviation.item == ItemRef(itemId),
      )
      .lastOrNull;

  /// The dates of the event [item] from [from] up to [to], without [to]. One that
  /// was moved is there by its new day, and still has its planned date.
  static List<LocalDate> eventDates(
    UserState state,
    PlanItem item,
    LocalDate from,
    LocalDate to,
  ) {
    final moved = {
      for (final Deviation(item: ref, :change) in state.deviations)
        if (change case MoveDate(:final date) when ref.itemId == item.id)
          ref.occurrence!: date,
    };

    return [
      for (final date in occurrences(item, from, to))
        if (!moved.containsKey(date)) date,
      for (final MapEntry(key: planned, value: date) in moved.entries)
        if (date.compareTo(from) >= 0 &&
            date.compareTo(to) < 0 &&
            occurrences(item, planned, dayAfter(planned)).isNotEmpty)
          planned,
    ]..sort();
  }

  /// Whether the payment or the event [ref] is on [from] or later, with the day
  /// that it has now.
  static bool isFrom(UserState state, ItemRef ref, LocalDate from) {
    final item = state.planItems.firstWhere((item) => item.id == ref.itemId);
    final moved = state.deviations
        .where((deviation) => deviation.item == ref)
        .map((deviation) => deviation.change)
        .whereType<MoveDate>()
        .firstOrNull;
    final month = _monthOf(ref.occurrence!);
    final date =
        moved?.date ??
        _occurrencesIn(item, month)
            .where((date) => isSameOccurrence(item, date, ref.occurrence!))
            .firstOrNull;

    return date != null && date.compareTo(from) >= 0;
  }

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

LocalDate dayBefore(LocalDate date) {
  final before = DateTime.utc(date.year, date.month, date.day - 1);

  return LocalDate(before.year, before.month, before.day);
}

LocalDate dayAfter(LocalDate date) {
  final after = DateTime.utc(date.year, date.month, date.day + 1);

  return LocalDate(after.year, after.month, after.day);
}

/// Each version has its dates from its start until the next one. A payment or
/// a payout that is once a month stays so when its day changes: a date before
/// the change is kept, and so is the old date when the new one is already in the past.
List<LocalDate> _occurrencesIn(PlanItem item, int month) {
  var dates = <LocalDate>[];
  PlanItemData? previous;
  int? cycleStart;

  for (final version in item.versions) {
    final PlanVersion(:effectiveFrom, :data) = version;
    bool isBefore(LocalDate date) => date.compareTo(effectiveFrom) < 0;

    final kept = dates.where(isBefore).toList();
    cycleStart = _cycleStart(version, previous, cycleStart);
    previous = data;
    final planned = _datesIn(data, month, cycleStart);
    final started = planned
        .where((date) => !isBefore(date) && _isValid(data, date))
        .toList();

    if (!_isOnceAMonth(data)) {
      dates = [...kept, ...started];
    } else if (kept.isNotEmpty) {
      dates = kept;
    } else if (!planned.any(isBefore)) {
      dates = started;
    } else {
      dates = dates.where((date) => _isValid(data, date)).toList();
    }
  }

  return dates.toSet().toList()..sort();
}

bool _isOnceAMonth(PlanItemData? data) =>
    data is IncomeSchedule ||
    data is MandatoryPayment && data.frequency is! SpecificDates;

/// The month that the payments of every N periods are counted from: that of the
/// first one. A version with the same N and start goes on with the cycle of the
/// [previous] one, or a new day could move or lose a payment.
int? _cycleStart(PlanVersion version, PlanItemData? previous, int? start) {
  if (version.data case MandatoryPayment(
    :final from?,
    frequency: EveryNPeriods(:final periods, :final day),
  )) {
    if (previous
        case MandatoryPayment(
          from: final previousFrom,
          frequency: EveryNPeriods(periods: final previousPeriods),
        )
        when previousFrom == from && previousPeriods == periods) {
      final first = _inMonth(start!, day);
      // Changed before the first payment, the new day can be before `from`.
      final isLost =
          first.compareTo(version.effectiveFrom) >= 0 &&
          first.compareTo(from) < 0;

      if (!isLost) return start;
    }

    return _monthOf(_monthlyFrom(from, day));
  }

  return null;
}

/// The dates of [data] in [month], whenever it is valid.
List<LocalDate> _datesIn(PlanItemData? data, int month, int? cycleStart) {
  bool isIn(LocalDate date) => _monthOf(date) == month;

  return switch (data) {
    IncomeSchedule(:final day) => [_inMonth(month, day)],
    MandatoryPayment(:final frequency) => switch (frequency) {
      EveryPeriod(:final day) => [_inMonth(month, day)],
      // `from` is required for this frequency.
      EveryNPeriods(:final periods, :final day) => [
        if ((month - cycleStart!) % periods == 0) _inMonth(month, day),
      ],
      OnceAYear(month: final ofYear, :final day) => [
        if (month % 12 == ofYear - 1) _inMonth(month, day),
      ],
      SpecificDates(:final dates) => dates.where(isIn).toList(),
    },
    // An event has a date or the first day of its month.
    YearlyEvent(:final date, month: final first, :final repeats) => [
      if ((date ?? first)! case final start
          when isIn(start) ||
              repeats &&
                  month > _monthOf(start) &&
                  month % 12 == start.month - 1)
        _inMonth(month, start.day),
    ],
    _ => const [],
  };
}

bool _isValid(PlanItemData? data, LocalDate date) => switch (data) {
  MandatoryPayment(:final from, :final to) =>
    (from == null || date.compareTo(from) >= 0) &&
        (to == null || date.compareTo(to) <= 0),
  _ => true,
};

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
