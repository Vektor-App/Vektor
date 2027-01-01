import 'package:vektor_core/vektor_core.dart';

import '../../engine/scenario_planner.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../limits.dart';
import '../../store/scenario_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';
import 'plan.dart';

/// The what-if scenarios (UC-19). Only "apply" changes the plan.
class ScenariosHandler implements CommandHandler {
  ScenariosHandler(Clock clock, this._random)
    : _plan = PlanHandler(clock, _random);

  final RandomSource _random;
  final PlanHandler _plan;

  @override
  Future<Object?> handle(ScopedDb db, Command command) async {
    if (!(await loadSettings(db)).modules.contains(Module.scenarios)) {
      throw DomainError.moduleDisabled(Module.scenarios);
    }

    return switch (command) {
      SaveScenario() => _save(db, command),
      ToggleScenario(:final scenarioId, :final enabled) => _toggle(
        db,
        scenarioId,
        isEnabled: enabled,
      ),
      DeleteScenario(:final scenarioId) => _delete(db, scenarioId),
      ApplyScenario() => _apply(db, command),
      _ => throw ArgumentError.value(command, 'command'),
    };
  }

  Future<Object?> _save(ScopedDb db, SaveScenario command) async {
    final SaveScenario(:scenarioId, :name, :changes) = command;

    if (scenarioId != null) {
      await _find(db, scenarioId);
    } else if (await countScenarios(db) >= maxScenarios) {
      throw DomainError.invalidPayload('payload');
    }

    final state = await StateLoader.load(db);

    // The currency or the time zone is not set yet.
    if (state == null) throw DomainError.invalidPayload('payload.changes');

    for (final (i, change) in changes.indexed) {
      _check(state, change, 'payload.changes[$i]');
    }

    final id = scenarioId ?? _random.uuid();
    await saveScenario(db, id, name: name, changes: changes);

    return {'scenarioId': id};
  }

  static Future<Object?> _toggle(
    ScopedDb db,
    String id, {
    required bool isEnabled,
  }) async {
    if (!await setScenarioEnabled(db, id, isEnabled: isEnabled)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return null;
  }

  static Future<Object?> _delete(ScopedDb db, String id) async {
    if (!await deleteScenario(db, id)) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    return null;
  }

  Future<Object?> _apply(ScopedDb db, ApplyScenario command) async {
    final ApplyScenario(:scenarioId, :reason) = command;
    final (:isEnabled, :changes) = await _find(db, scenarioId);

    // It may be applied already, by a device that this one does not know about.
    if (!isEnabled) throw DomainError.invalidPayload('payload.id');

    // Without the currency there is no scenario.
    final state = (await StateLoader.load(db))!;
    final start = state.openPeriod?.start;
    final commands = <Command>[];

    for (final change in changes) {
      final step = ScenarioPlanner.stepOf(state, change);
      if (step == null) continue;

      if (start != null && change.from.compareTo(start) < 0) {
        throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
      }

      final (:itemId, :from, :data) = step;
      commands.add(
        itemId == null
            ? AddPlanItem(
                command.id,
                data: data,
                effectiveFrom: from,
                reason: reason,
              )
            : RevisePlanItem(
                command.id,
                itemId: itemId,
                data: data,
                effectiveFrom: from,
                reason: reason,
              ),
      );
    }

    await _plan.handleAll(db, state, commands);

    return _toggle(db, scenarioId, isEnabled: false);
  }

  static Future<({bool isEnabled, List<ScenarioChange> changes})> _find(
    ScopedDb db,
    String id,
  ) async =>
      await findScenario(db, id) ??
      (throw const DomainError(DomainErrorCode.notFound));

  /// What the codec cannot know. An item that is deleted or archived is fine:
  /// the change is not applicable then.
  static void _check(UserState state, ScenarioChange change, String at) {
    final amounts = switch (change) {
      IncomeChange(:final usual, :final cautious) => [
        ('usual', usual.amount()),
        ('cautious', cautious.amount()),
      ],
      ExtraExpense(:final amount) ||
      ContributionChange(:final amount) ||
      PlanAmountChange(:final amount) => [('amount', amount)],
    };

    for (final (field, amount) in amounts) {
      if (amount.currency != state.currency) {
        throw DomainError.invalidPayload('$at.$field');
      }
    }

    final (id, field) = switch (change) {
      ContributionChange(:final target) => (target.itemId, 'target'),
      PlanAmountChange(:final itemId) => (itemId, 'itemId'),
      _ => (null, null),
    };
    if (id == null) return;

    final item = state.planItems.where((item) => item.id == id).firstOrNull;
    if (item == null) throw const DomainError(DomainErrorCode.notFound);

    final isFitting = switch (item.made.firstOrNull?.data) {
      // Its creation is undone.
      null => true,
      Goal() => change is ContributionChange,
      MandatoryPayment() ||
      YearlyEvent() ||
      EverydaySpending() => change is PlanAmountChange,
      _ => false,
    };
    if (!isFitting) throw DomainError.invalidPayload('$at.$field');
  }
}
