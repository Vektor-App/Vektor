import 'package:flutter_test/flutter_test.dart';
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
  }) => Settings.fromJson({
    'login': 'alex',
    'language': language,
    'primary_currency': currency,
    'second_currency': null,
    'time_zone': timeZone,
    'threshold_primary': threshold,
    'threshold_second': null,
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

  test('a value of a newer server makes the row unreadable', () {
    expect(() => read(language: 'uk'), throwsFormatException);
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
