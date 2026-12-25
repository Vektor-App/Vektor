import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/bank_reading.dart';
import 'package:vektor_app/src/parse/notification_parser.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;

/// Made up: the banks, the shops, the names and the numbers.
const _samples = <(String text, int? amount, String? merchant, int? balance)>[
  (
    'Purchase 23.60 at Grocery Store. Available 1,684.20',
    -2360,
    'Grocery Store',
    168420,
  ),
  (
    'Card *4821: Purchase 23.60 EUR at Corner Cafe 24.\nBalance: 1,684.20 EUR',
    -2360,
    'Corner Cafe 24',
    168420,
  ),
  (
    'Списание 1\u00A0684,20 EUR в Лавка на Углу. Остаток 20\u00A0100,00 EUR',
    -168420,
    'Лавка на Углу',
    2010000,
  ),
  ('Зачисление 500,00 EUR. Доступно 1 200,50 EUR', 50000, null, 120050),
  ('Оплата 45,00 EUR 24.12.2026 12:45', -4500, null, null),
  ('24.12.2026 12:45 Card 4821 payment 45.00 EUR', -4500, null, null),
  ('Card −12.50 €, EXAMPLE SHOP', -1250, 'EXAMPLE SHOP', null),
  ('+300.00 EUR from Alex Example', 30000, 'Alex Example', null),
  (
    'Płatność 1 234,56 EUR w Sklep. Saldo 9 876,54 EUR',
    -123456,
    'Sklep',
    987654,
  ),
  ('Payment -€5.00', -500, null, null),
  (
    'Purchase 5.00 EUR, saldo po operacji 1\u00A0200,50 EUR',
    -500,
    null,
    120050,
  ),
  // The balance comes after the amount, without a mark between them.
  ('−5.00 EUR balance: 100.00 EUR', -500, null, 10000),
  ('−5.00 EUR LIDL Balance: 100.00 EUR', -500, 'LIDL', 10000),
  // The balance comes first, and the words before the amount are the same.
  ('Balance 1 684,20 EUR. −45,00 EUR', -4500, null, 168420),
  (
    'Balance of your main account now is 1,684.20 EUR. '
        'Transfer from your main account now is +45.00 EUR',
    4500,
    null,
    168420,
  ),
  (
    'Balance of your main account now is 1,684.20 EUR. '
        'Payment from your main account now is 45.00 EUR',
    -4500,
    null,
    168420,
  ),
];

const _unknown = <(String text, List<String> words)>[
  ('Payment 12.50 €. Example Shop', ['Example', 'Shop']),
  ('Achat -€5.00', ['Achat']),
  ('Prepaid account top-up 20.00 EUR', ['Prepaid']),
  ('Dear Alex Sample, you paid 12.00 EUR', ['Dear', 'Alex', 'Sample']),
];

