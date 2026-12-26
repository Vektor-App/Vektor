import 'package:test/test.dart';
import 'package:vektor_app/src/parse/one_time_code.dart';

const _codes = {
  'en': [
    'Your code is 123456',
    '123456 is your verification code',
    'Code: 1234. Do not tell it to anyone',
    'OTP 482 913 for the payment of 23.60 EUR at Grocery Store',
    'One-time password 48291357',
    'Your code\n482913',
    'Your security code for the payment of EUR 23.60 at Shop.com: 482913',
    'OTP 482913 EUR 23.60 at Shop.com',
    'Use 482913 to confirm the payment of 23.60 EUR',
    'Enter 482913 to log in',
    'Your authorisation code is 482913. It expires in 5 minutes',
    'Authorization code: 482913',
    'Transaction code 482913. Never share it with anyone',
    'Your verification code is A7K9Q2',
    'G-482913 is your verification code',
    'A7K9Q2 is your one-time passcode',
    'Your code: 482-913',
    'Your PIN is 4829',
    'mTAN: 482913',
    'To authorise EUR 45.00 at AMAZON with card ending 1234, enter 482913.',
    'Your card activation number is 482913',
    'Verification code for Amazon.com order. 482913',
    'Enter 739201 on the website to finish your order of 18.50 EUR',
  ],
  'ru': [
    'Ваш код 123456',
    'Код подтверждения: 1234. Покупка 23,60 EUR',
    '1234 — код для входа. Никому его не сообщайте',
    'Пароль для подтверждения 482913',
    'Код для подтверждения оплаты 23.60 EUR в магазине Shop.ru: 482913',
    'Ваш код авторизации: 482913. Никому не сообщайте',
    'Введите 482913 для подтверждения',
    'Используйте 482913, чтобы войти',
    'Код операции 482913. Никому его не сообщайте',
    'ПИН-код: 4829',
    'Код: 7F3K9A. Действует 5 минут',
    '482913 - пароль для оплаты 1500 RUB',
    'Оплата 1500 RUB. Код авторизации: 482913',
    'Пароль: k7Fm2q',
    'Ваш ПИН-код от новой карты: 7392',
  ],
  'uk': [
    'Нікому не кажіть про коді 482913',
    'Код підтвердження оплати 23,60 UAH у Rozetka.ua: 482913',
    'Ваш код: 482913. Нікому не повідомляйте',
    'Введіть 482913 для підтвердження',
    'Пароль для входу 482913',
    'Паролі: 482913',
    'Код авторизації операції: 482913',
  ],
  'pl': [
    'Twój kod: 123456',
    'Hasło jednorazowe 12345678',
    'Kod do potwierdzenia płatności 23,60 PLN w SKLEP.PL: 482913',
    'Hasło do operacji nr 2: 48291357',
    'Kod autoryzacji transakcji: 482913',
    'Wpisz 482913, aby potwierdzić',
    'Kod BLIK: 482913. Ważny 2 minuty',
    'Twój kod BLIK 482 913',
    'Kod nr 482913 do logowania',
    'Santander: smsKod: 482913 dla przelewu 23,60 PLN',
    'Tymczasowy PIN do karty: 7392',
  ],
  'de': [
    'Ihre TAN 482913',
    'Ihr Passwort: 48291357',
    'mTAN 482913 für die Überweisung von 23,60 EUR an Shop.de',
    'Ihr Sicherheitscode lautet 482913',
    'Bestätigungscode: 482913',
    'Geben Sie 482913 ein, um die Zahlung zu bestätigen',
  ],
  'es': [
    'Tu código es 482913',
    'Código de verificación: 482913. No lo compartas',
    'Clave para confirmar el pago de 23,60 EUR en Tienda.es: 482913',
    'Su contraseña de un solo uso: 482913',
    'Introduce 482913 para confirmar',
    'PIN de un solo uso: 482913',
    'PIN de seguridad: 4829',
    'Tu número de verificación es 482913',
    'Ingresa 482913 para autorizar tu compra',
    'PIN provisional: 7392',
  ],
};

