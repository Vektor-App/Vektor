import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_app/src/parse/notification_parser.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_core/vektor_core.dart';

import 'same_bank_texts.dart';

/// Null for the amount: nothing has moved, or the text does not say it clearly.
typedef _Text = (String text, int? amount, int? balance);

/// Made up in the style of the banks of every language.
const texts = <String, List<_Text>>{
  'RUB': [
    ('Счёт: *1234. Покупка 500 ₽', -50000, null),
    ('Карта *1234. 350 RUB. Пятёрочка. Покупка', -35000, null),
    // An income that has a word of an expense.
    ('Поступила оплата 500 ₽', 50000, null),
    ('Входящая оплата 500 ₽', 50000, null),
    ('Оплата 500 ₽ зачислена', 50000, null),
    ('Оплата на счёт 500 ₽', 50000, null),
    ('Оплата 500 ₽ в вашу пользу', 50000, null),
    // The fee is not the amount.
    ('Списание 5 000 рублей. Комиссия 50 ₽', -500000, null),
    ('Покупка 5 000 рублей. Кешбэк 50 ₽', -500000, null),
    // Nothing has moved.
    ('Покупка 500 ₽. Превышен лимит', null, null),
    ('Покупка 500 ₽ Магнит. Карта заблокирована', null, null),
    ('Покупка 500 ₽ в Магнит отклонена', null, null),
    ('Покупка 500 ₽. Неверный ПИН', null, null),
    ('Покупка по карте *1234 450 ₽', -45000, null),
    ('-1 200,50 ₽ Магнит', -120050, null),
    ('Пополнение 1 500 ₽', 150000, null),
    ('Пополнение с карты *1234 1 500 ₽', null, null),
    ('Выдача наличных 5 000 ₽. Ост: 1 000 ₽', -500000, 100000),
    ('Покупка 300 ₽ MAGNIT. Бал. 1 200 ₽', -30000, 120000),
    ('Покупка 300 рублей в Лента. Доступно 1 200 рублей', -30000, 120000),
    ('Оплата 1 250,50 ₽ 24.12.2026 в 12:30 в Пятёрочка', -125050, null),
    ('Покупка 250р Пятёрочка', -25000, null),
    ('VISA1234 12:30 Покупка 250р Магазин Баланс: 1000р', -25000, 100000),
    ('MIR-1234 Покупка 250р Магазин. Баланс: 1000р', -25000, 100000),
    ('ECMC1234 24.12.26 12:30 покупка 1250.50р Магазин', -125050, null),
    ('Счёт 4276 Покупка 250р', -25000, null),
    ('Счет *4276: списание 99 руб. Остаток 5 000,10 руб.', -9900, 500010),
    ('Карта 1234. Оплата 300 RUB. Доступно 700 RUB', -30000, 70000),
    (
      'Покупка. Карта *1234. 1 250,00 RUB. Доступно 10 000,00 RUB',
      -125000,
      1000000,
    ),
    ('Зачисление 500р. Баланс: 1500р', 50000, 150000),
    ('Зачисление зарплаты 50 000 ₽. Баланс 60 000 ₽', 5000000, 6000000),
    ('Поступление 1000р от Иван П.', 100000, null),
    ('Снятие наличных 2000р банкомат 123456', -200000, null),
    ('Комиссия 30р за уведомления', -3000, null),
    ('Возврат 250р Магазин', 25000, null),
    ('Отклонено: Покупка 250р', null, null),
    ('Покупка 250р отклонена. Баланс: 100р', null, null),
    ('Отмена: Покупка 250р', null, null),
    ('Покупка 250р отменена', null, null),
    ('Операция не проведена: оплата 250р', null, null),
    ('Недостаточно средств. Покупка 250р', null, null),
    ('Оплата 250р Магазин возвращена', null, null),
    ('Возврат кредита 5000р', null, null),
    ('Вам перевели 1500р', 150000, null),
    ('Перевод 1500р Иван П.', -150000, null),
    ('Оплата 1500р от Ивана П.', null, null),
    ('Пополнение телефона 100р', -10000, null),
    ('Покупка валюты 100 USD за 9000 RUB', null, null),
    ('Покупка 5.00 USD (450.00 RUB) Shop', -45000, null),
    ('Код 123456 для оплаты 250р', null, null),
    ('Покупка в Магазин 24', null, null),
    ('Оплата картой 1234. Баланс: 1000р', null, 100000),
    ('Покупка на сумму 1000 р. Комиссия 0 р.', -100000, null),
    ('Покупка 3 товаров. Баланс: 1000р', null, 100000),
    ('Напоминание: оплата 250р завтра', null, null),
    ('Завтра будет списание 250р', null, null),
  ],
  'UAH': [
    ('☕️ Aroma Kava\n-54.00₴', -5400, null),
    ('Покупка: АТБ, Київ. 54,00 ₴', -5400, null),
    ('Покупка 54,00 ₴. АТБ, Київ. Залишок 100,00 ₴', -5400, 10000),
    ('Надійшла оплата 500 ₴', 50000, null),
    ('Вхідний платіж 500 ₴', 50000, null),
    ('Списання 5 000 гривень. Комісія 50 ₴', -500000, null),
    ('Оплата 500 ₴. Перевищено ліміт', null, null),
    ('Оплата 500 ₴. Картку заблоковано', null, null),
    ('Оплата 250 гривень в Сільпо. Залишок 1 000 гривень', -25000, 100000),
    (
      'Оплата 250.00 UAH. Магазин Приклад. Залишок 1 000.00 UAH',
      -25000,
      100000,
    ),
    ('Картка 1234 оплата 45грн АТБ-7. Залишок 100грн', -4500, 10000),
    ('Списання 45,00 грн, картка 1234, 24.12.26 12:30', -4500, null),
    ('Зняття готівки 500 грн', -50000, null),
    ('Комісія 5,50 грн', -550, null),
    ('Зарахування 5000,00 грн від Петра К.', 500000, null),
    ('Надходження 300 грн. Залишок 400 грн', 30000, 40000),
    ('Повернення 45 грн Магазин', 4500, null),
    ('-250.00₴ Аптека Приклад. Залишок 750.50₴', -25000, 75050),
    ('+100₴ Від: Олена П.', 10000, null),
    ('Відмова. Оплата 250 грн', null, null),
    ('Скасування. Оплата 250 грн', null, null),
    ('Оплату скасовано: списання 250 грн', null, null),
    ('Списання 250 грн відхилено', null, null),
    ('Недостатньо коштів: списання 250 грн', null, null),
    ('Оплата 250 грн від Олени П.', null, null),
    ('Переказ 200 грн Олена П.', -20000, null),
    ('Списання 10.00 USD (415.00 UAH) Shop', -41500, null),
    ('Рахунок 260012345 оплата 70 грн', -7000, null),
  ],
  'PLN': [
    ('Wpłata 50,00 zł', 5000, null),
    ('Zapłacono na konto 50,00 zł', null, null),
    ('Przelew od: Anna Nowak, 500,00 zł', 50000, null),
    ('Przychodząca płatność 500,00 zł', 50000, null),
    ('Płatność na konto 500,00 zł', 50000, null),
    ('Płatność 5 000 złotych. Prowizja 50 zł', -500000, null),
    ('Płatność 23,60 zł. Przekroczono limit', null, null),
    ('Płatność 23,60 zł. Karta zablokowana', null, null),
    ('Płatność kartą 23,60 zł w Biedronka. Stan konta 100,00 zł', -2360, 10000),
    ('Transakcja BLIK. Zakup 23,60 zł w Allegro.pl', -2360, null),
    ('Karta 1234. Płatność 45 zl', -4500, null),
    (
      'Płatność kartą 23,60 PLN. Przykład Sklep. Dostępne: 1 684,20 PLN',
      -2360,
      168420,
    ),
    ('Płatność kartą 1 045,99 zł', -104599, null),
    ('Zakup 23,60 zł w Sklep, saldo 100,00 zł', -2360, 10000),
    ('Wypłata z bankomatu 200,00 zł. Saldo 300,00 zł', -20000, 30000),
    ('Obciążenie rachunku 10*1234 kwotą 50,00 PLN', -5000, null),
    ('Prowizja 2,50 zł', -250, null),
    ('Wpływ 1500,00 zł od Jan Przykład', 150000, null),
    ('Uznanie 300 zł. Saldo 400 zł', 30000, 40000),
    ('Zwrot 23,60 zł Sklep', 2360, null),
    ('Przelew przychodzący 500,00 PLN', 50000, null),
    ('Odmowa: płatność 23,60 zł', null, null),
    ('Nieudana płatność 23,60 zł', null, null),
    ('Płatność 23,60 zł odrzucona', null, null),
    ('Płatność 23,60 zł nie została zrealizowana', null, null),
    ('Anulowano: zakup 23,60 zł', null, null),
    ('Brak środków. Płatność 23,60 zł', null, null),
    ('Zwrot za zakup 23,60 PLN', 2360, null),
    ('Płatność 100 zł od Jan Przykład', null, null),
    ('Płatność 5,00 EUR (21,50 PLN) Shop', -2150, null),
    ('Kod 123456 do płatności 45 zł. Płatność czeka', null, null),
    ('Jutro termin: płatność 45 zł', null, null),
    ('Zakup 24.12. Saldo 45,00 zł', null, 4500),
  ],
  'EUR': [
    ('Cash paid in €50.00', 5000, null),
    ('Paid in: €50.00', 5000, null),
    ('Paid into your account €50.00', 5000, null),
    ('€500.00 paid in at Post Office', 50000, null),
    ('Paid out €50.00', -5000, null),
    ('You withdrew €50.00', -5000, null),
    ('You made a €23.60 transaction at LIDL', -2360, null),
    ('Deposit €50.00', 5000, null),

    ('Incoming payment of 50,00 €', 5000, null),
    ('Payment to your account 50.00 EUR', 5000, null),
    ('Purchase refund 50.00 EUR', 5000, null),
    ('Payment 50.00 EUR in your favour', 5000, null),
    ('Withdrawal 60 euros. Fee €3.00', -6000, null),
    ('Purchase 23.60 EUR. Incorrect PIN', null, null),
    ('Purchase 23.60 EUR. Card locked', null, null),
    ('Purchase 23.60 EUR at LIDL. Limit exceeded', null, null),
    ('Purchase 23.60 EUR at LIDL. ❌', null, null),
    ('Purchase of EUR 1 200.00 at LIDL', -120000, null),
    ('Purchase 5.00 EUR at LIDL. Avail Bal 100.00 EUR', -500, 10000),
    ('Purchase 5.00 EUR at LIDL. 100.00 EUR left', -500, 10000),
    ('Purchase 23.60 EUR at LIDL', -2360, null),
    (
      'Card *4821: Purchase 23.60 EUR at Cafe 24. Balance: 1,684.20 EUR',
      -2360,
      168420,
    ),
    ('Card ending 1234 charged EUR 1,250.00 at Sample Store', -125000, null),
    ('VISA-1234 purchase 45 EUR 24/12/2026 12:30', -4500, null),
    (
      'You spent €5.75 at Sample Coffee. Available balance €1,020.10',
      -575,
      102010,
    ),
    ('Debit card payment 10.00 EUR', -1000, null),
    ('Credit card payment 10.00 EUR', -1000, null),
    ('Debit card: refund 10.00 EUR', 1000, null),
    ('VISA1234 EUR 45.00 purchase', -4500, null),
    ('Purchase 1.5M EUR', null, null),
    ('Purchase 5. Total 23.60 EUR', -2360, null),
    ('Purchase 5. Fee 3.', null, null),
    ('Cash withdrawal 50.00 EUR ATM 1234', -5000, null),
    ('Monthly fee 2.00 EUR', -200, null),
    ('Refund 23.60 EUR from LIDL', 2360, null),
    ('You received 500.00 EUR from Anna Sample', 50000, null),
    ('Account credited with 300 EUR. Balance 400 EUR', 30000, 40000),
    ('Transfer 100.00 EUR to Anna Sample', -10000, null),
    ('Declined: Purchase 23.60 EUR at LIDL', null, null),
    ('Purchase 23.60 EUR at LIDL cancelled', null, null),
    ('Your card was not charged 9.99 EUR', null, null),
    ("Your card wasn't charged 9.99 EUR", null, null),
    ('You have not paid 9.99 EUR', null, null),
    ('Purchase 23.60 EUR was reversed', null, null),
    ('Payment 23.60 EUR failed', null, null),
    ('Payment received: 500.00 EUR', 50000, null),
    ('Payment 500.00 EUR from Anna Sample', null, null),
    ('Purchase 5.00 USD (4.60 EUR) at Shop', -460, null),
    ('Purchase 5.00 USD at Shop', null, null),
    (r'Purchase $5.00 at Shop', null, null),
    ('Your code is 123456 for payment 5.00 EUR', null, null),
    ('Payment 45.00 EUR is due tomorrow', null, null),
    ('Your card will be charged 9.99 EUR', null, null),
    ('Purchase 45.00 EUR. Fee 1.00 EUR', -4500, null),
    ('Purchase at Route 66 150.00 EUR', null, null),
    // The number of a shop, of things, of a version.
    ('Purchase at Store 24. Balance 5.00 EUR', null, 500),
    ('Purchase of 3 items. Balance 5.00 EUR', null, 500),
    ('Purchase at Shop 17.2. Balance 5.00 EUR', null, 500),
  ],
  // Germany has the same currency, and so the same list of rules.
  'EUR de': [
    ('Du hast 23,60 € bei REWE ausgegeben', -2360, null),
    ('Du hast 50,00 € abgehoben', -5000, null),
    ('Bargeldauszahlung 50,00 EUR', -5000, null),
    ('Kartenumsatz 23,60 EUR, REWE', -2360, null),
    ('Eingezahlt 50,00 EUR', 5000, null),
    ('Eingehende Zahlung 50,00 €', 5000, null),
    ('Zahlung auf Ihr Konto 50,00 €', 5000, null),
    ('Abbuchung 60 Euro. Gebühr 3,00 €', -6000, null),
    ('Kartenzahlung 23,60 €. Karte gesperrt', null, null),
    ('Kartenzahlung 23,60 €. Falsche PIN', null, null),
    ('Kauf 23,60 € bei REWE. Verfügbarer Betrag 100,00 €', -2360, 10000),
    ('Kartenzahlung 23,60 EUR bei REWE', -2360, null),
    ('Kauf 23,60 € bei Markt. Kontostand: 1.684,20 €', -2360, 168420),
    ('Karte 1234: Zahlung 45 EUR', -4500, null),
    ('Lastschrift über 1.250,00 EUR. Kontostand 500,00 EUR', -125000, 50000),
    ('Abbuchung EUR 9,99 Beispiel Dienst', -999, null),
    ('Gebühr 1,50 EUR', -150, null),
    ('Gutschrift 100,00 € von Max Beispiel', 10000, null),
    ('Geldeingang 500,00 EUR', 50000, null),
    ('Erstattung 23,60 EUR REWE', 2360, null),
    ('Überweisung 80,00 EUR an Max Beispiel', -8000, null),
    ('Zahlung 23,60 EUR abgelehnt', null, null),
    ('Storno Zahlung 23,60 EUR', null, null),
    ('Rückbuchung Zahlung 23,60 EUR', null, null),
    ('Zahlung 23,60 EUR konnte nicht ausgeführt werden', null, null),
    ('Kartenzahlung 23,60 EUR fehlgeschlagen', null, null),
    ('Rücklastschrift 23,60 EUR Zahlung', null, null),
    ('Zahlung 100,00 EUR von Max Beispiel', null, null),
    ('Zahlung erhalten: 100,00 EUR', 10000, null),
    ('TAN 123456 für Zahlung 45,00 EUR', null, null),
    ('Zahlung 45,00 EUR fällig am 24.12.', null, null),
    ('Kartenzahlung 5,00 USD (4,60 EUR) Shop', -460, null),
  ],
};

