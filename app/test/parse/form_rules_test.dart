import 'package:test/test.dart';
import 'package:vektor_app/src/parse/form_rules.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  test('the form shows every draft', () {
    for (final (text, before, after) in [
      (r'Purchase $23.60 at Shop. Balance $5.00', r'$', ''),
      ('Покупка 500 ₽. Баланс 100 ₽', '', '₽'),
      ('Purchase 5.00', '', ''),
    ]) {
      final template = TemplateDraft.fromText(text);

      for (final (group, rule) in [
        ('amount', template.amount),
        ('balance', template.balance!),
      ]) {
        final place = FormRules.readPlace(rule, group)!;

        expect(place, (before: before, after: after), reason: '$text: $rule');
        expect(
          FormRules.place(group, before: place.before, after: place.after),
          rule,
        );
      }
      expect(FormRules.readWords(template.holdIf), [
        'on hold',
        'pending',
        'холд',
      ]);
    }
  });

  test('what is typed is not a rule', () {
    final rule = FormRules.place('amount', before: 'Sum (*):', after: 'EUR.');

    expect(FormRules.readPlace(rule, 'amount'), (
      before: 'Sum (*):',
      after: 'EUR.',
    ));
    final match =
        ruleRegExp(rule).firstMatch('Sum (*): 5.00 EUR.') as RegExpMatch;
    expect(match.namedGroup('amount'), '5.00');
    expect(ruleRegExp(rule).hasMatch('Sum 5.00 EUR.'), isFalse);

    final words = FormRules.words(['a.b', 'c|d'])!;
    expect(ruleRegExp(words).hasMatch('axb'), isFalse);
    expect(FormRules.readWords(FormRules.words(['a.b', 'on hold'])), [
      'a.b',
      'on hold',
    ]);
  });

  test('a rule that is written by hand is not shown', () {
    for (final rule in [
      r'(?<amount>\d+)',
      r'[A-Z]+\s*' + FormRules.place('amount', before: '', after: ''),
      'EUR${FormRules.place('amount', before: '', after: '')}',
    ]) {
      expect(FormRules.readPlace(rule, 'amount'), isNull, reason: rule);
    }
    for (final rule in ['a.*b', r'\bcode\b', '(a|b)', 'a||b']) {
      expect(FormRules.readWords(rule), isNull, reason: rule);
    }
    expect(FormRules.readWords(null), isEmpty);
    expect(FormRules.words(const []), isNull);
  });
}
