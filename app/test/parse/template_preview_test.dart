import 'package:test/test.dart';
import 'package:vektor_app/src/parse/own_words.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/parse/template_preview.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;
final _uah = currencies['UAH']!;

SamplePreview _preview(
  NotificationTemplate template,
  String text, [
  List<Currency>? currencies,
]) => previewSample(template, text, currencies ?? [_eur]);

NotificationTemplate _allowing(
  NotificationTemplate template,
  List<String> words,
) =>
    Template.fromJson({...template.toJson(), 'knownWords': words})
        as NotificationTemplate;

void main() {
  test('S-18 the preview marks what is recognized', () {
    const text = 'Purchase 23.60 EUR at Grocery Store.\nAvailable 1,684.20 EUR';
    final preview = _preview(TemplateDraft.fromText(text), text);

    expect(preview.parsed?.amount.minor, -2360);
    expect(preview.reason, isNull);
    expect(
      [
        for (final (:start, :end) in preview.marks)
          preview.text.substring(start, end),
      ],
      ['23.60 EUR', 'Grocery Store', '1,684.20 EUR'],
    );
  });

  test('S-18 the preview says why a text is not recognized', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>\d[\d.,]*)',
      expenseIf: 'purchase',
      incomeIf: 'refund',
      skipIf: 'lottery',
    );

    for (final (text, reason) in [
      ('Lottery 5.00', UnreadReason.skipped),
      ('Purchase 5.00 ${'a' * 2000}', UnreadReason.tooLong),
      ('Purchase 5.00 declined', UnreadReason.notDone),
      ('Hello', UnreadReason.noAmount),
      ('Purchase 5.00 merci', UnreadReason.unknownWords),
      ('Purchase 5.00. Fee 1.00', UnreadReason.otherNumbers),
      ('Purchase 5.00 USD', UnreadReason.otherCurrency),
      ('Transfer 5.00', UnreadReason.noSign),
      ('Purchase 0.00', UnreadReason.unclear),
      ('Purchase 5.00. Left', UnreadReason.unclear),
    ]) {
      final preview = _preview(template, text);

      expect(preview.reason, reason, reason: text);
      expect(preview.parsed, isNull, reason: text);
    }

    expect(_preview(template, 'Purchase 5.00 declined').word, 'declin');
    expect(_preview(template, 'Purchase 5.00 merci').words, ['merci']);
  });

  test('without a draft every number is tried, and nothing is guessed', () {
    final template = TemplateDraft.anyNumber(package: 'com.example.bank');

    expect(TemplateValidator.validate(template), isEmpty);
    for (final (text, reason) in [
      ('Purchase 5.00. Fee 1.00', UnreadReason.otherNumbers),
      ('Purchase 5.00 declined', UnreadReason.notDone),
      ('Hello', UnreadReason.noAmount),
      ('Purchase 5.00 to 9.00', UnreadReason.otherNumbers),
    ]) {
      expect(TemplateDraft.fromText(text).amount, isEmpty, reason: text);
      expect(_preview(template, text).reason, reason, reason: text);
    }
    expect(_preview(template, 'Purchase 5.00').parsed?.amount.minor, -500);
  });

  test('without a sign the words that say nothing can be explained', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>\d[\d.,]*)',
    );

    for (final (text, words) in [
      ('Transfer 5.00. Card, transfer', ['Transfer', 'Card']),
      // Both signs, or a sign that the template does not name.
      ('Purchase 5.00. Refund. Card', <String>[]),
      ('Purchase 5.00. Card', ['Card']),
    ]) {
      final preview = _preview(template, text);

      expect(preview.reason, UnreadReason.noSign, reason: text);
      expect(preview.words, words, reason: text);
    }
  });

  test('an account in another currency reads its own texts', () {
    const text = 'Оплата 250.00 грн';
    final template = TemplateDraft.fromText(text);

    expect(
      _preview(template, text, [_eur, _uah]).parsed?.amount.currency,
      _uah,
    );
    expect(_preview(template, text).reason, UnreadReason.otherCurrency);
  });

  group('the mark of the shop', () {
    for (final (text, shop) in [
      ('Purchase 5.00 EUR, Grocery store', 'Grocery store'),
      ('Purchase 5.00 EUR grocery store', 'grocery store'),
      ('Purchase 5.00 EUR\nGrocery store', 'Grocery store'),
      ('Purchase 5.00 EUR. Grocery store. Balance 95.00 EUR', 'Grocery store'),
      ('Grocery store\nPurchase 5.00 EUR', 'Grocery store'),
      ('Grocery store. Purchase 5.00 EUR', 'Grocery store'),
      ('Лавка у дома\n−5,00 €\nБаланс 95,00 €', 'Лавка у дома'),
    ]) {
      test('is offered and read: $text', () {
        final draft = TemplateDraft.fromText(text, package: 'com.example.bank');
        final before = _preview(draft, text);
        expect(before.reason, UnreadReason.unknownWords);
        expect(before.shop?.name, shop);

        final marked = before.shop!.template;
        final after = _preview(marked, text);

        expect(marked.merchantInAnyCase, isTrue);
        expect(TemplateValidator.validate(marked), isEmpty);
        expect(after.parsed?.merchant, shop);
        expect(after.parsed?.amount.minor, -500);
        expect(after.shop, isNull);
        // Of every shop there, not only of this one.
        final other = text.replaceFirst(shop, 'Corner bakery');
        expect(_preview(marked, other).parsed?.merchant, 'Corner bakery');
        // Without the mark the same rule does not read it.
        final unmarked = Template.fromJson(
          {...marked.toJson()}..remove('merchantInAnyCase'),
        ) as NotificationTemplate;
        expect(_preview(unmarked, text).parsed, isNull);
      });
    }

    test('no name of a shop gets into the template', () {
      const text = 'Purchase 5.00 EUR, Anna sample';
      final marked = _preview(
        TemplateDraft.fromText(text),
        text,
      ).shop!.template;

      expect('${marked.toJson()}', isNot(contains('Anna')));
      expect('${marked.toJson()}', isNot(contains('sample')));
    });

    test('is not offered where a name cannot be told from other words', () {
      for (final text in [
        'Nouvel purchase 5.00 EUR',
        'Purchase merci 5.00 EUR',
        'Purchase 5.00 EUR at grocery store',
      ]) {
        final preview = _preview(TemplateDraft.fromText(text), text);

        expect(preview.reason, UnreadReason.unknownWords, reason: text);
        expect(preview.shop, isNull, reason: text);
      }
    });

    test('a refusal that the app knows still stops the reading', () {
      const text = 'Purchase 5.00 EUR, Grocery store';
      final marked = _preview(
        TemplateDraft.fromText(text),
        text,
      ).shop!.template;

      for (final word in ['Declined', 'Cancelled', 'Отклонено', 'Odmowa']) {
        expect(
          _preview(marked, 'Purchase 5.00 EUR, $word').reason,
          UnreadReason.notDone,
          reason: word,
        );
      }
      // Elsewhere in the text an unknown word is not a shop.
      for (final text in [
        'Purchase someday 5.00 EUR',
        'Someday purchase 5.00 EUR',
        'Purchase 5.00 EUR at shop someday',
      ]) {
        expect(
          _preview(marked, text).reason,
          UnreadReason.unknownWords,
          reason: text,
        );
      }
    });

    test('is only for the marked places, whatever the rule says', () {
      for (final (rule, text) in [
        ('purchase (?<merchant>.+)', 'Purchase someday 5.00 EUR'),
        ('^(?<merchant>.+)', 'Someday purchase 5.00 EUR'),
        ('approved (?<merchant>.+)', 'Purchase 5.00 EUR approved someday'),
        (
          'balance [^ ]+ EUR (?<merchant>.+)',
          'Purchase 5.00 EUR. Balance 95.00 EUR someday',
        ),
      ]) {
        final draft = TemplateDraft.fromText('Purchase 5.00 EUR');
        final template = Template.fromJson({
          ...draft.toJson(),
          'merchant': rule,
          'merchantInAnyCase': true,
        }) as NotificationTemplate;

        expect(
          _preview(template, text).reason,
          UnreadReason.unknownWords,
          reason: text,
        );
      }
    });

    test('an allowed word reads only this shop', () {
      const text = 'Purchase 5.00 EUR, Grocery';
      final allowed = _allowing(TemplateDraft.fromText(text), ['Grocery']);

      expect(_preview(allowed, text).parsed?.amount.minor, -500);
      expect(
        _preview(allowed, 'Purchase 5.00 EUR, Bakery').reason,
        UnreadReason.unknownWords,
      );
    });
  });

  test('S-18 words that contradict each other are named', () {
    const text = 'Списание 23,60 EUR Карта *1234 Пятёрочка Баланс 100,00 EUR';
    final draft = TemplateDraft.fromText(text);
    expect(_preview(draft, text).words, ['Пятёрочка']);

    final preview = _preview(
      OwnWords.add(draft, 'Пятёрочка', WordMeaning.income),
      text,
    );
    expect(preview.reason, UnreadReason.contradiction);
    expect((preview.expense, preview.income), ('Списание', 'Пятёрочка'));
    // None of the others would help.
    expect(preview.words, isEmpty);
    expect(SamplePreview.fromJson(preview.toJson()).toJson(), preview.toJson());

    final other = _preview(
      OwnWords.add(
        TemplateDraft.fromText('Refund 5.00 EUR Merci'),
        'Merci',
        WordMeaning.expense,
      ),
      'Refund 5.00 EUR Merci',
    );
    expect((other.expense, other.income), ('Merci', 'Refund'));
  });
}
