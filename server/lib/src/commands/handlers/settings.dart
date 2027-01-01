import 'package:vektor_core/vektor_core.dart';

import '../../engine/period_calendar.dart';
import '../../engine/state_loader.dart';
import '../../engine/time_zone.dart';
import '../../store/account_store.dart';
import '../../store/debt_store.dart';
import '../../store/pair_store.dart';
import '../../store/period_store.dart';
import '../../store/plan_store.dart';
import '../../store/scenario_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';

class SettingsHandler implements CommandHandler<UpdateSettings> {
  SettingsHandler(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  @override
  Future<Object?> handle(ScopedDb db, UpdateSettings command) async {
    final timeZone = command.timeZone;

    // The engine has its own list of zones, and a new one can be missing there.
    if (timeZone != null &&
        !(TimeZone.isKnown(timeZone) && await isTimeZone(db, timeZone))) {
      throw DomainError.invalidPayload('payload.timeZone');
    }

    final current = await loadSettings(db);
    final modules = switch (command.module) {
      null => command.modules,
      (:final module, isOn: true) => {...current.modules, module},
      (:final module, isOn: false) => {...current.modules}..remove(module),
    };
    await _checkCurrencies(db, command, current, modules ?? current.modules);

    await updateSettings(
      db,
      language: command.language?.name,
      timeZone: timeZone,
      primaryCurrency: command.primaryCurrency?.code,
      secondCurrency: command.secondCurrency?.code,
      thresholdPrimary: command.thresholds?.primary.minor,
      thresholdSecond: command.thresholds?.second?.minor,
      modules: modules?.map((module) => module.name).toList(),
      setupStep: _laterStep(command, current)?.name,
    );

    if (command.setupStep == SetupStep.done) await _openInitialPeriod(db);

    return null;
  }

  /// Null when the setup is there already: a device that is behind does not take
  /// it back.
  SetupStep? _laterStep(UpdateSettings command, Settings current) {
    final step = command.setupStep;
    final saved = SetupStep.values.byName(current.setupStep);

    return step != null && step.index > saved.index ? step : null;
  }

  /// Only once: a repeated end of the setup changes no period.
  Future<void> _openInitialPeriod(ScopedDb db) async {
    final state = await StateLoader.load(db);

    if (state == null) throw DomainError.invalidPayload('payload.setupStep');

    if (state.periods.isNotEmpty) return;

    final today = state.timeZone.dateOf(_clock.now());

    await insertInitialPeriod(
      db,
      id: _random.uuid(),
      start: today,
      nextExpected: PeriodCalendar.firstPayout(state.planItems, today),
    );
  }

  /// The currencies and thresholds as they will be after the command, with
  /// these [modules].
  Future<void> _checkCurrencies(
    ScopedDb db,
    UpdateSettings command,
    Settings current,
    Set<Module> modules,
  ) async {
    final thresholds = command.thresholds;
    final primary = command.primaryCurrency?.code ?? current.primaryCurrency;
    final second = command.secondCurrency?.code ?? current.secondCurrency;
    final isPrimaryChanged = primary != current.primaryCurrency;
    final isSecondChanged = second != current.secondCurrency;

    // It is null when only the second one was set so far.
    if (isPrimaryChanged &&
        current.primaryCurrency != null &&
        (await hasAccounts(db) ||
            await hasPlanItems(db) ||
            await hasDebtRecords(db) ||
            await hasScenarios(db) ||
            await hasLedgers(db))) {
      throw DomainError.invalidPayload('payload.primaryCurrency');
    }

    if (isSecondChanged) {
      if (!modules.contains(Module.secondCurrency)) {
        throw const DomainError(DomainErrorCode.secondCurrencyModuleOff);
      }

      final old = current.secondCurrency;

      if (await hasAccounts(db, currencyRole: CurrencyRole.second.name) ||
          old != null && await hasActiveLedgerIn(db, old)) {
        throw DomainError.invalidPayload('payload.secondCurrency');
      }
    }

    if (primary != null && primary == second) {
      throw DomainError.invalidPayload(
        isSecondChanged ? 'payload.secondCurrency' : 'payload.primaryCurrency',
      );
    }

    if (thresholds != null && thresholds.primary.currency.code != primary) {
      throw DomainError.invalidPayload('payload.thresholds.primary');
    }

    if (thresholds?.second case final value?
        when value.currency.code != second) {
      throw DomainError.invalidPayload('payload.thresholds.second');
    }

    // The old amount would be read in the new currency.
    if (isPrimaryChanged &&
            current.thresholdPrimary != null &&
            thresholds == null ||
        isSecondChanged &&
            current.thresholdSecond != null &&
            thresholds?.second == null) {
      throw DomainError.invalidPayload('payload.thresholds');
    }
  }
}
