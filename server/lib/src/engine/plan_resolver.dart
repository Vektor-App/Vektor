import 'package:vektor_core/vektor_core.dart';

import 'period_calendar.dart';
import 'user_state.dart';

/// The plan on one date.
class Plan {
  Plan(this.items);

  /// By the id of the plan item.
  final Map<String, PlanItemData> items;

  IncomeSchedule? get schedule =>
      items.values.whereType<IncomeSchedule>().firstOrNull;

  ExpectedIncome? get income =>
      items.values.whereType<ExpectedIncome>().firstOrNull;

  PeopleLine? get line => items.values.whereType<PeopleLine>().firstOrNull;

  /// All that takes money from a payout, the most important first. What the
  /// user has not put in the order comes after it. A goal that is gone can still
  /// be in the order.
  late final List<PriorityRef> ranking = _rank();

  String? get reserveAccountId =>
      items.values.whereType<ReserveAccount>().firstOrNull?.accountId;

  /// The plan item of a goal or of the cushion.
  String? idOf(PriorityRef ref) => ref.kind == PriorityKind.cushion
      ? items.entries.where((entry) => entry.value is Cushion).firstOrNull?.key
      : ref.itemId;

  List<PriorityRef> _rank() {
    final all = [
      PriorityRef.payments,
      PriorityRef.everyday,
      PriorityRef.events,
      PriorityRef.line,
      PriorityRef.cushion,
      for (final MapEntry(:key, :value) in items.entries)
        if (value is Goal) PriorityRef.goal(key),
    ];
    final order =
        items.values.whereType<Priorities>().firstOrNull?.order ?? const [];

    return [...order, ...all.where((ref) => !order.contains(ref))];
  }
}

abstract final class PlanResolver {
  /// Without the archived items.
  static Plan planAt(UserState state, LocalDate date) => Plan({
    for (final item in state.planItems)
      if (!item.isArchived) item.id: ?item.at(date),
  });

  /// [current] with the deviations of the everyday spending and of the line.
  static Plan ofPeriod(UserState state, LocalDate today) {
    final plan = current(state, today);

    return Plan({
      for (final MapEntry(key: id, value: data) in plan.items.entries)
        id: switch (data) {
          EverydaySpending(:final amount) => EverydaySpending(
            _changed(state, id, amount),
          ),
          PeopleLine(:final amount) => PeopleLine(_changed(state, id, amount)),
          _ => data,
        },
    });
  }

  static Money _changed(UserState state, String itemId, Money amount) =>
      switch (PeriodCalendar.deviationOf(state, itemId)?.change) {
        Skip() => Money(0, state.currency),
        SetAmount(:final amount) => amount,
        _ => amount,
      };

  /// The plan of the open period.
  static Plan current(UserState state, LocalDate today) =>
      planAt(state, dayOf(state, today));

  /// The day whose plan the open period has. Until its next payout is confirmed,
  /// that is the day before the payout.
  static LocalDate dayOf(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final next = period?.nextExpectedDate;
    final date = next == null || today.compareTo(next) < 0
        ? today
        : dayBefore(next);

    return period != null && date.compareTo(period.start) < 0
        ? period.start
        : date;
  }
}