/// The draft is right, but not for an account in euros.
const _inDollars = {'Purchase 5.00 USD at Shop', r'Purchase $5.00 at Shop'};

/// What the banks send most often, one amount each. Made up after their forms.
const _usual = <String, List<(String, int)>>{
  'RUB': [
    ('MIR-1234 12:30 Покупка 500р MAGNIT Баланс: 1200.50р', -50000),
    ('СЧЁТ1234 12:30 зачисление зарплаты 50000р Баланс: 51200.50р', 5000000),
    ('MIR-1234 12:30 Выдача 3000р ATM 60012345 Баланс: 1200р', -300000),
    ('MIR-1234 12:30 перевод 700р Баланс: 1200р', -70000),
    ('Покупка, карта *1234. 500 RUB. MAGNIT. Доступно 1200 RUB', -50000),
    ('Пополнение, счет RUB. 5000 RUB. Анна Н. Доступно 6200 RUB', 500000),
    ('Снятие наличных, карта *1234. 3000 RUB. Доступно 1200 RUB', -300000),
    ('Покупка 500 ₽, Магнит. Остаток: 1 200,50 ₽', -50000),
    ('**1234 Pokupka 500 RUR MAGNIT Ostatok 1200.50 RUR', -50000),
    (
      'Карта *1234: Оплата 500.00 RUB; MAGNIT; 24.12.2026 12:30, доступно 1200.50 RUB',
      -50000,
    ),
    (
      'Карта *1234: Поступление 5000.00 RUB; 24.12.2026 12:30, доступно 1200.50 RUB',
      500000,
    ),
    (
      'Списание со счета *1234 на сумму 500 ₽ в Пятёрочка. Остаток 1 200 ₽',
      -50000,
    ),
    ('Зачислен перевод 5 000 ₽ от Анны Н.', 500000),
    ('Оплата картой *1234 в Озон на 1 500 ₽', -150000),
    ('Возврат 500 ₽ от Ozon', 50000),
  ],
  'UAH': [
    ('−250.00 ₴ Сільпо\nБаланс 1 200.50 ₴', -25000),
    ('+5 000 ₴ Від: Олена П.\nБаланс 6 200.50 ₴', 500000),
    ('250.00UAH Продукти. Silpo 12:30 Бал. 1200.50UAH', -25000),
    ('Оплата 250.00 грн, картка *1234, Silpo. Залишок 1200.50 грн', -25000),
    ('Зняття готівки 1000 грн. Залишок 200.50 грн', -100000),
    ('Зарахування 5000 грн на картку *1234. Доступно 6200 грн', 500000),
    (
      'Покупка 250.00 UAH SILPO 24.12.2026 12:30. Доступний залишок 1200.50 UAH',
      -25000,
    ),
    ('Зарахування переказу 500 грн', 50000),
    ('Списання 99 ₴ Netflix', -9900),
  ],
  'PLN': [
    ('Płatność kartą 23,60 PLN w LIDL. Dostępne środki: 100,00 PLN', -2360),
    ('Zakup 23,60 PLN, LIDL WARSZAWA. Dostępne 100,00 PLN', -2360),
    ('Transakcja kartą *1234 na kwotę 23,60 PLN w BIEDRONKA', -2360),
    ('Wpływ na konto 5 000,00 PLN od FIRMA. Saldo 5 100,00 PLN', 500000),
    ('Wypłata z bankomatu 200,00 PLN. Dostępne 100,00 PLN', -20000),
    ('Płatność BLIK 45,00 zł w Allegro', -4500),
    ('Przelew przychodzący 500,00 zł od Jan Nowak', 50000),
    ('Przelew wychodzący 500,00 zł do Jan Nowak', -50000),
    ('Obciążenie rachunku *1234 kwotą 23,60 PLN', -2360),
    ('Otrzymano przelew 500,00 PLN', 50000),
    ('Zwrot 23,60 PLN z LIDL', 2360),
  ],
  'EUR': [
    ('You paid €23.60 at LIDL', -2360),
    ('Lidl\nPaid €23.60\nBalance: €100.00', -2360),
    ('You spent €23.60 at Lidl with your card ending 1234', -2360),
    ('Card payment of €23.60 to Netflix', -2360),
    ('LIDL\n€23.60 with Visa •••• 1234', -2360),
    ('You received €500.00 from Anna Sample', 50000),
    ('Your salary of €2,000.00 has been credited to your account', 200000),
    ('Cash withdrawal of €50.00 at ATM. Available balance €100.00', -5000),
    (
      'Transaction alert: EUR 23.60 was charged to your card *1234 at LIDL on 24.12.2026',
      -2360,
    ),
    ('Purchase approved: 23.60 EUR, LIDL', -2360),
    ('Refund of €23.60 from Amazon', 2360),
    ('Your account was debited EUR 23.60. Balance EUR 100.00', -2360),
    ('Direct debit €9.99 Spotify', -999),
  ],
  'EUR de': [
    ('Kartenzahlung 23,60 EUR bei REWE. Kontostand 100,00 EUR', -2360),
    ('Zahlung über 23,60 € mit Karte *1234 bei Lidl', -2360),
    ('Geldeingang 500,00 EUR von Max Beispiel', 50000),
    ('Gehalt 2.000,00 EUR eingegangen', 200000),
    ('Abhebung 50,00 EUR am Geldautomat. Verfügbar 100,00 EUR', -5000),
    ('Lastschrift 9,99 EUR Spotify', -999),
    ('-23,60 € REWE Berlin', -2360),
    ('Sie haben 23,60 € bei REWE bezahlt', -2360),
    ('Gutschrift über 500,00 EUR auf Ihr Konto', 50000),
    ('Kartenumsatz 23,60 EUR, REWE', -2360),
  ],
};

