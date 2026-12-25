import 'package:test/test.dart';
import 'package:vektor_app/src/parse/bank_reading.dart';
import 'package:vektor_app/src/parse/notification_parser.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;

const _template = NotificationTemplate(
  package: 'com.example.bank',
  amount: r'(?:Purchase|Refund|Transfer) (?<amount>[+−-]?[\d., ]+)',
  expenseIf: 'purchase',
  incomeIf: 'refund',
  merchant: r'at (?<merchant>.+?)\.',
  balance: r'Available (?<balance>[−-]?[\d., ]+)',
  holdIf: 'on hold',
  skipIf: 'code',
);

ParsedNotification? _parse(
  String text, [
  NotificationTemplate template = _template,
]) => NotificationParser.parse(template, text, _eur);

NotificationTemplate _with({
  String? expenseIf = 'purchase',
  String? merchant,
  String? balance,
  BalanceKind balanceKind = BalanceKind.available,
}) => NotificationTemplate(
  package: _template.package,
  amount: _template.amount,
  expenseIf: expenseIf,
  merchant: merchant,
  balance: balance,
  balanceKind: balanceKind,
);

void main() {
  test('every rule gives its value', () {
    expect(
      _parse('Purchase 23.60 at Grocery Store.\nAvailable 1,684.20')?.toJson(),
      ParsedNotification(
        amount: Money(-2360, _eur),
        merchant: 'Grocery Store',
        balance: Money(168420, _eur),
      ).toJson(),
    );
    expect(_parse('Purchase 23.60, on hold')?.isHold, isTrue);
    expect(_parse('Purchase 23.60')?.isHold, isFalse);
  });

  test('the kind of the balance is that of the template', () {
    final parsed = _parse(
      'Purchase 23.60. Available −12.50',
      _with(balance: _template.balance, balanceKind: BalanceKind.posted),
    );

    expect(parsed?.balance, Money(-1250, _eur));
    expect(parsed?.balanceKind, BalanceKind.posted);
  });

  test('the sign of the number is stronger than the words', () {
    for (final (text, minor) in [
      ('Transfer −5.00', -500),
      ('Transfer -5.00', -500),
      ('Transfer +5.00', 500),
      ('Refund -5.00', -500),
      ('Refund +5.00 of a purchase', 500),
      ('Purchase +5.00', 500),
    ]) {
      expect(_parse(text)?.amount.minor, minor, reason: text);
    }
  });

  test('the sign can be outside of the group', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?:€|EUR|\$) ?(?<amount>\d[\d.]*)',
      merchant: r'^(?<merchant>.+)',
    );

    for (final (text, minor) in [
      ('-€5', -500),
      ('CORNER CAFE −€5.00 now', -500),
      ('CORNER CAFE -EUR 5.00 now', -500),
      ('CORNER CAFE +€5.00 now', 500),
      // A dash between two words is not a sign.
      ('CORNER CAFE - €5.00 now', null),
      ('CORNER CAFE – €5.00 now', null),
      ('CORNER-€5.00 now', null),
      ('CORNER CAFE €5.00 now', null),
    ]) {
      expect(_parse(text, template)?.amount.minor, minor, reason: text);
    }
  });

  test('without a sign exactly one of the two words decides', () {
    for (final (text, minor) in [
      ('Purchase 5.00', -500),
      ('PURCHASE 5.00', -500),
      ('Purchase - 5.00', -500),
      ('Refund 5.00', 500),
      ('Refund - 5.00', 500),
      ('Transfer 5.00', null),
      ('Transfer - 5.00', null),
      ('Refund 5.00 of your purchase', null),
      ('Purchase 5.00-', null),
    ]) {
      expect(_parse(text)?.amount.minor, minor, reason: text);
    }
  });

  test('an operation that is not named is not an income', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>[\d.,]+) EUR',
      expenseIf: 'Purchase',
    );

    expect(_parse('Purchase 50.00 EUR', template)?.amount.minor, -5000);
    for (final text in [
      'Cash withdrawal 50.00 EUR',
      'Fee 2.00 EUR',
      'ATM 50.00 EUR',
    ]) {
      expect(_parse(text, template), isNull, reason: text);
    }
  });

  test('a number next to the amount is not a part of it, or is not read', () {
    const loose = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase.*? (?<amount>\d[\d., ]*) EUR',
      expenseIf: 'Purchase',
      merchant: r'at (?<merchant>.+)',
    );
    const narrow = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>\d+[.,]\d\d) EUR',
      expenseIf: 'Purchase',
      merchant: r'at (?<merchant>.+)',
    );

    for (final (text, template, minor) in [
      ('Purchase at Route 66 150.00 EUR', loose, null),
      ('Purchase at Store 12 500 EUR', loose, null),
      ('Purchase at Route 66 150.00 EUR', narrow, null),
      ('Purchase 1 684.20 EUR', narrow, null),
      ('Purchase 1,684.20 EUR', narrow, null),
      ('Purchase 1\u00A0684.20 EUR', narrow, null),
      // The bank itself keeps the groups together.
      ('Purchase at Example 1\u00A0684.20 EUR', loose, -168420),
      ('Purchase 12:45 500.00 EUR', narrow, -50000),
      ('Purchase 24.12.26 500.00 EUR', narrow, -50000),
      ('Purchase card 4821 500.00 EUR', narrow, -50000),
    ]) {
      expect(_parse(text, template)?.amount.minor, minor, reason: text);
    }
    const whole = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase (?<amount>\d+)',
      expenseIf: 'Purchase',
      merchant: r'at (?<merchant>.+)',
    );
    expect(_parse('Purchase 1 684.20', whole), isNull);
    expect(_parse('Purchase 684 at Cafe 1', whole)?.amount.minor, -68400);
    // The rule leaves no other number for the amount.
    expect(_parse('Purchase 1 684.20')?.amount.minor, -168420);
  });

  test('the same digits elsewhere do not matter, the same number does', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase.*? (?<amount>\d[\d.]*) EUR',
      expenseIf: 'Purchase',
    );

    expect(
      _parse('Purchase card 4821 for 1 EUR', template)?.amount.minor,
      -100,
    );
    expect(_parse('Purchase 5 for 5 EUR', template), isNull);
    // A number that no rule takes: it could be the amount.
    expect(_parse('Purchase 4821 for 1 EUR', template), isNull);
  });

  test('an amount in another currency is not taken', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase \D*(?<amount>[\d.]+)',
      expenseIf: 'Purchase',
    );

    for (final (text, minor) in [
      ('Purchase 5.00 USD (4.60 EUR)', null),
      ('Purchase USD 5.00', null),
      ('Purchase 5.00 zł', null),
      ('Purchase 5.00₴', null),
      ('Purchase 5.00 EUR', -500),
      ('Purchase €5.00', -500),
      // Of many countries, and not one of them has the euro.
      (r'Purchase $5.00', null),
      ('EUR 5.00 USD purchase', null),
    ]) {
      expect(_parse(text, template)?.amount.minor, minor, reason: text);
    }
  });

  test('the sign of a balance is not guessed either', () {
    for (final (text, minor) in [
      ('Purchase 5.00. Available -1.00', -100),
      ('Purchase 5.00. Available −1.00', -100),
      ('Purchase 5.00. Available 1.00', 100),
      ('Purchase 5.00. Available - 1.00', null),
      ('Purchase 5.00. Available 1.00-', null),
    ]) {
      final parsed = _parse(
        text,
        _with(balance: r'Available (?:- )?(?<balance>[-−]?[\d.]+)'),
      );

      // Without a clear balance the text is not understood.
      expect(parsed?.amount.minor, minor == null ? null : -500, reason: text);
      expect(parsed?.balance?.minor, minor, reason: text);
    }
  });

  test('the balance is not taken for the amount', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase.*?(?<amount>\d[\d.]*)',
      expenseIf: 'Purchase',
      balance: r'available (?<balance>\d[\d.]*)',
    );

    expect(_parse('Purchase declined, available 50.00', template), isNull);
    expect(
      _parse('Purchase 5.00, available 5.00', template)?.balance?.minor,
      500,
    );
  });

  test('what is left for payments is a balance and not a payment', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'€ ?(?<amount>\d[\d.,]*)',
      expenseIf: 'payment|withdrawal|debit|оплаты|зняття|płatnoś|zahlung',
      balance: r'€ ?(?<balance>\d[\d.,]*)',
    );

    for (final text in [
      'Available for withdrawal €500.00. Balance €1,000.00',
      'Available for your credit card payment €500.00. Balance €1,000.00',
      'Available for direct debit €500.00. Balance €1,000.00',
      'Available for: payment €500.00. Balance €1,000.00',
      'Available for\nwithdrawal €500.00. Balance €1,000.00',
      'Balance €1,000.00. Available for cash withdrawal €500.00',
      'Left on card for payment €500.00. Balance €1,000.00',
      'Ост. для оплаты €500.00. Баланс €1000.00',
      'Доступно средств на карте для оплаты €500.00. Остаток €1000.00',
      'На карте для оплаты €500.00. Остаток €1000.00',
      'Залишок на картці для зняття €500.00. Баланс €1000.00',
      'Dostępne środki na płatności €500.00. Saldo €1000.00',
      'Stan konta na płatność €500.00. Saldo €1000.00',
      'Verfügbarer Betrag für die Zahlung €500.00. Kontostand €1000.00',
    ]) {
      expect(_parse(text, template), isNull, reason: text);
    }

    // Nothing has come either.
    const income = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'€ ?(?<amount>\d[\d.,]*)',
      incomeIf: 'deposit|top-up|refund|зачисления|поповнення|zwrotu|gutschrift',
      balance: r'€ ?(?<balance>\d[\d.,]*)',
    );
    for (final text in [
      'Available for deposit €500.00. Balance €1,000.00',
      'Remaining for top-up €500.00. Balance €1,000.00',
      'Available on your card for refund €500.00. Balance €1,000.00',
      'Доступно для зачисления €500.00. Остаток €1000.00',
      'Доступно для поповнення €500.00. Баланс €1000.00',
      'Dostępne do zwrotu €500.00. Saldo €1000.00',
      'Verfügbar für Gutschrift €500.00. Kontostand €1000.00',
    ]) {
      expect(_parse(text, income), isNull, reason: text);
    }

    for (final text in [
      'Card payment €5.00. Available €500.00',
      'Available €500.00. Card payment €5.00',
      'Card payment €5.00\nBalance €500.00',
    ]) {
      final parsed = _parse(text, template);
      expect(parsed?.amount.minor, -500, reason: text);
      expect(parsed?.balance?.minor, 50000, reason: text);
    }
  });

  test('a balance after the operation is not a payment', () {
    for (final (text, amount, balance) in [
      ('Purchase €5.00 at Grocery. Balance after payment €95.00', -500, 9500),
      ('Card payment €5.00. Balance after payment: €95.00', -500, 9500),
      ('Refund €5.00. New balance after refund €95.00', 500, 9500),
      ('Покупка 500,00 €. Остаток после оплаты 95,00 €', -50000, 9500),
      ('Оплата 500,00 €. Залишок після списання 95,00 €', -50000, 9500),
      ('Płatność 5,00 €. Saldo po zakupu 95,00 €', -500, 9500),
      ('Zahlung 5,00 €. Kontostand nach Zahlung 95,00 €', -500, 9500),
    ]) {
      final parsed = _parse(text, TemplateDraft.fromText(text));

      expect(parsed?.amount.minor, amount, reason: text);
      expect(parsed?.balance?.minor, balance, reason: text);
    }

    // Not surely the balance: a wrong sum is worse than none.
    for (final text in [
      'Balance after payment €95.00',
      'Purchase. Balance after payment €95.00',
      // The sum of the payment again, and then the balance.
      'Purchase €5.00. Balance after payment €5.00: €95.00',
      'Purchase €5.00. Balance after payment €5.00',
      'Purchase €5.00. Balance after payment of €95.00',
      'Purchase €5.00. Balance after payment €6.00, €95.00',
      'Purchase €5.00. Fee €1.00. Balance after payment €95.00',
      'Purchase 5. Balance after payment €95.00',
      // What is left to spend, not what is there.
      'Purchase €5.00. Available after payment €95.00',
      'Purchase €5.00. Balance available for payment €95.00',
    ]) {
      expect(
        _parse(
          text,
          const NotificationTemplate(
            package: 'com.example.bank',
            amount: '(?<amount>$amountRule)',
            expenseIf: 'purchase|payment',
            balance: '(?<balance>$amountRule)',
          ),
        ),
        isNull,
        reason: text,
      );
    }
  });

  test('one number is not both, and another sum is not the balance', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>\d[\d.]*)',
      expenseIf: 'purchase',
      balance: r'.*\s(?<balance>\d[\d.]*)',
    );

    expect(
      _parse('Purchase 5.00. Balance 9.00', template)?.balance?.minor,
      900,
    );
    for (final text in [
      'Purchase. Balance 5.00',
      'Purchase 5.00. Fee 1.00',
      'Available for payment 5.00 purchase',
    ]) {
      expect(_parse(text, template), isNull, reason: text);
    }
  });

  test('a number without a currency needs a word of the bank', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>\d+)(?: EUR)?\b',
      expenseIf: 'purchase',
    );

    expect(_parse('Purchase 12', template)?.amount.minor, -1200);
    for (final text in [
      'Purchase *4821 12',
      'Purchase at 24',
      'Purchase 24.12',
      'Purchase card12 EUR',
      'Purchase #12 EUR',
    ]) {
      expect(_parse(text, template), isNull, reason: text);
    }
  });

  test('Russian words of a debit and of a credit', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?:списание|зачисление) (?<amount>[\d ,]+)',
      expenseIf: 'списание',
      incomeIf: 'зачисление',
      balance: r'остаток (?<balance>[\d ,]+)',
    );
    final debit = _parse(
      'Списание 1\u00A0684,20 EUR. Остаток 2\u202F000,00 EUR',
      template,
    );

    expect(debit?.amount.minor, -168420);
    expect(debit?.balance?.minor, 200000);
    expect(_parse('Зачисление 500 EUR', template)?.amount.minor, 50000);
  });

  test('spaces of a bank are spaces of a rule', () {
    expect(_parse('Purchase\u00A05.00 at\u202FCafe.')?.merchant, 'Cafe');
    expect(_parse('Pur\u200Bchase 5.00')?.amount.minor, -500);
  });

  test('without an amount nothing is recognized', () {
    for (final text in [
      '',
      'Good morning',
      'Purchase at Grocery Store.',
      'Purchase 0.00',
      'Purchase 1.2.3',
      'Purchase ${'9' * 30}',
    ]) {
      expect(_parse(text), isNull, reason: text);
    }
  });

  test('a balance or a shop that is not there does not hide the amount', () {
    expect(_parse('Purchase 5.00. Available 1.2.3'), isNull);
    final parsed = _parse('Purchase 5.00.');

    expect(parsed?.amount.minor, -500);
    expect(parsed?.balance, isNull);
    expect(parsed?.merchant, isNull);
  });

  test('the shop is one line that the server accepts', () {
    expect(
      _parse('Purchase 5.00 at  Grocery \t Store \u0000.')?.merchant,
      'Grocery Store',
    );
    expect(_parse('Purchase 5.00 at  .')?.merchant, isNull);

    final long = _parse('Purchase 5.00 at Cafe ${'☕' * 50}${'🥐' * 200}.')!;
    expect(long.merchant!.length, lessThanOrEqualTo(maxNameLength));
    expect(ParsedNotification.fromJson(long.toJson()).merchant, long.merchant);
    final odd = _parse('Purchase 5.00 at Q${'🥐' * 200}.')!;
    // Not half of a character.
    expect(odd.merchant, 'Q${'🥐' * 99}');
  });

  test('a word that is not known stops the reading, the user can allow it', () {
    const text = 'Nouvel purchase 5.00 at Cafe. Merci';
    expect(_parse(text), isNull);
    expect(NotificationParser.unknownWords(_template, text), [
      'Nouvel',
      'Merci',
    ]);
    expect(
      NotificationParser.unknownWords(_template, 'Purchase 5.00 at Cafe.'),
      isEmpty,
    );

    NotificationTemplate known(List<String> words) => NotificationTemplate(
      package: _template.package,
      amount: _template.amount,
      expenseIf: _template.expenseIf,
      merchant: _template.merchant,
      knownWords: words,
    );

    expect(_parse(text, known(['nouvel'])), isNull);
    expect(_parse(text, known(['nouvel', 'MERCI']))?.amount.minor, -500);
    // It does not take the meaning from a word that has one.
    for (final word in ['refund', 'declined']) {
      expect(
        _parse('Purchase 5.00 $word', known([word])),
        isNull,
        reason: word,
      );
    }
  });

  test('a shop ends before a mark, a sum, a card and a word of the bank', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase (?<amount>[\d.]+)',
      expenseIf: 'purchase',
      merchant: r'at (?<merchant>.+)',
    );

    for (final (text, shop) in [
      ('Purchase 5.00 at Corner Cafe 24', 'Corner Cafe 24'),
      ('Purchase 5.00 at Example.com, 12:30', 'Example.com'),
      ('Purchase 5.00 at Cafe of Anna by card *1234', 'Cafe of Anna'),
      ('Purchase 5.00 at example.com, 12:30', 'example.com'),
      ('Purchase 5.00 at The Corner', 'The Corner'),
      ('Purchase 5.00 at Cafe\n24.12.2026', 'Cafe'),
      ('Purchase 5.00 at Cafe 24.12.2026 12:30', 'Cafe'),
    ]) {
      expect(_parse(text, template)?.merchant, shop, reason: text);
    }
    for (final text in [
      'Purchase 5.00 at Cafe 6.00 EUR',
      'Purchase 5.00 at Cafe. Example',
      'Purchase 5.00 at Cafe refunded',
      'Purchase 5.00 at Cafe bounced',
      'Purchase 5.00 at bounced',
      'Purchase 5.00 at Cafe declined',
      'Purchase 5.00 at 24',
      'Purchase 5.00 at Refund Shop',
      'Purchase 5.00 at Cafe, cashback 3',
      'Purchase 5.00 at Cafe ❌',
      'Purchase 5.00 at Cafe 🛑',
      'Purchase 5.00 at Cafe ❗',
      'Purchase 5.00 at Cafe ⏳',
      'Purchase 5.00 at Cafe ⌛',
      'Purchase 5.00 at Cafe. 5%',
    ]) {
      expect(_parse(text, template), isNull, reason: text);
    }
  });

  test('a name without "at" has capital letters, a sentence only them', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'Purchase (?<amount>[\d.]+)',
      expenseIf: 'purchase',
      merchant: r'EUR (?<merchant>.+)',
    );

    expect(_parse('Purchase 5.00 EUR LIDL 24', template)?.merchant, 'LIDL 24');
    expect(_parse('Purchase 5.00 EUR someday', template), isNull);
    expect(_parse('Purchase 5.00 EUR LIDL someday', template), isNull);

    const next = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'purchase (?<amount>[\d.]+)',
      expenseIf: 'purchase',
      merchant: r'EUR[.,]\s(?<merchant>.+)',
    );

    expect(_parse('Purchase 5.00 EUR, LIDL', next)?.merchant, 'LIDL');
    expect(_parse('Purchase 5.00 EUR, Lidl', next), isNull);
    expect(_parse('Purchase 5.00 EUR. LIDL', next)?.merchant, 'LIDL');
    expect(_parse('Purchase 5.00 EUR. Someday', next), isNull);
    expect(_parse('PURCHASE 5.00 EUR. SOMEDAY', next), isNull);

    const sign = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'€(?<amount>[\d.]+)',
      expenseIf: 'purchase',
      merchant: r'\d, (?<merchant>.+)',
    );

    expect(_parse('Purchase at €5.00, LIDL', sign)?.merchant, 'LIDL');
    expect(_parse('Purchase at €5.00, Someday', sign), isNull);
  });

  test('money from somebody is not an expense', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>[\d.]+) EUR',
      expenseIf: 'payment',
      incomeIf: 'refund',
      merchant: r'from (?<merchant>.+)',
    );

    expect(_parse('Payment 5.00 EUR from Anna', template), isNull);
    expect(_parse('Payment to your account 5.00 EUR', template), isNull);
    expect(_parse('Refund from your card 5.00 EUR', template), isNull);
    expect(
      _parse('Payment from your card 5.00 EUR', template)?.amount.minor,
      -500,
    );
    expect(_parse('Refund 5.00 EUR from Cafe', template)?.amount.minor, 500);
  });

  test('a text that is too long is not read, and takes no time', () {
    final watch = Stopwatch()..start();
    for (final text in ['payment ', '1 ', 'from ', '1', '. ', 'a']) {
      expect(_parse('Purchase 5.00 ${text * 20000}'), isNull);
      _parse('Purchase 5.00 ${text * (1900 ~/ text.length)}');
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('the first match that is an amount or a shop is taken', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?:for|purchase) (?<amount>\S+)',
      expenseIf: 'purchase',
      merchant: r'\bat (?<merchant>.+)',
    );

    for (final (text, shop) in [
      ('Purchase for 5.00 EUR at ATM, terminal at Lidl', 'Lidl'),
      ('Purchase for 5.00 EUR at Zabka Z4418', 'Zabka Z4418'),
    ]) {
      final parsed = _parse(text, template);

      expect(parsed?.amount.minor, -500, reason: text);
      expect(parsed?.merchant, shop);
    }
  });

  test('a date after the day of the notification is a reminder', () {
    const template = NotificationTemplate(
      package: 'com.example.bank',
      amount: r'(?<amount>[\d.]+) EUR',
      expenseIf: 'payment',
    );
    final today = LocalDate(2026, 12, 25);

    for (final (date, isRead) in [
      ('24.12.2026', true),
      ('25.12.2026', true),
      ('25/12/26', true),
      ('2026-12-25', true),
      ('26.12.2026', false),
      ('5.01.2027', false),
      ('05-01-27', false),
      ('2027-01-05', false),
      ('24 Dec', true),
      ('24 Dec 2026', true),
      ('24. Dezember 2026', true),
      ('24 декабря', true),
      ('Dec 24, 2026', true),
      ('5 January 2027', false),
      ('5 січня 2027', false),
      ('Jan 5, 2027', false),
      ('5 stycznia 2027', false),
      // Without a year it is the nearest one.
      ('26 Dec', false),
      ('5 Jan', false),
      ('24.12 at 10:00', true),
      ('25.12, 10:00', true),
      ('05.01 at 10:00', false),
      ('05/01 10:00', false),
      // No such day.
      ('31.02.2026', false),
    ]) {
      final text = 'Payment 5.00 EUR on $date';
      final parsed = NotificationParser.parse(
        template,
        text,
        _eur,
        postedOn: today,
      );

      expect(parsed?.amount.minor, isRead ? -500 : null, reason: text);
      // Without the day of the notification nothing is known.
      if (date == '05.01.2027') expect(_parse(text, template), isNotNull);
    }
  });

  test('a text to skip', () {
    expect(NotificationParser.skips(_template, 'Your CODE is 123456'), isTrue);
    expect(NotificationParser.skips(_template, 'Purchase 5.00'), isFalse);
    expect(NotificationParser.skips(_with(), 'code'), isFalse);
  });
}
