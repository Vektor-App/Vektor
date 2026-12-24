import 'package:vektor_core/vektor_core.dart';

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
}

abstract final class PlanResolver {
  /// Without the archived items.
  static Plan planAt(UserState state, LocalDate date) => Plan({
    for (final item in state.planItems)
      if (!item.isArchived) item.id: ?item.at(date),
  });
}
