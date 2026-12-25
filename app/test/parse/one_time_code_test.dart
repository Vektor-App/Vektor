import 'package:test/test.dart';
import 'package:vektor_app/src/parse/one_time_code.dart';

void main() {
  for (final text in [
    'Your code is 123456',
    '123456 is your verification code',
    'Code: 1234. Do not tell it to anyone',
    'OTP 482 913 for the payment of 23.60 EUR at Grocery Store',
    'One-time password 48291357',
    'Your code\n482913',
    'Ваш код 123456',
    'Код подтверждения: 1234. Покупка 23,60 EUR',
    '1234 — код для входа. Никому его не сообщайте',
    'Пароль для подтверждения 482913',
    'Twój kod: 123456',
    'Hasło jednorazowe 12345678',
    'Ihre TAN 482913',
    'Ihr Passwort: 48291357',
  ]) {
    test('has a code: $text', () => expect(hasOneTimeCode(text), isTrue));
  }

  for (final text in [
    'Purchase 23.60 EUR at Grocery Store. Available 976.40 EUR',
    'Purchase 1234.50 EUR at Code Coffee',
    'Auth code 123456. Purchase 23.60 EUR',
    'Код авторизации 123456. Покупка 23,60 EUR',
    'Card *1234: 45.00 EUR at Pin Bar',
    'Promo code 2026 inside',
    'MCC code 5411, 23.60 EUR',
    'Enter your PIN',
    'Your code has expired',
  ]) {
    test('has none: $text', () => expect(hasOneTimeCode(text), isFalse));
  }
}
