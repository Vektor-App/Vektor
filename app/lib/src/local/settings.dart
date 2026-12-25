import 'package:vektor_core/vektor_core.dart';

/// The row of `users` in the replica.
class Settings {
  const Settings({
    required this.language,
    required this.primaryCurrency,
    required this.timeZone,
    required this.threshold,
    required this.setupStep,
    this.secondCurrency,
  });

  /// Throws an [Exception] if the row cannot be read.
  factory Settings.fromJson(Map<String, Object?> json) {
    final currency = switch (json['primary_currency']) {
      null => null,
      final code => currencies[code] ?? (throw _notSettings),
    };

    return Settings(
      language: switch (json['language']) {
        null => null,
        final name => _byName(Language.values, name),
      },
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
      secondCurrency: currencies[json['second_currency']],
    );
  }

  /// Null until the first step of the setup is saved.
  final Language? language;
  final Currency? primaryCurrency;

  /// Null while the module is off.
  final Currency? secondCurrency;
  final String? timeZone;

  /// From this amount a transaction is large.
  final Money? threshold;
  final SetupStep setupStep;

  /// The step that the setup goes on with. It cannot end without the currency,
  /// the time zone and the threshold.
  SetupStep get openStep {
    if (primaryCurrency == null || timeZone == null) return SetupStep.language;

    return switch (setupStep) {
      // Its switches come with their modules.
      SetupStep.modules => SetupStep.accounts,
      SetupStep.income ||
      SetupStep.notifications when threshold == null => SetupStep.threshold,
      // Only for the notifications of an Android phone.
      SetupStep.notifications => SetupStep.income,
      final step => step,
    };
  }
}

const _notSettings = FormatException('Not settings');

T _byName<T extends Enum>(List<T> values, Object? name) =>
    values.where((value) => value.name == name).firstOrNull ??
    (throw _notSettings);