/// The draft or the parser leaves these to the user.
const _left = {
  // Words of both kinds, or of none.
  'Оплата 500 ₽ зачислена',
  'Оплата на счёт 500 ₽',
  'Перевод 1500р Иван П.',
  'Переказ 200 грн Олена П.',
  'Płatność na konto 500,00 zł',
  'Zwrot za zakup 23,60 PLN',
  'Payment to your account 50.00 EUR',
  'Purchase refund 50.00 EUR',
  'Payment received: 500.00 EUR',
  'Transfer 100.00 EUR to Anna Sample',
  'Zahlung auf Ihr Konto 50,00 €',
  'Überweisung 80,00 EUR an Max Beispiel',
  'Zahlung erhalten: 100,00 EUR',
  // At a shop it can be for a phone.
  '€500.00 paid in at Post Office',
  // Without `at` before it `Example` can be a name, and also `Contested`.
  '-1 200,50 ₽ Магнит',
  'Покупка 250р Пятёрочка',
  'VISA1234 12:30 Покупка 250р Магазин Баланс: 1000р',
  'MIR-1234 Покупка 250р Магазин. Баланс: 1000р',
  'ECMC1234 24.12.26 12:30 покупка 1250.50р Магазин',
  'Возврат 250р Магазин',
  'Повернення 45 грн Магазин',
  '-250.00₴ Аптека Приклад. Залишок 750.50₴',
  'Zwrot 23,60 zł Sklep',
  'Abbuchung EUR 9,99 Beispiel Dienst',
  'Карта *1234. 350 RUB. Пятёрочка. Покупка',
  '☕️ Aroma Kava\n-54.00₴',
  'Покупка: АТБ, Київ. 54,00 ₴',
  'Покупка 54,00 ₴. АТБ, Київ. Залишок 100,00 ₴',
  'Оплата 250.00 UAH. Магазин Приклад. Залишок 1 000.00 UAH',
  'Płatność kartą 23,60 PLN. Przykład Sklep. Dostępne: 1 684,20 PLN',
  // Words that are not known.
  'Оплата 500 ₽ в вашу пользу',
  'Пополнение телефона 100р',
  'Przelew od: Anna Nowak, 500,00 zł',
  'Payment 50.00 EUR in your favour',
  // One more sum.
  'Списание 5 000 рублей. Комиссия 50 ₽',
  'Покупка 5 000 рублей. Кешбэк 50 ₽',
  'Покупка 5.00 USD (450.00 RUB) Shop',
  'Покупка на сумму 1000 р. Комиссия 0 р.',
  'Списання 5 000 гривень. Комісія 50 ₴',
  'Списання 10.00 USD (415.00 UAH) Shop',
  'Płatność 5 000 złotych. Prowizja 50 zł',
  'Płatność 5,00 EUR (21,50 PLN) Shop',
  'Withdrawal 60 euros. Fee €3.00',
  'Purchase 5. Total 23.60 EUR',
  'Purchase 5.00 USD (4.60 EUR) at Shop',
  'Purchase 45.00 EUR. Fee 1.00 EUR',
  'Abbuchung 60 Euro. Gebühr 3,00 €',
  'Kartenzahlung 5,00 USD (4,60 EUR) Shop',
};

