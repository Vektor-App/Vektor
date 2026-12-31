import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/account.dart';
import 'package:vektor_app/src/local/settings.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  Settings read({
    String? currency = 'EUR',
    String? timeZone = 'Europe/Berlin',
    int? threshold = 20000,
    String step = 'done',
    Object? language = 'ru',
    List<String> modules = const [],
    String? second,
    int? secondThreshold,
  }) => Settings.fromJson({
    'login': 'alex',
    'language': language,
    'primary_currency': currency,
    'second_currency': second,
    'time_zone': timeZone,
    'threshold_primary': threshold,
    'threshold_second': secondThreshold,
    'modules': modules,
    'setup_step': step,
  });

  test('reads the row of a user', () {
    final settings = read();

    expect(settings.language, Language.ru);
    expect(settings.threshold, Money(20000, currencies['EUR']!));
    expect(settings.timeZone, 'Europe/Berlin');
  });

  test('a module that this version does not know is not on', () {
    expect(read().hasDebts, isFalse);
    final settings = read(modules: ['debts', 'pets', 'scenarios']);

    expect(settings.modules, {Module.debts, Module.scenarios});
    expect(settings.hasDebts, isTrue);
  });

  test('AC-133: the second currency stays while its module is off', () {
    const crowns = Account(
      id: 'crowns',
      name: 'Crowns',
      type: AccountType.everyday,
      isPrimary: false,
      isArchived: false,
    );
    final off = read(second: 'CZK', secondThreshold: 500000);
    expect(off.hasSecondCurrency, isFalse);
    expect(off.second, isNull);
    expect(off.currencyOf(crowns), currencies['CZK']);

    final on = read(
      second: 'CZK',
      secondThreshold: 500000,
      modules: ['secondCurrency'],
    );
    expect(on.hasSecondCurrency, isTrue);
    expect(on.second?.threshold, Money(500000, currencies['CZK']!));
    expect(on.currencyOf(null), currencies['EUR']);
    expect(on.thresholdIn(currencies['CZK']!)?.minor, 500000);
    expect(on.thresholdIn(currencies['EUR']!)?.minor, 20000);

    // The module is nothing without the currency.
    expect(read(modules: ['secondCurrency']).hasSecondCurrency, isFalse);
  });

  test('a language that this version does not know is none', () {
    final settings = read(language: 'pl');

    expect(settings.language, isNull);
    expect(settings.timeZone, 'Europe/Berlin');
    expect(read(language: 'uk').language, Language.uk);
  });

  test('a value of a newer server makes the row unreadable', () {
    expect(() => read(step: 'pets'), throwsFormatException);
    expect(() => read(currency: 'ZZZ'), throwsFormatException);
  });

  test('the setup goes on with the first step that is not done', () {
    for (final (settings, step) in [
      (read(currency: null, timeZone: null, step: 'language'), 'language'),
      (read(step: 'modules'), 'modules'),
      (read(step: 'accounts', threshold: null), 'accounts'),
      (read(step: 'threshold', threshold: null), 'threshold'),
      (read(step: 'income'), 'income'),
      (read(step: 'notifications'), 'notifications'),
      (read(), 'done'),
      // It cannot end without them.
      (read(step: 'income', currency: null), 'language'),
      (read(step: 'income', timeZone: null), 'language'),
      (read(step: 'income', threshold: null), 'threshold'),
      (read(step: 'notifications', threshold: null), 'threshold'),
    ]) {
      expect(settings.openStep.name, step);
    }
  });
}
