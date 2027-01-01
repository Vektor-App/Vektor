import 'package:vektor_core/vektor_core.dart';

import 'can_spend_calculator.dart';
import 'forecaster.dart';
import 'user_state.dart';

/// What a change of a scenario does to the plan: the next version of an item, or
/// a new one without [itemId].
typedef ScenarioStep = ({String? itemId, LocalDate from, PlanItemData data});

/// The what-if scenarios (UC-19). The layer and "apply" go by the same steps, so
/// the plan gets what the layer has shown.
abstract final class ScenarioPlanner {
  /// Null when [change] is not applicable. An item that starts later changes
  /// from its start on.
  static ScenarioStep? stepOf(UserState state, ScenarioChange change) {
    final step = _stepOf(state, change);

    return step != null && _isOnActiveAccount(state, step.data) ? step : null;
  }

  /// A version of the plan is never on an archived account. An item can have
  /// been on one before it has moved to another.
  static bool _isOnActiveAccount(UserState state, PlanItemData data) =>
      switch (data) {
        MandatoryPayment(:final accountId) ||
        Goal(:final accountId) ||
        Cushion(
          :final accountId,
        ) => state.activeAccounts.any((account) => account.id == accountId),
        _ => true,
      };

  static ScenarioStep? _stepOf(UserState state, ScenarioChange change) {
    final from = change.from;

    return switch (change) {
      IncomeChange(:final usual, :final cautious) => _revise(
        state,
        from,
        (_, data) => data is ExpectedIncome
            ? ExpectedIncome(usual: usual, cautious: cautious)
            : null,
      ),
      ContributionChange(:final target, :final amount) => _revise(
        state,
        from,
        (id, data) => switch (data) {
          Cushion(:final accountId, :final size)
              when target == SavingsTarget.cushion =>
            Cushion(accountId: accountId, size: size, contribution: amount),
          Goal(
            kind: GoalKind.asap,
            :final name,
            :final accountId,
            target: final size,
          )
              when id == target.itemId =>
            Goal(
              name: name,
              accountId: accountId,
              kind: GoalKind.asap,
              target: size,
              contribution: amount,
            ),
          _ => null,
        },
      ),
      PlanAmountChange(:final itemId, :final amount) => _revise(
        state,
        from,
        (id, data) => id == itemId ? _withAmount(data, amount) : null,
      ),
      ExtraExpense(:final name, :final amount, repeat: ExpenseRepeat.once) => (
        itemId: null,
        from: from,
        data: YearlyEvent(
          name: name,
          date: from,
          amount: amount,
          repeats: false,
        ),
      ),
      ExtraExpense(:final name, :final amount) => switch (_revise(
        state,
        from,
        (_, data) => data is IncomeSchedule ? data : null,
      )?.data) {
        IncomeSchedule(:final accountId) => (
          itemId: null,
          from: from,
          data: MandatoryPayment(
            name: name,
            amount: amount,
            frequency: EveryPeriod(from.day),
            accountId: accountId,
            from: from,
          ),
        ),
        _ => null,
      },
    };
  }

  /// The forecast that the user would have after "apply" now.
  static ScenarioLayer layer(UserState state, Scenario scenario, DateTime now) {
    final Scenario(:id, :name, :changes) = scenario;
    final steps = [for (final change in changes) stepOf(state, change)];
    final notApplicable = [
      for (final (i, step) in steps.indexed)
        if (step == null) i,
    ];
    var changed = state;

    for (final (i, step) in steps.indexed) {
      if (step != null) changed = _with(changed, step, newId: '$id $i');
    }

    try {
      final today = state.timeZone.dateOf(now);
      final (payouts, savings) = Forecaster.forecast(
        changed,
        CanSpendCalculator.compute(changed, now),
        Forecaster.everydayLeft(changed, today),
        today,
      );

      return ScenarioLayer(
        scenarioId: id,
        name: name,
        payouts: [
          for (final (i, PayoutView(:freeBalance)) in payouts.indexed)
            LayerPayout(i + 1, freeBalance),
        ],
        goalDates: [
          for (final SavingsView(:target, :forecast) in savings)
            if (forecast case ForecastDates(:final usual, :final cautious))
              LayerDates(target, usual: usual, cautious: cautious),
        ],
        notApplicable: notApplicable,
      );
    } on MoneyOutOfRange {
      // A scenario never takes the other numbers away.
      return ScenarioLayer(
        scenarioId: id,
        name: name,
        notApplicable: notApplicable,
      );
    }
  }

  static UserState _with(
    UserState state,
    ScenarioStep step, {
    required String newId,
  }) {
    final item = state.planItems
        .where((item) => item.id == step.itemId)
        .firstOrNull;

    return state.withPlanItem(
      PlanItem(
        id: item?.id ?? newId,
        versions: [
          ...?item?.made,
          PlanVersion(
            id: newId,
            kind: item == null
                ? PlanVersionKind.added
                : PlanVersionKind.changed,
            effectiveFrom: step.from,
            data: step.data,
          ),
        ],
      ),
    );
  }

  /// The first item from [from] on whose content gets another one by [change].
  static ScenarioStep? _revise(
    UserState state,
    LocalDate from,
    PlanItemData? Function(String id, PlanItemData data) change,
  ) {
    final steps = <ScenarioStep>[];

    for (final PlanItem(:id, :isArchived, :versions, :at) in state.planItems) {
      if (isArchived || versions.isEmpty) continue;

      final start = versions.first.effectiveFrom;
      final date = start.compareTo(from) > 0 ? start : from;

      if (at(date) case final was?) {
        if (change(id, was) case final data?) {
          steps.add((itemId: id, from: date, data: data));
        }
      }
    }

    return (steps..sort((a, b) => a.from.compareTo(b.from))).firstOrNull;
  }

  static PlanItemData? _withAmount(PlanItemData data, Money amount) =>
      switch (data) {
        MandatoryPayment() => MandatoryPayment(
          name: data.name,
          amount: amount,
          frequency: data.frequency,
          accountId: data.accountId,
          from: data.from,
          to: data.to,
        ),
        YearlyEvent() => YearlyEvent(
          name: data.name,
          date: data.date,
          month: data.month,
          amount: amount,
          repeats: data.repeats,
        ),
        EverydaySpending() => EverydaySpending(amount),
        _ => null,
      };
}