/// Every word of these is known, and still the number is not an amount that has
/// moved, or it is not clear where.
const _misleading = {
  'EUR': [
    'You got a payment of €5.00',
    'Offer. Purchase 5.00 EUR',
    'OFFER. Purchase 5.00 EUR',
    'Invoice: Payment €5.00',
    'Purchase from €5.00',
    'Contested\n-€5.00',
    'Card *1234. Purchase 5.00 EUR. Contested. Available 10.00 EUR',
    'Paid at Frozen, Contested. €5.00',
    'Discount\n-€5.00',
    'Payment 5.00 EUR. Instalments',
    'Payment of 12,99 € to your Mastercard',
    'Payment of 12,99 € to your Visa card',
    'Paid in Lidl €5.00',
    'Paid back €5.00',
    'Sent back €5.00',
    'Taken off €5.00',
    'Deposit 5.00 EUR at LIDL',
    'Payment 5.00 EUR to your savings account',
    'Payment to your account 500 EUR',
    'Payment 500 EUR from LIDL',
    'Purchase 5.00 EUR from LIDL',
    'Refund 5.00 EUR to LIDL',
    'Balance 5.00 EUR after payment',
    'Your account after payment 500 EUR',
    'Spent today 500.00 EUR',
    'Total payment 500 EUR',
    'No purchase 5.00 EUR',
    'Purchase 5.00 EUR at LIDL?',
    'Purchase 5.00 EUR at LIDL bounced',
    'Purchase 5.00 EUR at LIDL. Bounced',
    'Payment by 24.12.2026 50.00 EUR',
    'Payment .50 EUR',
    'Payment 5. 00 EUR',
    'Payment 10.000.00 EUR',
    'Payment 5.00 € 6.00 €',
    'Fee 0.00 EUR',
    'Salary payment 500.00 EUR',
    'Top-up 5.00 EUR at LIDL',
  ],
  'RUB': [
    'Счёт\nОплата 500 ₽',
    'Счет. Оплата 500 ₽',
    'Счёт: оплата 500 ₽',
    'Акция. Покупка от 500 ₽',
    'Покупка от 500 ₽',
    'Кэшбэк. 50 ₽ покупка',
    'Покупка 500 ₽. Рассрочка',
    'Долг. Оплата 500 ₽',
    'Вы получили счёт 500 ₽',
    'Покупка 500 ₽, карта *1234. Оспорена. Доступно 100 ₽',
    'Заморожено\nПокупка 500 ₽, карта *1234',
    'Скидка\n-100 ₽',
    'Оплата 500 ₽ на карту Visa',
    'Оплата 500 ₽. приостановлено',
    'Сумма 500 ₽. Оплата до 24.12.2026',
    'Остаток после оплаты 500 ₽',
    'Остаток после покупки в Магнит 500 ₽',
    'Доступно 500 ₽ для покупки',
    'Пополнение с карты 500 ₽',
    'Оплата 500 ₽ на карту от Анна',
    'Покупка 500 ₽ возвращена',
    'Минимальный платёж 500 ₽',
    'Пополнение 500 ₽ в МТС',
  ],
  'UAH': [
    'Рахунок\nОплата 500 ₴',
    'Поповнення з картки 500 ₴',
    'Списання 500 ₴ повернено',
    'Залишок після оплата 500 ₴',
  ],
  'PLN': [
    'Rata: Płatność 50,00 zł',
    'Zakup od 50 zł',
    'Wpłata 50 zł w Orange',
    'Saldo po zakupie 23,60 zł',
    'Do zapłaty 23,60 zł',
    'Płatność do 24.12.2026 23,60 zł',
    'Zakupy dnia 500 zł',
    'Wpływ z karty 50 zł',
    'Doładowanie 5 zł w Orange',
  ],
  'EUR de': [
    'Zahlung 12,99 € auf Ihrem Konto',
    'Zahlung 12,99 € auf Ihre Visa',
    'Zahlung bis 24.12.2026 50,00 EUR',
    'Kontostand nach Zahlung 50,00 EUR',
    'Zahlung an Ihr Konto 50,00 EUR',
    'Gutschrift nach Zahlung 50,00 EUR',
  ],
};

