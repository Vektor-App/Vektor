import 'package:test/test.dart';
import 'package:vektor_app/src/parse/bank_words.dart';
import 'package:vektor_app/src/parse/own_words.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/parse/template_preview.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;

void main() {
  int? read(NotificationTemplate template, String text) =>
      previewSample(template, text, [_eur]).parsed?.amount.minor;

  const text = 'Bizum 5.00 EUR';
  final draft = TemplateDraft.fromText(text, package: 'com.bank');

  test('a word says what the user has said', () {
    expect(read(draft, text), isNull);

    for (final (meaning, minor) in [
      (WordMeaning.expense, -500),
      (WordMeaning.income, 500),
      (WordMeaning.nothing, null),
    ]) {
      final template = OwnWords.add(draft, 'Bizum', meaning);

      expect(OwnWords.of(template), [(text: 'Bizum', meaning: meaning)]);
      expect(read(template, text), minor, reason: '$meaning');
      expect(TemplateValidator.validate(template), isEmpty);
    }
  });

  test('the words of the app still work next to it', () {
    final template = OwnWords.add(draft, 'Bizum', WordMeaning.income);

    expect(read(template, 'Purchase 7.00 EUR'), -700);
    expect(read(template, 'Refund 7.00 EUR'), 700);
    // Now they say the opposite.
    expect(read(template, 'Purchase 7.00 EUR. Bizum'), isNull);
  });

  test('another meaning takes the place of the first one', () {
    final template = OwnWords.add(
      OwnWords.add(draft, 'Bizum', WordMeaning.income),
      'bizum',
      WordMeaning.expense,
    );

    expect(OwnWords.of(template), [
      (text: 'bizum', meaning: WordMeaning.expense),
    ]);
    expect(read(template, text), -500);
  });

  test('a word that is taken away leaves nothing of itself', () {
    final purchase = TemplateDraft.fromText('Purchase 5.00 EUR');
    var template = purchase;
    for (final (word, meaning) in [
      ("d'accord", WordMeaning.expense),
      ('Bizum', WordMeaning.expense),
      ('Merci', WordMeaning.income),
    ]) {
      template = OwnWords.add(template, word, meaning);
    }

    expect(OwnWords.of(template), hasLength(3));
    expect(OwnWords.without(template).toJson(), purchase.toJson());
    for (final word in ['Merci', 'BIZUM', "d'accord"]) {
      template = OwnWords.remove(template, word);
    }
    expect(template.toJson(), purchase.toJson());
  });

  test('a rule that is written by hand stays', () {
    const byHand = NotificationTemplate(
      package: 'com.bank',
      amount: r'(?<amount>\d+)',
      expenseIf: 'kauf|zahlung',
      incomeIf: r'\b(?:plus)\b',
    );

    final template = OwnWords.add(byHand, 'Bizum', WordMeaning.expense);

    expect(template.expenseIf, r'kauf|zahlung|\b(?:Bizum)\b');
    expect(template.incomeIf, r'\b(?:plus)\b');
    expect(OwnWords.without(template).toJson(), byHand.toJson());
  });

  NotificationTemplate byHand({
    String? expenseIf,
    String? incomeIf,
    String? holdIf,
    String? merchant,
    List<String> words = const ['Anna'],
  }) => NotificationTemplate(
    package: 'com.bank',
    amount: r'(?<amount>\d+)',
    expenseIf: expenseIf,
    incomeIf: incomeIf,
    holdIf: holdIf,
    merchant: merchant,
    knownWords: words,
  );

  test('an end of a rule that only looks like own words stays', () {
    final template = byHand(expenseIf: r'kauf|\b(?:Bizum|zahlung)\b');

    expect(OwnWords.of(template), [
      (text: 'Anna', meaning: WordMeaning.nothing),
    ]);
    expect(
      OwnWords.remove(template, 'Anna').expenseIf,
      r'kauf|\b(?:Bizum|zahlung)\b',
    );
  });

  test('another word next to an own one stays', () {
    final template = byHand(expenseIf: r'kauf|\b(?:Anna|zahlung)\b');

    expect(OwnWords.of(template), [
      (text: 'Anna', meaning: WordMeaning.expense),
    ]);
    expect(OwnWords.without(template).expenseIf, r'kauf|\b(?:zahlung)\b');
    final changed = OwnWords.add(template, 'Anna', WordMeaning.income);
    expect(changed.expenseIf, r'kauf|\b(?:zahlung)\b');
    expect(changed.incomeIf, endsWith(r'|\b(?:Anna)\b'));
  });

  test('S-18 an own word does not go to another user from any rule', () {
    for (final (template, clean) in [
      (byHand(holdIf: 'pending|anna'), byHand(holdIf: 'pending', words: [])),
      (byHand(holdIf: 'for ANNA'), byHand(words: [])),
      (byHand(incomeIf: 'plus|Anna'), byHand(incomeIf: 'plus', words: [])),
      // A part of another word is not the word.
      (byHand(holdIf: 'Annabel'), byHand(holdIf: 'Annabel', words: [])),
    ]) {
      final portable = OwnWords.without(template);

      expect(portable.toJson(), clean.toJson());
      expect(OwnWords.leftIn(portable, of: template), isNull);
    }
  });

  test('S-18 an own word that cannot be taken out is named', () {
    for (final template in [
      byHand(merchant: r'\bAnna (?<merchant>.+)'),
      byHand(expenseIf: r'\s(?:kauf|Anna)\s'),
      byHand(incomeIf: r'plus \w+Anna\b'),
      byHand(holdIf: r"\bd'accord\b|x+", words: ["D'accord"]),
    ]) {
      expect(
        OwnWords.leftIn(OwnWords.without(template), of: template),
        template.knownWords.single,
      );
    }
    // The rules of the app itself have English words, such as "made" and "up".
    for (final word in ['made', 'You', 'have', 'out', 'topped', 'up']) {
      for (final meaning in WordMeaning.values) {
        final template = OwnWords.add(draft, word, meaning);
        final portable = OwnWords.without(template);

        expect(
          OwnWords.leftIn(portable, of: template),
          isNull,
          reason: '$word, $meaning',
        );
      }
    }
    expect(
      OwnWords.leftIn(
        byHand(expenseIf: '$expenseRule|kauf made'),
        of: byHand(words: ['made']),
      ),
      'made',
    );
    // The words of the banks are nobody's name.
    final known = OwnWords.add(
      TemplateDraft.fromText('Purchase 5.00 EUR'),
      'Card',
      WordMeaning.expense,
    );
    expect(OwnWords.leftIn(OwnWords.without(known), of: known), isNull);
  });
}
