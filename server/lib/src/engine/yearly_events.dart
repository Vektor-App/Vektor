import 'package:vektor_core/vektor_core.dart';

import 'period_calendar.dart';
import 'user_state.dart';

abstract final class YearlyEvents {
  /// The events from [from] up to [to], without [to], each with what is still
  /// expected to be spent, not below 0. One that is marked is settled.
  static List<CanSpendItem> between(
    UserState state,
    LocalDate from,
    LocalDate to,
  ) => [
    for (final item in state.planItems)
      if (!item.isArchived)
        for (final date in PeriodCalendar.eventDates(state, item, from, to))
          if (item.at(date) case final YearlyEvent event)
            if (!_isSettled(state, item, date)) _item(state, item, event, date),
  ];

  /// Those that were carried to the open period.
  static List<CanSpendItem> carried(UserState state) => [
    for (final (item, date) in PeriodCalendar.carried(state))
      if (item.at(date) case final YearlyEvent event)
        if (!_isSettled(state, item, date)) _item(state, item, event, date),
  ];

  /// With [before] only what was spent before that day.
  static Money spentOn(
    UserState state,
    PlanItem item,
    LocalDate date, {
    LocalDate? before,
  }) => state
      .expensesFor(
        (assignment) =>
            assignment is EventSpend && assignment.itemId == item.id,
      )
      .where(
        (expense) =>
            _isNearest(item, date, expense.occurredOn) &&
            (before == null || expense.occurredOn.compareTo(before) < 0),
      )
      .fold(Money(0, state.currency), (sum, expense) => sum - expense.amount);

  static CanSpendItem _item(
    UserState state,
    PlanItem item,
    YearlyEvent event,
    LocalDate date,
  ) {
    final zero = Money(0, state.currency);
    final planned = switch (PeriodCalendar.changeOf(state, item, date)) {
      SetAmount(:final amount) => amount,
      _ => event.amount,
    };
    final spent = spentOn(state, item, date);
    final left = planned - spent;

    return CanSpendItem(
      id: item.id,
      amount: left.isNegative ? zero : zero - left,
      occurrence: date,
      planned: planned,
      spent: spent,
    );
  }

  static bool _isSettled(UserState state, PlanItem item, LocalDate date) =>
      PeriodCalendar.changeOf(state, item, date) is Skip ||
      const {
        MarkKind.paid,
        MarkKind.skipped,
        MarkKind.outside,
      }.contains(PeriodCalendar.markOf(state, item, date)?.kind);

  /// Whether an expense of [spentOn] is for the event of [date]: an expense
  /// names the event, not the year. Of two that are equally near it is for the
  /// earlier one.
  static bool _isNearest(PlanItem item, LocalDate date, LocalDate spentOn) {
    final distance = spentOn.daysUntil(date).abs();
    final from = _add(spentOn, -distance);
    final to = _add(spentOn, distance);

    return PeriodCalendar.occurrences(
      item,
      from,
      to,
    ).every((other) => other == date);
  }

  static LocalDate _add(LocalDate date, int days) {
    final moved = DateTime.utc(date.year, date.month, date.day + days);

    // A plan can be thousands of years ahead.
    if (moved.year < 1) return LocalDate(1, 1, 1);
    if (moved.year > 9999) return LocalDate(9999, 12, 31);

    return LocalDate(moved.year, moved.month, moved.day);
  }
}