/// A purchase, a purchase at a shop, and what can stand next to it when the
/// money has not moved, or has come back.
const _notDone = <String, (String, List<String>)>{
  'RUB': (
    'Покупка 250р в Магазин',
    [
      'Отклонено',
      'отклонена',
      'Отказ',
      'Отмена',
      'отменена',
      'аннулирована', //
      'не проведена', 'не выполнена', 'Возврат', 'возвращена', 'Ошибка',
      'Недостаточно средств', 'Попытка', 'Подтвердите', 'сторнирована',
      'неуспешна',
      'отозвана',
      'ожидает оплаты',
      'Скидка',
      'Кэшбэк',
      'Кешбэк',
      'Рассрочка',
      'Задолженность',
      'Акция',
      'Долг',
      'Прервана',
      'Не завершена',
      'Незавершена',
      '⏳',
    ],
  ),
  'UAH': (
    'Оплата 250 грн у Магазин',
    [
      'Відхилено', 'відхилена', 'Відмова', 'Скасування', 'скасована', //
      'не проведена', 'Повернення', 'повернена', 'Помилка', 'анульована',
      'Недостатньо коштів',
      'Спроба',
      'Підтвердьте',
      'неуспішна',
      'Знижка', 'Розстрочка', 'Заборгованість', 'Борг', 'Перервана',
      'Зупинено',
    ],
  ),
  'PLN': (
    'Płatność 23,60 zł w Sklep',
    [
      'Odmowa', 'odrzucona', 'Nieudana', 'Anulowano', 'anulowana', 'Zwrot', //
      'zwrócona', 'nie powiodła się', 'niezrealizowana', 'Błąd', 'cofnięta',
      'Brak środków',
      'Próba',
      'Potwierdź',
      'Storno',
      'oczekuje',
      'Rabat', 'Zniżka', 'Faktura', 'Zadłużenie', 'Unieważniona',
      'Niezatwierdzona',
      'Zatrzymana',
    ],
  ),
  'EUR': (
    'Purchase 23.60 EUR at Shop',
    [
      'Declined', 'was declined', 'cancelled', 'canceled', 'Cancellation', //
      'reversed', 'Reversal', 'refunded', 'returned', 'failed', 'rejected',
      'refused', 'denied', 'was not made', "didn't go through", 'voided',
      'Discount', 'Invoice', 'Cashback', 'Promo', 'Instalment', 'Rescinded',
      'Unapproved',
      'Nullified',
      'Held',
      'could not be completed',
      'Unsuccessful',
      'Insufficient funds',
      'Attempted', 'Confirm', 'Approve', 'disputed', 'awaiting approval',
    ],
  ),
  'EUR de': (
    'Zahlung 23,60 EUR bei Markt',
    [
      'abgelehnt', 'Abgelehnt', 'Storno', 'storniert', 'Rückbuchung', //
      'zurückgebucht', 'zurückgegeben', 'Rückerstattung', 'fehlgeschlagen',
      'nicht ausgeführt', 'Keine Deckung', 'Versuch', 'widerrufen',
      'Rücklastschrift', 'Rückzahlung', 'erstattet', 'Bitte bestätigen',
      'ausstehend',
      'Rabatt',
      'Rechnung',
      'Ratenzahlung',
      'Abgewiesen',
      'Nichtausführung',
      'Unterbrochen',
    ],
  ),
};

