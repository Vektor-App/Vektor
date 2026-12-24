import 'package:vektor_core/vektor_core.dart';

import 'period_calendar.dart';
import 'user_state.dart';

/// The plan on one date.
class Plan {
  const Plan(this.items);

  /// By the id of the plan item.
  final Map<String, PlanItemData> items;

  IncomeSchedule? get schedule =>
      items.values.whereType<IncomeSchedule>().firstOrNull;

  ExpectedIncome? get income =>
      items.values.whereType<ExpectedIncome>().firstOrNull;

  PeopleLine? get line => items.values.whereType<PeopleLine>().firstOrNull;

  String? get reserveAccountId =>
      items.values.whereType<ReserveAccount>().firstOrNull?.accountId;
}

abstract final class PlanResolver {
  /// Without the archived items.
  static Plan planAt(UserState state, LocalDate date) => Plan({
    for (final item in state.planItems)
      if (!item.isArchived) item.id: ?item.at(date),
  });

  /// The plan of the open period. Until its next payout is confirmed, that is
  /// the plan of the day before the payout.
  static Plan current(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final next = period?.nextExpectedDate;
    final date = next == null || today.compareTo(next) < 0
        ? today
        : dayBefore(next);

    return planAt(
      state,
      period != null && date.compareTo(period.start) < 0 ? period.start : date,
    );
  }
}