const _payments = {
  'en': [
    'Purchase 23.60 EUR at Grocery Store. Available 976.40 EUR',
    'Purchase 1234.50 EUR at Code Coffee',
    'Purchase 23.60 EUR at Code Coffee, terminal 48291357',
    'Auth code 123456. Purchase 23.60 EUR',
    'Authorisation code 123456. Purchase 23.60 EUR',
    'Card *1234: 45.00 EUR at Pin Bar',
    'Promo code 2026 inside',
    'Promo code SUMMER24: 10% off',
    'MCC code 5411, 23.60 EUR',
    'Enter your PIN',
    'Your code has expired',
    'Payment by QR code 1500 UAH',
    'Pin 1234 Store',
    'Pin 1234 Store 23.60 EUR',
    'Transaction code 482913. You paid 23.60 EUR at Grocery Store',
    'Purchase 23.60 EUR, card 1234. Never share your PIN or a code',
    'Purchase 23.60 EUR on 25 Dec 2026. We never ask for your password',
    'Use card 1234 to pay in Shop.com',
    '1Password subscription 3599 JPY, order 48291357',
    'Purchase 23.60 EUR. Ref code 123456',
    'Direct debit 45.00 EUR Vodafone, mandate code 482913',
    'Cashback code SAVE2026',
    'You paid 30.00 EUR. Order code 739201',
  ],
  'ru': [
    'Код авторизации 123456. Покупка 23,60 EUR',
    'Оплата по QR-коду 1500 RUB',
    'Оплата по QR-коду 1500 ₽. Карта 1234',
    'Покупка по коду товара',
    'Покупка по коду товара 48291357, 1500 RUB',
    'Код операции 482913',
    'авт. код 123456',
    'Покупка 1500 RUB, авт. код 123456',
    'МСС-код 5411',
    'Оплата 1 500 руб. Промокод 2026',
    'Зачислено 45000 р. Никому не сообщайте код из СМС',
    'Покупка 1500 RUB, АЗС 48291. Кэшбэк по коду категории',
    'Перевод 1500 ₽. Сообщение: пароль от wifi 7392',
  ],
  'uk': [
    'Оплата за QR-кодом 1500 грн',
    'Код операції 482913. Сплачено 1500 UAH',
    'Штрих-код 48291357',
    'Поштовий код 01001, 1500 UAH',
    'Сплачено 300 UAH. Код квитанції P24A482913',
    'Кешбек 15 UAH за категорією з кодом 5411',
    'Переказ 500 грн на картку. Призначення: код 739201',
  ],
  'pl': [
    'Płatność 23,60 PLN, kod pocztowy 00950',
    'Przelew BLIK kod 123456 zrealizowany',
    'Kod transakcji 482913',
    'Płatność 1500 zł, kod terminala 48291357',
    'Kod rabatowy 2026',
    'Przelew przychodzący 23,60 PLN, tytuł: za kod 4829',
    'Doładowanie telefonu 30 PLN, kod operatora 7392',
  ],
  'de': [
    'PIN-los 2025',
    'Tan & Sun 1200 CZK',
    'Zahlung per QR-Code 1500 EUR',
    'Gutscheincode 2026, 23,60 EUR',
    'Kartenzahlung 23,60 EUR, Transaktionscode 482913',
  ],
  'es': [
    'Compra 23,60 EUR, código postal 28013',
    'Pago con código QR 1500 EUR',
    'Código de operación 482913. Pagaste 23,60 EUR',
    'Recibo domiciliado 60,00€, código de mandato 48291357',
    'Compra 23,60 EUR. Código de referencia 482913',
    'Pago 12,00 EUR. Código de comercio 739201',
    'Compra 30 EUR con código descuento NAVIDAD2026',
  ],
};

void main() {
  for (final MapEntry(key: language, value: texts) in _codes.entries) {
    group('a code in $language', () {
      for (final text in texts) {
        test(text, () => expect(hasOneTimeCode(text), isTrue));
      }
    });
  }

  for (final MapEntry(key: language, value: texts) in _payments.entries) {
    group('no code in $language', () {
      for (final text in texts) {
        test(text, () => expect(hasOneTimeCode(text), isFalse));
      }
    });
  }

  // It runs next to the UI, without a time limit. A rule that grows with the
  // square of the text needs minutes for these.
  test('a hostile text takes no time', () {
    final hostile = [
      for (final part in [
        '9', '1 ', '123 ', 'code ', 'your ', 'use 1', 'A1', 'EUR 1', ' ', //
        'auth ', 'transaction code ', '12345678', 'order ', 'kod blik ',
        '1.',
        'never ',
        'a',
        'to ',
        'to use 1 ',
        'use 123456 on ',
        'pin ',
        'password ',
        'password: a',
      ])
        part * (20000 ~/ part.length),
    ];
    final watch = Stopwatch()..start();

    for (final text in hostile) {
      hasOneTimeCode('$text!');
      // Other rules, for a payment.
      hasOneTimeCode('5 EUR, $text!');
    }

    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });
}