/// What can be said of a payment in one word: a purchase, a shop, the words. The
/// app does not know them all, so none of them can be taken for a shop.
const _states = <String, (String, String, List<String>)>{
  'RUB': (
    'Покупка 5.00 ₽',
    'ЛЕНТА',
    [
      'Оспорена', //
      'Заморожена',
      'Заморожено',
      'Опротестована',
      'Арестована',
      'Откат',
      'Отзыв',
      'Спор',
      'Арест',
      'Заморозка',
      'Блокировка',
      'Приостановка',
      'Отсрочка',
      'Отложена',
      'Перенесена',
      'Отвергнута',
      'Прекращена',
      'Снята',
      'Аннуляция',
      'Закрыта',
      'Исправлена',
      'Проверка',
      'Проверяется',
      'Обрабатывается',
      'Мошенничество',
      'Подозрительная',
      'Тест',
      'Черновик',
      'Сбой',
      'Авария',
      'Резерв',
      'Недоступно',
      'Истекла',
      'Просрочка',
      'Опровергнута',
      'Удалена',
      'Приостановлена',
    ],
  ),
  'UAH': (
    'Оплата 5.00 ₴',
    'СІЛЬПО',
    [
      'Оскаржена', //
      'Заморожена',
      'Заарештована',
      'Відкат',
      'Спір',
      'Арешт',
      'Заморожування',
      'Блокування',
      'Відкладена',
      'Перенесена',
      'Припинена',
      'Знята',
      'Закрита',
      'Перевірка',
      'Обробляється',
      'Шахрайство',
      'Підозріла',
      'Збій',
      'Резерв',
      'Недоступно',
      'Прострочена',
      'Видалена',
      'Зупинена',
      'Відтермінована',
    ],
  ),
  'PLN': (
    'Płatność 5.00 zł',
    'ŻABKA',
    [
      'Zakwestionowana', //
      'Zamrożona',
      'Zamrożono',
      'Zajęta',
      'Odłożona',
      'Przeniesiona',
      'Przerwana',
      'Usunięta',
      'Zamknięta',
      'Spór',
      'Blokada',
      'Zajęcie',
      'Wstrzymanie',
      'Weryfikacja',
      'Sprawdzana',
      'Przetwarzana',
      'Oszustwo',
      'Podejrzana',
      'Awaria',
      'Rezerwacja',
      'Niedostępne',
      'Wygasła',
      'Zawieszona',
      'Unieważnienie',
      'Reklamacja',
    ],
  ),
  'EUR': (
    'Payment 5.00 EUR',
    'LIDL',
    [
      'Contested', //
      'Frozen',
      'Bounced',
      'Withheld',
      'Postponed',
      'Delayed',
      'Deferred',
      'Dropped',
      'Halted',
      'Interrupted',
      'Rollback',
      'Dispute',
      'Fraud',
      'Suspicious',
      'Processing',
      'Review',
      'Verification',
      'Test',
      'Draft',
      'Freeze',
      'Hold',
      'Undone',
      'Corrected',
      'Removed',
      'Deleted',
      'Terminated',
      'Closed',
      'Lapsed',
      'Timeout',
      'Unavailable',
      'Dishonoured',
      'Queried',
      'Investigated',
      'Bestritten',
      'Eingefroren',
      'Angehalten',
      'Verschoben',
      'Aufgeschoben',
      'Gestoppt',
      'Gelöscht',
      'Geschlossen',
      'Betrug',
      'Verdächtig',
      'Prüfung',
      'Sperrung',
      'Reklamation',
      'Pfändung',
      'Zurückgestellt',
      'Unterbrechung',
      'Ungeklärt',
    ],
  ),
};