void main() {
  for (final (text, amount, merchant, balance) in _samples) {
    test('reads its own text: ${text.replaceAll('\n', ' ')}', () {
      final template = TemplateDraft.fromText(text, package: 'com.example');
      final parsed = NotificationParser.parse(template, text, _eur);

      expect(TemplateValidator.validate(template), isEmpty);
      expect(parsed?.amount.minor, amount);
      expect(parsed?.merchant, merchant);
      expect(parsed?.balance?.minor, balance);
    });
  }

  test('the words that are not known are left for the user', () {
    for (final (text, words) in _unknown) {
      final template = TemplateDraft.fromText(text);

      expect(TemplateValidator.validate(template).map((e) => e.field), [
        'package',
      ]);
      expect(NotificationParser.parse(template, text, _eur), isNull);
      expect(NotificationParser.unknownWords(template, text), words);
      // Never by itself: it can be a name.
      expect(template.knownWords, isEmpty);
    }
  });

  test('reads the next text of the bank', () {
    final template = TemplateDraft.fromText(_samples[1].$1);

    for (final (text, amount, merchant, balance) in [
      (
        'Card *0007: Purchase 1,023.6 EUR at Book Shop.\nBalance: -5.00 EUR',
        -102360,
        'Book Shop',
        -500,
      ),
      (
        'Card *5555: Purchase 7 EUR at Tea.\nBalance: 12,345.67 EUR',
        -700,
        'Tea',
        1234567,
      ),
    ]) {
      final parsed = NotificationParser.parse(template, text, _eur);

      expect(parsed?.amount.minor, amount, reason: text);
      expect(parsed?.merchant, merchant, reason: text);
      expect(parsed?.balance?.minor, balance, reason: text);
    }
    // In another currency it would be another amount.
    expect(
      NotificationParser.parse(
        template,
        'Card *4821: Purchase 23.60 USD at Corner Cafe.',
        _eur,
      ),
      isNull,
    );
  });

  test('S-18a the sign that is not known is left for the user', () {
    for (final text in [
      // Words of both kinds.
      'Payment received: 500.00 EUR',
      'Zwrot za zakup 23,60 EUR',
      'Refund of your purchase 23.60 EUR',
      'Возврат: оплата 23,60 EUR',
      'Повернення: оплата 23,60 EUR',
      'Rückerstattung Kauf 23,60 EUR',
      // Another word around the known one.
      'Verkauf 100,00 EUR',
      'Предоплата 100,00 EUR',
      'Niezapłata 100,00 EUR',
      // No known word.
      'Przelew 500,00 EUR',
      'You got 500.00 EUR from Anna Nowak',
      'Jan Kowalski sent you 500.00 EUR',
      'Example Cafe - 5.00 EUR',
    ]) {
      final template = TemplateDraft.fromText(text, package: 'com.example');

      expect(TemplateValidator.validate(template), isEmpty, reason: text);
      expect(template.expenseIf, isNull, reason: text);
      expect(template.incomeIf, isNull, reason: text);
      expect(
        NotificationParser.parse(template, text, _eur),
        isNull,
        reason: text,
      );
    }
  });

  test('the known words of every language give the sign', () {
    for (final (text, minor) in [
      ('Cash withdrawal 50.00 EUR', -5000),
      ('Refund 50.00 EUR', 5000),
      ('Покупка 50,00 EUR', -5000),
      ('Поступление 50,00 EUR', 5000),
      ('Списання 50,00 EUR', -5000),
      ('Зарахування 50,00 EUR', 5000),
      ('Zakup 50,00 EUR', -5000),
      ('Wpływ 50,00 EUR', 5000),
      ('Kauf 50,00 EUR', -5000),
      ('Gutschrift 50,00 EUR', 5000),
    ]) {
      final template = TemplateDraft.fromText(text);

      expect(
        NotificationParser.parse(template, text, _eur)?.amount.minor,
        minor,
        reason: text,
      );
    }
  });

  test('the template of a purchase does not take a refund for one', () {
    final template = TemplateDraft.fromText('Purchase 23.60 EUR at Example.');

    expect(
      NotificationParser.parse(
        template,
        'Refund of your purchase 23.60 EUR at Example.',
        _eur,
      ),
      isNull,
    );
    expect(
      NotificationParser.parse(
        TemplateDraft.fromText('Refund 23.60 EUR'),
        'Fee for the refund 23.60 EUR',
        _eur,
      ),
      isNull,
    );
  });

  test('a number before the amount is not guessed to be a part of it', () {
    for (final text in [
      'Purchase at Route 66 150.00 EUR',
      'Store 12 500.00',
      // Two amounts as good as each other.
      'Balance after a purchase of 5.00 EUR is 100.00 EUR',
      'Zakup w Sklep 24 500,00 EUR',
      'Покупка Магазин 5 120,00 EUR. Остаток 1 000,00 EUR',
    ]) {
      expect(TemplateDraft.fromText(text).amount, '', reason: text);
    }

    // The next text of the same bank.
    final template = TemplateDraft.fromText(
      'Purchase at Example Cafe 23.60 EUR',
    );
    for (final (text, minor) in [
      ('Purchase at Book Shop 5.00 EUR', -500),
      ('Purchase at Book Shop 24 5.00 EUR', -500),
      ('Purchase at Route 66 150.00 EUR', null),
      ('Purchase at Route 66 1\u00A0150.00 EUR', -115000),
      ('Purchase declined. Available 50.00 EUR', null),
    ]) {
      expect(
        NotificationParser.parse(template, text, _eur)?.amount.minor,
        minor,
        reason: text,
      );
    }
  });

  test('a shop does not get into the rules of the numbers', () {
    for (final (sample, next) in [
      (
        'Zakup 23,60 EUR w LIDL, saldo 1 684,20 EUR',
        'Zakup 5,00 EUR w Inny Sklep, saldo 100,00 EUR',
      ),
      (
        'Покупка 23,60 EUR в Лавка на Углу, остаток 1 684,20 EUR',
        'Покупка 5,00 EUR в Аптека 7, остаток 100,00 EUR',
      ),
      (
        'Purchase at Example Cafe 23.60 EUR, balance 1,684.20 EUR',
        'Purchase at Book Shop 5.00 EUR, balance 100.00 EUR',
      ),
      (
        'Kauf bei Example Markt für 23,60 EUR, Kontostand: 1.684,20 EUR',
        'Kauf bei Andere Halle für 5,00 EUR, Kontostand: 100,00 EUR',
      ),
    ]) {
      final template = TemplateDraft.fromText(sample);
      final parsed = NotificationParser.parse(template, next, _eur);

      expect(parsed?.amount.minor, -500, reason: sample);
      expect(parsed?.balance?.minor, 10000, reason: sample);
      expect(
        '${template.amount}${template.balance}',
        isNot(matches('LIDL|Магазин|Example|Markt')),
      );
    }
  });

  test('a hold is taken from the words of the next text', () {
    final template = TemplateDraft.fromText('Purchase 5.00 EUR');

    for (final (text, isHold) in [
      ('Purchase 5.00 EUR', false),
      ('Purchase 5.00 EUR, on hold', true),
    ]) {
      expect(NotificationParser.parse(template, text, _eur)?.isHold, isHold);
    }
  });

  test('without an amount the field stays empty for the user', () {
    for (final text in [
      '',
      'Good morning, Alex',
      'Card *4821 is ready',
      'At 12:45 on 24.12.2026',
      'Balance 1,684.20 EUR',
      'Transfer +5.00 EUR declined',
      'Transfer 5.00 EUR declined',
      'Purchase at 24',
      'Purchase 24.12',
      'Purchase *4821 12',
    ]) {
      final template = TemplateDraft.fromText(text, package: 'com.example');

      expect(template.amount, '', reason: text);
      expect(TemplateValidator.validate(template).single.field, 'amount');
    }
  });

  test('a long text takes no time', () {
    final watch = Stopwatch()..start();
    TemplateDraft.fromText('Purchase at a shop, card 12 ' * 400);
    TemplateDraft.fromText('1 ' * 4000);
    TemplateDraft.fromText('1' * 8000);
    TemplateDraft.fromText('${'balance ' * 1000}5.00');
    // Up to the length that is still read.
    for (final part in ['1 000 ', '5 EUR ', 'payment ', 'at Shop ', '*1234 ']) {
      TemplateDraft.fromText(part * (1990 ~/ part.length));
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('test_save_template_payload_has_no_sample_text', () {
    for (final text in [
      for (final (text, _, _, _) in _samples) text,
      for (final (text, _) in _unknown) text,
    ]) {
      final command = CommandCodec.encode(
        SaveTemplate(
          CommandId.parse('3f2504e0-4f89-41d3-9a0c-0305e82c3301'),
          template: TemplateDraft.fromText(text, package: 'app.bank'),
        ),
      );
      final payload = command['payload']! as Map<String, Object?>;
      final template = payload['template']! as Map<String, Object?>;
      // As it is read, and as it is on the wire.
      final sent = [
        for (final value in template.values) '$value',
        jsonEncode(payload),
      ];
      final literals = sent.join('\n').toLowerCase();

      // Every word that is not of the banks: a name, a shop, a town.
      for (final word in wordsOf(text).where((word) => word.kind == null)) {
        if (word.text.length < 2 || currencies.containsKey(word.text)) continue;

        expect(
          literals,
          isNot(contains(word.text.toLowerCase())),
          reason: text,
        );
      }
      // `\d{1,3}` is a rule, not a part of the text.
      final numbers = literals.replaceAll(RegExp(r'\{\d+(,\d*)?\}|,\d\{1'), '');
      for (final digits in RegExp(r'\d+').allMatches(text)) {
        expect(numbers, isNot(contains(digits[0])), reason: text);
      }
    }
  });
}
