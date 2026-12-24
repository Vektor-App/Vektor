import 'package:vektor_core/vektor_core.dart';

import '../../store/account_store.dart';
import '../../store/scoped_db.dart';
import '../../store/settings_store.dart';
import '../command_handler.dart';

class SettingsHandler implements CommandHandler<UpdateSettings> {
  const SettingsHandler();

  @override
  Future<Object?> handle(ScopedDb db, UpdateSettings command) async {
    final timeZone = command.timeZone;

    if (timeZone != null && !await isTimeZone(db, timeZone)) {
      throw DomainError.invalidPayload('payload.timeZone');
    }

    await _checkCurrencies(db, command);

    await updateSettings(
      db,
      language: command.language?.name,
      timeZone: timeZone,
      primaryCurrency: command.primaryCurrency?.code,
      secondCurrency: command.secondCurrency?.code,
      thresholdPrimary: command.thresholds?.primary.minor,
      thresholdSecond: command.thresholds?.second?.minor,
      modules: command.modules?.map((module) => module.name).toList(),
      setupStep: command.setupStep?.name,
    );

    return null;
  }

  /// The currencies and thresholds as they will be after the command.
  Future<void> _checkCurrencies(ScopedDb db, UpdateSettings command) async {
    final current = await loadSettings(db);
    final thresholds = command.thresholds;
    final primary = command.primaryCurrency?.code ?? current.primaryCurrency;
    final second = command.secondCurrency?.code ?? current.secondCurrency;
    final isPrimaryChanged = primary != current.primaryCurrency;
    final isSecondChanged = second != current.secondCurrency;
    final hasSecondCurrency =
        command.modules?.contains(Module.secondCurrency) ??
        current.hasSecondCurrency;

    // It is null when only the second one was set so far.
    if (isPrimaryChanged &&
        current.primaryCurrency != null &&
        await hasAccounts(db)) {
      throw DomainError.invalidPayload('payload.primaryCurrency');
    }

    if (isSecondChanged) {
      if (!hasSecondCurrency) {
        throw const DomainError(DomainErrorCode.secondCurrencyModuleOff);
      }

      if (await hasAccounts(db, currencyRole: CurrencyRole.second.name)) {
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