/// What users write by hand: the first number, the first number with a
/// currency, the last number.
const _loose = [
  r'(?<amount>\d[\d., ]*)',
  r'(?<amount>\d[\d., ]*)\s*(?:EUR|€|UAH|грн|₴|PLN|zł|zl|RUB|руб|р|₽)',
  r'.*\s(?<amount>\d[\d.,]*)',
];

/// A word that no bank has, and a number.
List<String> _more(Random random) {
  String some(String letters) => [
    for (var i = 0; i < 4 + random.nextInt(6); i++)
      letters[random.nextInt(letters.length)],
  ].join();
  final word = some(
    const [
      'abcdefghijklmnoprstuwyz',
      'абвгдежзийклмнопрстуфхцчшыьэюя',
      'абвгґдеєжзиіїйклмнопрстуфхцчшьюя',
      'aąbcćdeęfghijklłmnńoóprsśtuwyzźż',
      'aäbcdefghijklmnoöprsßtuüvwz',
    ][random.nextInt(5)],
  );

  return [
    word,
    '${word[0].toUpperCase()}${word.substring(1)}',
    '${1 + random.nextInt(98)}',
    '${1 + random.nextInt(900)},${10 + random.nextInt(89)}',
  ];
}

void main() {
  final all = [
    for (final MapEntry(key: name, value: texts) in texts.entries)
      for (final text in texts) (currencies[name.split(' ').first]!, text),
    for (final MapEntry(key: name, value: texts) in _misleading.entries)
      for (final text in texts)
        (currencies[name.split(' ').first]!, (text, null, null)),
  ];

  /// A wrong number is worse than none.
  void expectNotWrong(
    NotificationTemplate template,
    Currency currency,
    _Text of, {
    required String by,
  }) {
    final (text, amount, balance) = of;
    final parsed = NotificationParser.parse(template, text, currency);
    if (parsed == null) return;

    expect(parsed.amount.minor, amount, reason: '"$text" by "$by"');
    if (parsed.balance != null) {
      expect(parsed.balance!.minor, balance, reason: '"$text" by "$by"');
    }
  }

  test('the draft of a text reads it, or leaves a field for the user', () {
    final left = <String>{};

    for (final (currency, (text, amount, balance)) in all) {
      final template = TemplateDraft.fromText(text, package: 'com.example');
      final isFilled = TemplateValidator.validate(template).isEmpty;
      final parsed = isFilled
          ? NotificationParser.parse(template, text, currency)
          : null;

      expect(parsed?.amount.minor, anyOf(isNull, amount), reason: text);
      if (amount != null && parsed == null) left.add(text);
      // The user sees that something is left to fill in.
      if (isFilled && parsed == null && !_inDollars.contains(text)) {
        expect(
          template.expenseIf == null && template.incomeIf == null ||
              NotificationParser.unknownWords(template, text).isNotEmpty,
          isTrue,
          reason: text,
        );
      }
      if (parsed != null) {
        expect(parsed.balance?.minor, balance, reason: text);
      }
    }

    expect(left, _left);
  });

  test('the draft of a text never reads another one wrong', () {
    for (final (currency, (sample, _, _)) in all) {
      final template = TemplateDraft.fromText(sample, package: 'com.example');
      if (TemplateValidator.validate(template).isNotEmpty) continue;

      for (final (other, text) in all) {
        if (other == currency) {
          expectNotWrong(template, currency, text, by: sample);
        }
      }
    }
  });

  test('a purchase that is not done is not read', () {
    for (final MapEntry(key: name, value: (purchase, marks))
        in _notDone.entries) {
      final currency = currencies[name.split(' ').first]!;
      final template = TemplateDraft.fromText(purchase, package: 'com.example');

      expect(
        NotificationParser.parse(template, purchase, currency)?.amount.minor,
        isNegative,
        reason: purchase,
      );
      for (final mark in marks) {
        for (final text in ['$mark: $purchase', '$purchase $mark']) {
          expect(
            NotificationParser.parse(template, text, currency),
            isNull,
            reason: text,
          );
        }
      }
    }
  });

  test('a word right after the amount is a shop only in capital letters', () {
    for (final MapEntry(key: code, value: (purchase, shop, words))
        in _states.entries) {
      final currency = currencies[code]!;

      for (final mark in [' ', ', ', '. ', '\n']) {
        final sample = '$purchase$mark$shop';
        final template = TemplateDraft.fromText(sample);
        expect(
          NotificationParser.parse(template, sample, currency)?.merchant,
          shop,
        );

        for (final word in words) {
          final text = '$purchase$mark$word';
          expect(
            NotificationParser.parse(template, text, currency),
            isNull,
            reason: text,
          );
        }
      }
    }
  });

  test('a refusal or a dispute in capital letters is not a shop', () {
    for (final (name, text) in [
      for (final word in ['ОСПОРЕНА', 'ЗАМОРОЖЕНА', 'ОТКАТ', 'СПОР', 'АРЕСТ'])
        ('RUB', 'Покупка 5.00 ₽, $word'),
      for (final word in ['ОСКАРЖЕНА', 'СПІР', 'АРЕШТ', 'ШАХРАЙСТВО'])
        ('UAH', 'Оплата 5.00 ₴, $word'),
      for (final word in ['ZAKWESTIONOWANA', 'ZAMROŻONA', 'SPÓR', 'BLOKADA'])
        ('PLN', 'Płatność 5.00 zł, $word'),
      for (final word in ['DECLINED', 'CONTESTED', 'BOUNCED', 'BESTRITTEN'])
        ('EUR', 'Payment 5.00 EUR, $word'),
    ]) {
      final (purchase, shop, _) = _states[name]!;
      final template = TemplateDraft.fromText('$purchase, $shop');

      expect(
        NotificationParser.parse(template, text, currencies[name]!),
        isNull,
        reason: text,
      );
    }
  });

  test('most of the usual texts are read, and none is read wrong', () {
    final lost = <String>[];

    for (final MapEntry(key: name, value: texts) in _usual.entries) {
      for (final (text, minor) in texts) {
        final parsed = NotificationParser.parse(
          TemplateDraft.fromText(text),
          text,
          currencies[name.split(' ').first]!,
        );

        expect(parsed?.amount.minor, anyOf(isNull, minor), reason: text);
        if (parsed == null) lost.add(text);
      }
    }

    final count = _usual.values.expand((texts) => texts).length;
    expect(lost.length / count, lessThan(0.23), reason: lost.join('\n'));
  });

  test('the draft of one purchase reads the other texts of the bank', () {
    final lost = <String>[];
    var count = 0;

    for (final MapEntry(key: bank, value: texts) in sameBankTexts.entries) {
      final currency = currencies[bank.substring(0, 3)]!;

      for (final (i, (sample, _, _)) in texts.indexed) {
        final template = TemplateDraft.fromText(sample);

        for (final (text, amount, balance) in texts) {
          final parsed = NotificationParser.parse(template, text, currency);
          expectNotWrong(template, currency, (
            text,
            amount,
            balance,
          ), by: sample);
          if (i > 0 || text == sample) continue;

          count++;
          if (parsed == null) lost.add(text);
        }
      }
    }

    expect(lost.length / count, lessThan(0.37), reason: lost.join('\n'));
  });

  test('one more word or number, and a text is not read', () {
    final random = Random(46);
    var checked = 0;

    for (final (name, text) in [
      for (final MapEntry(key: name, value: texts) in texts.entries)
        for (final (text, _, _) in texts) (name, text),
      for (final MapEntry(key: name, value: texts) in _usual.entries)
        for (final (text, _) in texts) (name, text),
      for (final MapEntry(key: name, value: texts) in sameBankTexts.entries)
        for (final (text, _, _) in texts) (name, text),
    ]) {
      final template = TemplateDraft.fromText(text);
      final currency = currencies[name.split(' ').first]!;
      final parsed = NotificationParser.parse(template, text, currency);
      if (parsed == null) continue;

      final shop = parsed.merchant;
      final shopAt = shop == null ? -1 : text.indexOf(shop);
      final shopEnd = shopAt + (shop?.length ?? 0);

      for (final at in [
        0,
        for (final space in RegExp(r'\s').allMatches(text)) space.end,
        text.length,
      ]) {
        for (final more in _more(random)) {
          final isNumber = RegExp(r'^\d').hasMatch(more);
          // `LIDL 24` is a name.
          if (isNumber && shop != null && at > shopAt && at <= shopEnd + 1) {
            continue;
          }
          // `63 500 ₽` is one number again.
          if (RegExp(r'^\d{1,3} \d{3}(?!\d)')
              .hasMatch('$more ${text.substring(at)}')) {
            continue;
          }

          final other = '${text.substring(0, at)} $more ${text.substring(at)}';
          final read = NotificationParser.parse(template, other, currency);
          checked++;
          // With a capital letter it can be a name, at the place of one.
          if (read != null && !isNumber && more[0] != more[0].toLowerCase()) {
            expect(read.merchant, contains(more), reason: other);
            expect(read.amount, parsed.amount, reason: other);
          } else {
            expect(read, isNull, reason: other);
          }
        }
      }
    }

    expect(checked, greaterThan(7000));
  });

  test('a loose template never reads a text wrong', () {
    for (final amount in _loose) {
      for (final (currency, text) in all) {
        final draft = TemplateDraft.fromText('Purchase 5.00 EUR');

        expectNotWrong(
          NotificationTemplate(
            package: 'com.example',
            amount: amount,
            expenseIf: draft.expenseIf,
            incomeIf: draft.incomeIf,
          ),
          currency,
          text,
          by: amount,
        );
      }
    }
  });
}
