import 'package:vektor_core/vektor_core.dart';

import 'account.dart';

/// The row of `users` in the replica.
class Settings {
  const Settings({
    required this.language,
    required this.primaryCurrency,
    required this.timeZone,
    required this.threshold,
    required this.setupStep,
    this.secondCurrency,
    this.secondThreshold,
    this.modules = const {},
  });

  /// Throws an [Exception] if the row cannot be read.
  factory Settings.fromJson(Map<String, Object?> json) {
    final currency = switch (json['primary_currency']) {
      null => null,
      final code => currencies[code] ?? (throw _notSettings),
    };
    final secondCurrency = currencies[json['second_currency']];

    return Settings(
      language: Language.values.asNameMap()[json['language']],
      primaryCurrency: currency,
      timeZone: switch (json['time_zone']) {
        final String? name => name,
        _ => throw _notSettings,
      },
      threshold: switch (json['threshold_primary']) {
        final int minor when currency != null => Money(minor, currency),
        _ => null,
      },
      setupStep: _byName(SetupStep.values, json['setup_step']),
      secondCurrency: secondCurrency,
      secondThreshold: switch (json['threshold_second']) {
        final int minor when secondCurrency != null => Money(
          minor,
          secondCurrency,
        ),
        _ => null,
      },
      modules: switch (json['modules']) {
        final List<Object?> names => {
          for (final module in Module.values)
            if (names.contains(module.name)) module,
        },
        _ => const {},
      },
    );
  }

  /// Null until the first step of the setup is saved, and for a language that
  /// this version does not know: then it is the one of the device.
  final Language? language;
  final Currency? primaryCurrency;

  /// Null until it is chosen. It stays while its module is off, see
  /// [hasSecondCurrency].
  final Currency? secondCurrency;

  /// The [threshold] in it. Null: nothing in it is large.
  final Money? secondThreshold;

  /// The optional parts of the app that are on (UC-24).
  final Set<Module> modules;
  final String? timeZone;

  /// From this amount a transaction in the primary currency is large.
  final Money? threshold;
  final SetupStep setupStep;

  /// With people outside the app (UC-20).
  bool get hasDebts => modules.contains(Module.debts);

  /// Its accounts and the exchanges (UC-21).
  bool get hasSecondCurrency =>
      modules.contains(Module.secondCurrency) && secondCurrency != null;

  /// With other users of the server (UC-22).
  bool get hasSharedExpenses => modules.contains(Module.sharedExpenses);

  /// What if something in the plan changes (UC-19).
  bool get hasScenarios => modules.contains(Module.scenarios);

  /// Null while its module is off.
  ({Currency currency, Money? threshold})? get second => hasSecondCurrency
      ? (currency: secondCurrency!, threshold: secondThreshold)
      : null;

  /// Of the money on [account]. Of an unknown one it is the primary one.
  Currency? currencyOf(Account? account) =>
      account?.isPrimary ?? true ? primaryCurrency : secondCurrency;

  /// What is in [currency] is not shown while its module is off (UC-24).
  bool hides(Currency currency) =>
      !hasSecondCurrency && currency == secondCurrency;

  /// Whether a transaction in [currency] says which one that is: the primary one
  /// does so only next to the other one, in an exchange.
  bool showsCode(Currency currency, Assignment? purpose) =>
      hasSecondCurrency && (currency == secondCurrency || purpose is Exchange);

  /// The [threshold] for the transactions in [currency].
  Money? thresholdIn(Currency currency) =>
      currency == secondCurrency ? secondThreshold : threshold;

  /// The step that the setup goes on with. It cannot end without the currency,
  /// the time zone and the threshold.
  SetupStep get openStep {
    if (primaryCurrency == null || timeZone == null) return SetupStep.language;

    return switch (setupStep) {
      SetupStep.income ||
      SetupStep.notifications when threshold == null => SetupStep.threshold,
      final step => step,
    };
  }
}

const _notSettings = FormatException('Not settings');

T _byName<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull ??
    (throw _notSettings);
