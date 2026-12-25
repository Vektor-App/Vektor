import 'package:test/test.dart';
import 'package:vektor_app/src/parse/amount_text.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  int? minorOf(String text, [String currency = 'EUR']) =>
      parseAmountText(text, currencies[currency]!)?.minor;

  for (final (text, minor) in [
    ('23.60', 2360),
    ('23,60', 2360),
    ('23', 2300),
    ('23.6', 2360),
    ('0.05', 5),
    ('0', 0),
    ('1,684.20', 168420),
    ('1.684,20', 168420),
    ('1 684,20', 168420),
    ('1 684.20', 168420),
    ("1'684.20", 168420),
    ('1’684.20', 168420),
    // Spaces that banks use: no-break, narrow no-break, thin.
    ('1\u00A0684,20', 168420),
    ('1\u202F684,20', 168420),
    ('1\u2009684\u2009000,20', 168400020),
    ('1684.20', 168420),
    ('12,34,567.80', 123456780),
    ('1,234', 123400),
    ('1.234', 123400),
    ('1.234.567', 123456700),
    // The end of the sentence.
    ('1,684.20.', 168420),
    ('23.60, ', 2360),
    // What a phone cannot show has no meaning here.
    ('\u200E-23.60\u200F', -2360),
    ('-23.60', -2360),
    ('−23.60', -2360),
    ('–23.60', -2360),
    ('- 23.60', -2360),
    ('+23.60', 2360),
  ]) {
    test('"$text" is $minor', () => expect(minorOf(text), minor));
  }

  test('the digits of the currency tell a fraction from thousands', () {
    expect(minorOf('1,234', 'JPY'), 1234);
    expect(minorOf('1,234.00', 'JPY'), 1234);
    expect(minorOf('1,234.50', 'JPY'), isNull);
    expect(minorOf('1.234', 'KWD'), 1234);
    expect(minorOf('1,234.567', 'KWD'), 1234567);
  });

  test('what is not one number is not guessed', () {
    for (final text in [
      '',
      '-',
      'abc',
      '.50',
      '23.605.1',
      '1234.567',
      '0.234',
      '23.60 45',
      '1,23',
      '12:45',
      '1 23',
      '1,684,20',
      '1.684.20',
      '1,684 200',
      '--5',
      '1e5',
      '٢٣',
    ]) {
      expect(minorOf(text), text == '1,23' ? 123 : isNull, reason: text);
    }
  });

  test('a long text takes no time', () {
    final watch = Stopwatch()..start();
    for (final part in ['1', '1 ', '1,', ' ']) {
      expect(parseAmountText('1${part * 50000}x', currencies['EUR']!), isNull);
    }
    expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
  });

  test('exact up to the largest amount, and not above it', () {
    expect(minorOf('10 000 000 000 000,00'), maxAmountMinor);
    expect(minorOf('9 999 999 999 999,99'), maxAmountMinor - 1);
    expect(minorOf('10 000 000 000 000,01'), isNull);
    expect(minorOf('9' * 400), isNull);
  });
}
