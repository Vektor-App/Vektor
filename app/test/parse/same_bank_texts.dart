/// What made-up banks send, a few texts of each in its own style, written
/// before the rules and the words that read them. The first one of a bank is the
/// purchase that a user makes a template from. The amounts and the balances are
/// in minor units.
const sameBankTexts = <String, List<(String text, int amount, int? balance)>>{
  'RUB 1': [
    (
      'Покупка 1 250 ₽, карта *4417. Перекрёсток. Доступно 23 410,15 ₽',
      -125000,
      2341015,
    ),
    (
      'Оплата 349 ₽, карта *4417. Яндекс Плюс. Доступно 23 061,15 ₽',
      -34900,
      2306115,
    ),
    (
      'Снятие наличных 5 000 ₽, карта *4417. Доступно 18 061,15 ₽',
      -500000,
      1806115,
    ),
    (
      'Пополнение 40 000 ₽, карта *4417. Доступно 58 061,15 ₽',
      4000000,
      5806115,
    ),
    (
      'Возврат 1 250 ₽, карта *4417. Перекрёсток. Доступно 59 311,15 ₽',
      125000,
      5931115,
    ),
    ('Списание 99 ₽, карта *4417. Доступно 59 212,15 ₽', -9900, 5921215),
    (
      'Покупка 80,50 ₽, карта *4417. Метро. Доступно 59 131,65 ₽',
      -8050,
      5913165,
    ),
  ],
  'RUB 2': [
    (
      'MIR-4417 24.12.26 18:02 Покупка 612.40р PYATEROCHKA 5531 Баланс: 8120.55р',
      -61240,
      812055,
    ),
    (
      'MIR-4417 24.12.26 19:40 Оплата 250р MTS Баланс: 7870.55р',
      -25000,
      787055,
    ),
    (
      'MIR-4417 25.12.26 09:11 Выдача 2000р ATM 60018804 Баланс: 5870.55р',
      -200000,
      587055,
    ),
    (
      'MIR-4417 25.12.26 12:00 Зачисление зарплаты 61300р Баланс: 67170.55р',
      6130000,
      6717055,
    ),
    (
      'MIR-4417 26.12.26 10:15 Списание 60р за уведомления Баланс: 67110.55р',
      -6000,
      6711055,
    ),
    (
      'MIR-4417 26.12.26 13:47 Возврат покупки 612.40р PYATEROCHKA 5531 Баланс: 67722.95р',
      61240,
      6772295,
    ),
  ],
  'UAH 1': [
    ('🛒 Сільпо\n-342.17₴\nБаланс 5 210.33₴', -34217, 521033),
    (
      '☕️ Львівська Майстерня Шоколаду\n-128.00₴\nБаланс 5 082.33₴',
      -12800,
      508233,
    ),
    ('💊 Аптека Доброго Дня\n-86.40₴\nБаланс 4 995.93₴', -8640, 499593),
    ('Від: Марія К.\n+1 000.00₴\nБаланс 5 995.93₴', 100000, 599593),
    ('🚕 Uklon\n-155.00₴\nБаланс 5 840.93₴', -15500, 584093),
    ('Зняття готівки\n-2 000.00₴\nБаланс 3 840.93₴', -200000, 384093),
    ('Поповнення картки\n+500.00₴\nБаланс 4 340.93₴', 50000, 434093),
  ],
  'UAH 2': [
    (
      'Оплата 415,20 грн. Картка *0932. АТБ, Київ. Залишок 9 304,10 грн',
      -41520,
      930410,
    ),
    (
      'Оплата 72,00 грн. Картка *0932. Нова Пошта, Київ. Залишок 9 232,10 грн',
      -7200,
      923210,
    ),
    (
      'Видача готівки 1 000,00 грн. Картка *0932. Залишок 8 232,10 грн',
      -100000,
      823210,
    ),
    (
      'Зарахування 15 000,00 грн. Картка *0932. Залишок 23 232,10 грн',
      1500000,
      2323210,
    ),
    (
      'Списання 25,00 грн. Картка *0932. Комісія. Залишок 23 207,10 грн',
      -2500,
      2320710,
    ),
    (
      'Повернення 72,00 грн. Картка *0932. Нова Пошта, Київ. Залишок 23 279,10 грн',
      7200,
      2327910,
    ),
  ],
  'PLN 1': [
    (
      'Zakup kartą *7120 na kwotę 54,99 PLN w ROSSMANN 214 WARSZAWA. Dostępne środki: 3 120,40 PLN',
      -5499,
      312040,
    ),
    (
      'Zakup BLIK na kwotę 129,00 PLN w allegro.pl. Dostępne środki: 2 991,40 PLN',
      -12900,
      299140,
    ),
    (
      'Wypłata z bankomatu kartą *7120 na kwotę 300,00 PLN. Dostępne środki: 2 691,40 PLN',
      -30000,
      269140,
    ),
    (
      'Przelew przychodzący na kwotę 4 800,00 PLN od FIRMA PRZYKŁAD. Dostępne środki: 7 491,40 PLN',
      480000,
      749140,
    ),
    (
      'Przelew wychodzący na kwotę 850,00 PLN do JAN PRZYKŁADOWY. Dostępne środki: 6 641,40 PLN',
      -85000,
      664140,
    ),
    (
      'Opłata za kartę na kwotę 7,00 PLN. Dostępne środki: 6 634,40 PLN',
      -700,
      663440,
    ),
  ],
  'PLN 2': [
    ('Płatność kartą\nŻabka Z4418\n-12,49 zł', -1249, null),
    ('Płatność kartą\nOrlen Stacja nr 882\n-210,00 zł', -21000, null),
    ('Płatność BLIK\nPyszne.pl\n-64,00 zł', -6400, null),
    ('Wypłata BLIK\n-100,00 zł', -10000, null),
    ('Przelew przychodzący\nAnna Przykładowa\n+250,00 zł', 25000, null),
    ('Zwrot\nZalando\n+199,00 zł', 19900, null),
  ],
  'EUR 1': [
    (
      'You spent €14.20 at Tesco Express. Your balance is €802.11.',
      -1420,
      80211,
    ),
    ('You spent €3.80 at Costa Coffee. Your balance is €798.31.', -380, 79831),
    ('You withdrew €50.00 from an ATM. Your balance is €748.31.', -5000, 74831),
    (
      'You received €120.00 from Mark Sample. Your balance is €868.31.',
      12000,
      86831,
    ),
    (
      'You got a refund of €14.20 from Tesco Express. Your balance is €882.51.',
      1420,
      88251,
    ),
    ('You sent €30.00 to Mark Sample. Your balance is €852.51.', -3000, 85251),
    (
      'You topped up €200.00 with Visa *1187. Your balance is €1,052.51.',
      20000,
      105251,
    ),
  ],
  'EUR 2': [
    (
      'Card transaction: EUR 32.10, SUPERVALU DUBLIN, 24/12/2026 17:21. Available: EUR 1,204.66',
      -3210,
      120466,
    ),
    (
      'Card transaction: EUR 9.99, NETFLIX.COM, 25/12/2026 08:00. Available: EUR 1,194.67',
      -999,
      119467,
    ),
    (
      'ATM withdrawal: EUR 80.00, O CONNELL STREET, 25/12/2026 14:09. Available: EUR 1,114.67',
      -8000,
      111467,
    ),
    (
      'Salary credit: EUR 2,450.00, 27/12/2026 06:00. Available: EUR 3,564.67',
      245000,
      356467,
    ),
    (
      'Direct debit: EUR 45.00, VODAFONE, 28/12/2026 06:00. Available: EUR 3,519.67',
      -4500,
      351967,
    ),
    (
      'Card purchase: EUR 18.75, EASONS, 28/12/2026 12:44. Available: EUR 3,500.92',
      -1875,
      350092,
    ),
  ],
  'EUR 3': [
    ('Du hast 23,45 € bei EDEKA ausgegeben.', -2345, null),
    ('Du hast 8,90 € bei Bäckerei Kamps ausgegeben.', -890, null),
    ('Du hast 50,00 € abgehoben.', -5000, null),
    ('Du hast 300,00 € von Max Beispiel erhalten.', 30000, null),
    ('Du hast 75,00 € an Max Beispiel gesendet.', -7500, null),
    ('Du hast 23,45 € von EDEKA zurückbekommen.', 2345, null),
  ],
  'EUR 4': [
    (
      'Kartenzahlung über 41,37 EUR bei dm-drogerie markt am 24.12.2026. Kontostand: 1.530,22 EUR',
      -4137,
      153022,
    ),
    (
      'Lastschrift über 59,90 EUR von Stadtwerke am 27.12.2026. Kontostand: 1.470,32 EUR',
      -5990,
      147032,
    ),
    (
      'Gutschrift über 2.100,00 EUR von Beispiel GmbH am 28.12.2026. Kontostand: 3.570,32 EUR',
      210000,
      357032,
    ),
    (
      'Bargeldauszahlung über 100,00 EUR am 28.12.2026. Kontostand: 3.470,32 EUR',
      -10000,
      347032,
    ),
    (
      'Kartenzahlung über 12,00 EUR bei Cinemaxx am 29.12.2026. Kontostand: 3.458,32 EUR',
      -1200,
      345832,
    ),
    (
      'Überweisung über 640,00 EUR an Hausverwaltung Beispiel am 01.01.2027. Kontostand: 2.818,32 EUR',
      -64000,
      281832,
    ),
  ],
  'RUB 3': [
    (
      'Кофемания\nПокупка 420 ₽, карта *8812\nОстаток 15 300 ₽',
      -42000,
      1530000,
    ),
    (
      'Лукойл АЗС 77\nПокупка 2 100 ₽, карта *8812\nОстаток 13 200 ₽',
      -210000,
      1320000,
    ),
    (
      'Банкомат\nСнятие 3 000 ₽, карта *8812\nОстаток 10 200 ₽',
      -300000,
      1020000,
    ),
    ('Иван П.\nВходящий перевод 1 000 ₽\nОстаток 11 200 ₽', 100000, 1120000),
    ('Ozon\nВозврат 799 ₽, карта *8812\nОстаток 11 999 ₽', 79900, 1199900),
    (
      'Мосэнергосбыт\nОплата услуг 1 540 ₽, карта *8812\nОстаток 10 459 ₽',
      -154000,
      1045900,
    ),
  ],
  'RUB 4': [
    ('Вы потратили 560 ₽ в Вкусвилл. На карте 7 800 ₽', -56000, 780000),
    ('Вы сняли 1 000 ₽ в банкомате. На карте 6 800 ₽', -100000, 680000),
    ('Вы получили 5 000 ₽ от Ольга К. На карте 11 800 ₽', 500000, 1180000),
    ('Вы перевели 700 ₽ Сергей М. На карте 11 100 ₽', -70000, 1110000),
    ('Вы потратили 120 ₽ в Додо Пицца. На карте 10 980 ₽', -12000, 1098000),
  ],
  'UAH 3': [
    (
      'Покупка 235.00 UAH, SILPO 41, 24.12 18:22, карта *5521. Баланс 4300.10 UAH',
      -23500,
      430010,
    ),
    (
      'Купівля 99.00 UAH, ROZETKA, 25.12 10:02, картка *5521. Баланс 4201.10 UAH',
      -9900,
      420110,
    ),
    (
      'Зняття готівки 500.00 UAH, ATM KYIV, 25.12 12:00, картка *5521. Баланс 3701.10 UAH',
      -50000,
      370110,
    ),
    (
      'Зарахування 8000.00 UAH, 26.12 09:00, картка *5521. Баланс 11701.10 UAH',
      800000,
      1170110,
    ),
    (
      'Комісія 15.00 UAH, 26.12 09:01, картка *5521. Баланс 11686.10 UAH',
      -1500,
      1168610,
    ),
  ],
  'PLN 3': [
    (
      'Transakcja kartą: 45,20 PLN, LIDL WARSZAWA. Saldo: 980,10 PLN',
      -4520,
      98010,
    ),
    ('Transakcja BLIK: 30,00 PLN, UBER EATS. Saldo: 950,10 PLN', -3000, 95010),
    ('Wypłata z bankomatu: 200,00 PLN. Saldo: 750,10 PLN', -20000, 75010),
    ('Wpływ: 3 000,00 PLN, Firma Testowa. Saldo: 3 750,10 PLN', 300000, 375010),
    ('Zwrot: 45,20 PLN, LIDL WARSZAWA. Saldo: 3 795,30 PLN', 4520, 379530),
    ('Obciążenie: 12,00 PLN, Netflix. Saldo: 3 783,30 PLN', -1200, 378330),
  ],
  'PLN 4': [
    ('Zapłacono 18,99 zł w Biedronka. Zostało 401,01 zł', -1899, 40101),
    ('Zapłacono 7,50 zł w Kiosk Ruch. Zostało 393,51 zł', -750, 39351),
    ('Otrzymano 100,00 zł od Ewa N. Zostało 493,51 zł', 10000, 49351),
    ('Wypłacono 50,00 zł z bankomatu. Zostało 443,51 zł', -5000, 44351),
    ('Pobrano opłatę 5,00 zł. Zostało 438,51 zł', -500, 43851),
  ],
  'EUR 5': [
    (
      'Dunnes Stores: €27.80 paid with card ••3391. €640.20 left.',
      -2780,
      64020,
    ),
    ('Irish Rail: €12.00 paid with card ••3391. €628.20 left.', -1200, 62820),
    (
      'ATM Grafton Street: €40.00 withdrawn with card ••3391. €588.20 left.',
      -4000,
      58820,
    ),
    ('Jane Sample: €60.00 received. €648.20 left.', 6000, 64820),
    ('Penneys: €15.00 refunded to card ••3391. €663.20 left.', 1500, 66320),
  ],
  'EUR 6': [
    (
      'Purchase of 9.80 EUR at Starbucks on 24 Dec. Account balance 210.55 EUR',
      -980,
      21055,
    ),
    (
      'Purchase of 31.00 EUR at Zara on 25 Dec. Account balance 179.55 EUR',
      -3100,
      17955,
    ),
    (
      'Cash withdrawal of 20.00 EUR on 25 Dec. Account balance 159.55 EUR',
      -2000,
      15955,
    ),
    (
      'Deposit of 500.00 EUR on 26 Dec. Account balance 659.55 EUR',
      50000,
      65955,
    ),
    (
      'Monthly fee of 4.90 EUR on 27 Dec. Account balance 654.65 EUR',
      -490,
      65465,
    ),
  ],
  'EUR 7': [
    ('REWE Markt\n-18,24 €\nVerfügbar: 412,00 €', -1824, 41200),
    ('Deutsche Bahn\n-49,00 €\nVerfügbar: 363,00 €', -4900, 36300),
    ('Bargeldabhebung\n-30,00 €\nVerfügbar: 333,00 €', -3000, 33300),
    ('Gehalt\n+1.900,00 €\nVerfügbar: 2.233,00 €', 190000, 223300),
    ('Erika Beispiel\n+25,00 €\nVerfügbar: 2.258,00 €', 2500, 225800),
  ],
  'EUR 8': [
    (
      'Sie haben mit Ihrer Karte *7742 bei ALDI SÜD 22,10 EUR bezahlt.',
      -2210,
      null,
    ),
    (
      'Sie haben mit Ihrer Karte *7742 bei Rossmann 6,45 EUR bezahlt.',
      -645,
      null,
    ),
    ('Sie haben mit Ihrer Karte *7742 50,00 EUR abgehoben.', -5000, null),
    ('Sie haben 80,00 EUR von Max Beispiel erhalten.', 8000, null),
    ('Ihre Karte *7742 wurde mit 3,00 EUR belastet.', -300, null),
  ],
  'RUB 5': [
    (
      'Оплата в Магнит на 389,90 ₽. Карта **2290. Доступно: 6 120,00 ₽',
      -38990,
      612000,
    ),
    (
      'Оплата в Лента на 1 204,00 ₽. Карта **2290. Доступно: 4 916,00 ₽',
      -120400,
      491600,
    ),
    (
      'Снятие наличных на 2 000,00 ₽. Карта **2290. Доступно: 2 916,00 ₽',
      -200000,
      291600,
    ),
    ('Перевод от Анна С. на 3 000,00 ₽. Доступно: 5 916,00 ₽', 300000, 591600),
    (
      'Пополнение на 10 000,00 ₽ через банкомат. Карта **2290. Доступно: 15 916,00 ₽',
      1000000,
      1591600,
    ),
    (
      'Возврат из Магнит на 389,90 ₽. Карта **2290. Доступно: 16 305,90 ₽',
      38990,
      1630590,
    ),
  ],
  'RUB 6': [
    ('Списано 199 ₽ за Кинопоиск. Осталось 2 340 ₽', -19900, 234000),
    ('Списано 640 ₽ за Самокат. Осталось 1 700 ₽', -64000, 170000),
    ('Списано 59 ₽ за обслуживание. Осталось 1 641 ₽', -5900, 164100),
    ('Начислена зарплата 45 000 ₽. Осталось 46 641 ₽', 4500000, 4664100),
    ('Снято 5 000 ₽. Осталось 41 641 ₽', -500000, 4164100),
  ],
  'UAH 4': [
    ('Ви витратили 164 ₴ у Фора. Доступно 2 870 ₴', -16400, 287000),
    ('Ви витратили 90 ₴ у Аптека Подорожник. Доступно 2 780 ₴', -9000, 278000),
    ('Ви зняли 500 ₴ у банкоматі. Доступно 2 280 ₴', -50000, 228000),
    ('Ви отримали 1 200 ₴ від Ірина Л. Доступно 3 480 ₴', 120000, 348000),
    ('Вам повернули 90 ₴. Доступно 3 570 ₴', 9000, 357000),
  ],
  'UAH 5': [
    (
      'Розрахунок карткою 78.50 грн, NOVUS, KYIV. Залишок: 1520.00 грн',
      -7850,
      152000,
    ),
    (
      'Розрахунок карткою 210.00 грн, EPICENTR, LVIV. Залишок: 1310.00 грн',
      -21000,
      131000,
    ),
    ('Видача готівки 300.00 грн. Залишок: 1010.00 грн', -30000, 101000),
    ('Поповнення рахунку 2000.00 грн. Залишок: 3010.00 грн', 200000, 301000),
    (
      'Повернення коштів 78.50 грн, NOVUS, KYIV. Залишок: 3088.50 грн',
      7850,
      308850,
    ),
  ],
  'PLN 5': [
    (
      'Karta *6610: płatność 39,90 PLN, EMPIK KRAKÓW, 24.12.2026. Dostępne saldo: 1 410,00 PLN',
      -3990,
      141000,
    ),
    (
      'Karta *6610: płatność 12,00 PLN, COSTA COFFEE, 25.12.2026. Dostępne saldo: 1 398,00 PLN',
      -1200,
      139800,
    ),
    (
      'Karta *6610: wypłata gotówki 100,00 PLN, 25.12.2026. Dostępne saldo: 1 298,00 PLN',
      -10000,
      129800,
    ),
    (
      'Konto *0071: uznanie 2 700,00 PLN, 28.12.2026. Dostępne saldo: 3 998,00 PLN',
      270000,
      399800,
    ),
    (
      'Konto *0071: przelew wychodzący 600,00 PLN, 29.12.2026. Dostępne saldo: 3 398,00 PLN',
      -60000,
      339800,
    ),
  ],
  'PLN 6': [
    ('Carrefour Express\nWydałeś 27,35 zł kartą *1904', -2735, null),
    ('MPK Bilety\nWydałeś 4,60 zł kartą *1904', -460, null),
    ('Allegro\nWydałeś 88,00 zł BLIKIEM', -8800, null),
    ('Tomasz Testowy\nOtrzymałeś 40,00 zł', 4000, null),
    ('Carrefour Express\nZwrot 27,35 zł na kartę *1904', 2735, null),
  ],
  'EUR 9': [
    (
      'Your card ending 6072 was used at Boots for €11.99. Available balance: €95.31',
      -1199,
      9531,
    ),
    (
      'Your card ending 6072 was used at Trinity Books for €8.00. Available balance: €87.31',
      -800,
      8731,
    ),
    (
      'Your card ending 6072 was used to withdraw €20.00. Available balance: €67.31',
      -2000,
      6731,
    ),
    (
      'Your account was credited with €700.00. Available balance: €767.31',
      70000,
      76731,
    ),
    (
      'Your account was debited by €35.00. Available balance: €732.31',
      -3500,
      73231,
    ),
  ],
  'EUR 10': [
    ('Hi Sam, you spent €6.70 at Insomnia. Balance: €54.00', -670, 5400),
    ('Hi Sam, you spent €22.15 at Lidl. Balance: €31.85', -2215, 3185),
    (
      'Hi Sam, you received €50.00 from Kate Sample. Balance: €81.85',
      5000,
      8185,
    ),
    ('Hi Sam, you withdrew €20.00. Balance: €61.85', -2000, 6185),
  ],
  'EUR 11': [
    (
      'Kauf: 17,80 EUR, Thalia, 24.12.2026, Karte *9034. Saldo: 604,10 EUR',
      -1780,
      60410,
    ),
    (
      'Kauf: 65,00 EUR, MediaMarkt, 25.12.2026, Karte *9034. Saldo: 539,10 EUR',
      -6500,
      53910,
    ),
    (
      'Abhebung: 40,00 EUR, Geldautomat, 25.12.2026, Karte *9034. Saldo: 499,10 EUR',
      -4000,
      49910,
    ),
    (
      'Gutschrift: 17,80 EUR, Thalia, 27.12.2026, Karte *9034. Saldo: 516,90 EUR',
      1780,
      51690,
    ),
    (
      'Dauerauftrag: 450,00 EUR, Vermieter Beispiel, 01.01.2027. Saldo: 66,90 EUR',
      -45000,
      6690,
    ),
  ],
};
