import 'package:vektor_core/vektor_core.dart';

/// What a word of a bank says of the money.
enum WordKind {
  expense,
  income,
  balance,

  /// Of a balance too: `after the payment`.
  after,

  /// Stands before a shop.
  at,

  /// Stands before the one who has paid.
  from,

  /// Stands before the one who is paid.
  to,

  /// Joins other words, also in the name of a shop.
  link,

  /// Says nothing of the money.
  neutral,
}

/// All words that the app understands, in Russian, Ukrainian, Polish, English
/// and German. A text with any other word is not read, so what can mean "no",
/// "later" or "to somebody else" must not be here.
final Map<String, WordKind> bankWords = {
  for (final MapEntry(key: kind, value: words) in _words.entries)
    for (final word in words.split(RegExp(r'\s+'))) word: kind,
};

/// Words that say something else together. They are looked for first.
final bankPhrases = [
  for (final (kind, rule) in _phrases) (kind, ruleRegExp('\\b(?:$rule)\\b')),
];

const _phrases = [
  (WordKind.neutral, '(?:credit|debit|payment) (?:card|account)'),
  (
    WordKind.expense,
    'card transaction|transakcja (?:kartą|blik)|розрахунок карткою|direct debit'
        '|standing order|used to withdraw|(?:monthly|annual) fee',
  ),
  (WordKind.expense, 'charged to (?:your )?(?:card|account)'),
  (WordKind.neutral, 'on hold|sie haben'),
  // Only of a date: `zakupy dnia` is a sum of many.
  (WordKind.neutral, 'dni[au](?= \u0001)'),
  (WordKind.balance, 'available (?:credit|balance)|avail bal'),
  (WordKind.balance, 'stan konta|(?:dostępne|wolne) środki|dostępna kwota'),
  (WordKind.balance, '(?:new|current|account) balance'),
  // `На карте 500 ₽`, `На карте для оплаты 500 ₽`.
  (
    WordKind.balance,
    '(?:на (?:карте|сч[её]те|картці|рахунку)|na (?:koncie|karcie))'
        '(?=:? (?:[€\$£₴₽] ?)?\\d|:? ?\$| (?:для|na|do) )',
  ),
  (WordKind.balance, 'verfügbarer betrag'),
  (
    WordKind.expense,
    "you(?:['’]ve| have)? (?:paid|spent|withdrew|sent|transferred|bought)",
  ),
  (
    WordKind.expense,
    'вы (?:оплатили|заплатили|потратили|сняли|перевели|купили)',
  ),
  (
    WordKind.expense,
    'ви (?:оплатили|сплатили|витратили|зняли|переказали|купили)',
  ),
  (
    WordKind.income,
    'вы получили|вам вернули|ви отримали|вам повернули'
        '|added to your (?:account|balance)',
  ),
  (WordKind.expense, "you(?:['’]ve| have)? made an?|paid out"),
  (WordKind.income, 'paid in(?:to)?'),
  (WordKind.neutral, 'du hast'),
  (WordKind.income, "you(?:['’]ve| have)? got a refund"),
  (WordKind.expense, 'wypłata (?:gotówki|z bankomatu)'),
  (WordKind.income, "you(?:['’]ve| have)? received"),
  (WordKind.income, 'incoming payment|you topped up'),
  (WordKind.income, 'поступила оплата|входящ(?:ая оплата|ий плат[её]ж)'),
  (WordKind.income, 'вам перевели|вам переказали'),
  (WordKind.income, 'надійшла оплата|вхідний платіж'),
  (WordKind.income, 'przychodząca płatność|eingehende zahlung'),
];

/// The [text] without the phrases of the [kind]: in `incoming payment` the last
/// word alone would say the opposite.
String withoutPhrases(String text, WordKind kind) => [
  for (final (phraseKind, rule) in bankPhrases)
    if (phraseKind == kind) rule,
].fold(text, (text, rule) => text.replaceAll(rule, ''));

/// From an account of the user, and to it. A `payment to your account` is not
/// an expense, though all of its words are known.
final fromOwnAccount = ruleRegExp(
  '\\b(?:from (?:your )?(?:card|account|$_brands)'
  '|со? (?:вашей |вашего )?(?:карты|сч[её]та|$_brands)'
  '|з (?:вашої |вашого )?(?:картки|рахунк[ау]|$_brands)'
  '|z (?:twoje[jg]o? )?(?:karty|konta|rachunku|$_brands)'
  '|vo[nm] (?:ihrem |ihrer |dem |der )?(?:konto|karte|$_brands))\\b',
);
final toOwnAccount = ruleRegExp(
  '\\b(?:(?:to|into|in) (?:your |the )?(?:card|account|$_brands)'
  '|on (?:your |the )?account'
  '|на (?:вашу |ваш )?(?:карту|сч[её]т|картку|рахунок|$_brands)'
  '|na (?:twoj[eąa] |twój )?(?:konto|rachunek|kartę|$_brands)'
  '|(?:auf|zu|an|für) (?:ihre?m? |ihrer |das |dem |die |der )?'
  '(?:konto|karte|$_brands))\\b',
);
const _brands = 'visa|mastercard|maestro|mir|мир|amex';

/// Of the user's account, and also of a phone or for a hotel, which costs money.
final topUp = ruleRegExp(
  r'\b(?:top-?up|topped up|deposit|пополнение|поповнення|doładowanie|wpłata|einzahlung'
  r'|paid in(?:to)?)\b',
);

/// For the sign of a template: all words of one kind.
final expenseRule = _ruleOf(WordKind.expense);
final incomeRule = _ruleOf(WordKind.income);

String _ruleOf(WordKind kind) {
  final words = [
    for (final (phraseKind, rule) in _phrases)
      if (phraseKind == kind) rule,
    for (final MapEntry(key: word, value: wordKind) in bankWords.entries)
      // Of a card they are neutral, and alone they still say it.
      if (wordKind == kind)
        word == 'credit' || word == 'debit' || word == 'payment'
            ? '$word(?! card| account)'
            : word,
  ];

  return '\\b(?:${words.join('|')})\\b';
}

const _words = {
  WordKind.expense:
      'purchase payment debit debited withdrawal withdrawn charge charged '
      'spent used paid withdrew purchased deducted fee outgoing '
      'покупка покупки оплата оплаты оплачено оплачен оплачена платёж платеж '
      'списание списания списано снятие снято выдача комиссия исходящий '
      'исходящая исходящее потрачено выдано удержано '
      'витрачено сплачена оплачена '
      'купівля платіж сплата сплачено списання зняття видача комісія вихідний '
      'zakup zakupu płatność płatności zapłata zapłacono obciążenie '
      'zapłaciłeś zapłaciłaś wydano wydałeś wydałaś wypłacono pobrano '
      'obciążono opłata opłatę prowizja prowizję wychodzący wychodząca '
      'kauf einkauf zahlung kartenzahlung abbuchung abgebucht lastschrift '
      'barabhebung abhebung gebühr belastung belastet ausgehende ausgehend '
      'ausgang bezahlt ausgegeben abgehoben gesendet gezahlt eingekauft '
      'abgezogen kartenkauf dauerauftrag bargeldabhebung geldabhebung '
      'barauszahlung bargeldauszahlung kartenumsatz',
  WordKind.income:
      'credit credited received refund refunded reimbursed salary '
      'deposited income incoming topup top-up deposit '
      'зачисление зачисления зачислено зачислен зачислена поступление '
      'поступления поступил поступила поступило поступили зарплата зарплаты '
      'получен получена получено получены возврат возврата возвращен возвращён '
      'возвращена возвращено входящий входящая входящее пополнение '
      'зарахування зараховано зарахована надходження надійшов надійшла '
      'надійшло зарплатня отримано отримана отримали повернення повернено '
      'повернена повернуто вхідний вхідна поповнення '
      'wpływ wpłynęło wpłynęła uznanie otrzymano otrzymana otrzymane '
      'otrzymałeś otrzymałaś wpłynęły wpłacono zwrot zwrotu zwrócono '
      'zwrócona wynagrodzenie przychodzący '
      'przychodząca przychodzące doładowanie wpłata '
      'gutschrift gutgeschrieben eingang geldeingang zahlungseingang gehalt '
      'gehaltseingang überweisungseingang erhalten erstattung rückerstattung '
      'erstattet eingegangen eingehende '
      'eingehend eingehender einzahlung eingezahlt',
  WordKind.balance:
      'available balance bal left remaining '
      'осталось остаток ост баланс бал доступно доступный '
      'залишилось залишилося залишок зал доступний '
      'zostało saldo dostępne dostępny pozostało '
      'verfügbar kontostand restbetrag guthaben restguthaben',
  WordKind.after: 'after после після po nach',
  WordKind.at: 'at in в во у w we bei',
  WordKind.from: 'from от від od von z ze',
  WordKind.to: 'to do an',
  WordKind.link:
      'a the of and by for with on via '
      'и на по с со за из к для '
      'і й та з із зі '
      'i o na za przy przez dla '
      'am im mit vom zu zur für über der die das des dem den und um auf',
  WordKind.neutral:
      'service services your card account visa mastercard maestro mir amex '
      'amount sum is was has '
      'been transfer transaction operation date time ending nr ref atm cash '
      'contactless online successful successfully completed approved confirmed '
      'alert thank pending current main now '
      'через обслуживание средств средства коштів кошти blikiem '
      'услуг услуги послуг послуги usług usługi '
      'карта карты карте карту картой счёт счет счёта счета счёту счету счёте '
      'счете мир ваш ваша ваше вашей вашего вашу вашем сумма суммы сумму сумме '
      'суммой наличных наличные наличными банкомат банкомате банкомата перевод '
      'перевода операция операции операцию успешно выполнена выполнено '
      'проведена проведено совершена совершено одобрена одобрено дата время '
      'уведомления кредитная кредитной дебетовая дебетовой холд '
      'картка картки картці картку карткою рахунок рахунку рахунка вашої '
      'вашого сума суми суму готівки готівкою банкоматі переказ переказу '
      'операції '
      'операцію успішно виконано проведено схвалено час '
      'karta karty kartą kartę karcie konto konta koncie rachunek rachunku '
      'twoja twoje twój twojej twojego kwota kwoty kwotę kwotą kwocie gotówki '
      'gotówką wypłata bankomat bankomacie bankomatu przelew przelewu '
      'operacja operacji '
      'transakcja transakcji blik numer godz dokonano wykonano '
      'wykonana zrealizowano zrealizowana terminal '
      'wurde wurden haben hast '
      'karte karten kontos ihr ihre ihrer ihrem ihren ihres betrag höhe '
      'überweisung uhr datum bargeld geldautomat erfolgreich ausgeführt '
      'autorisiert',
};

/// Beginnings of the words with which the money may have not moved, or has come
/// back, or will move later. They are looked for in the whole text: the name of
/// a shop can be followed by one of them. Everywhere else such a word is just
/// not a known one.
const _notDoneStems =
    'declin denied deny reject refus cancel revers void fail unsuccess unable '
    'insufficient incorrect invalid exceed limit suspend frozen block error '
    'attempt abort disput chargeback unpaid expir schedul upcoming remind '
    'discount cashback instalment installment promo invoice '
    'request return overdue rescind unapprov nullif contest bounc withh '
    'postpon delay defer halted interrupt rollback fraud suspicious freez '
    'terminat lapsed timeout unavailabl dishono undone '
    'отклон отказ отмен аннулир сторн недостаточ неуспеш неудач невозмож ошиб '
    'попытк подтверд отозван ожида превыш лимит заблокир приостанов неверн '
    'скидк кэшб кешб рассрочк задолж акци долг '
    'оспор опротест заморож замороз арест аннул откат отзыв отложен отсроч '
    'перенесен отвергнут прекращен мошеннич подозрит авари недоступн истек '
    'опровергн удален блокиров '
    'предстоящ напомин запланир просроч прерван незаверш '
    'відхил відмов скасов скасув анульов недостат неуспіш невдал неможлив '
    'помилк спроб підтверд підтвер очіку перевищ ліміт заблоков призупин '
    'знижк розстрочк заборгов борг '
    'оскарж заарешт арешт відкат блокуван відкладен припинен шахрайств '
    'підозріл недоступн прострочен видален відтермін '
    'невірн неправильн нагадув запланов відклик перерван зупинен '
    'odmow odmów odrzuc anulow storn cofnię wycofan nieudan niepowodz '
    'niezrealiz niewystarcz błąd błęd przypomn zaplanow prób potwierdź oczek '
    'rabat zniżk faktur zadłuż '
    'zakwestion zamroż zajęt zajęci odłoż przeniesion przerwan usunięt '
    'blokad oszust podejrzan awari niedostępn wygas zawiesz reklamac '
    'przekrocz zablok wstrzym nieprawid odwoł unieważn niezatwierdz zatrzyman '
    'abgelehn ablehn rückbuch rückgebuch rücklast rückgab rückgäng rückzahl '
    'zurück versuch bestätigen ausstehend widerruf abgebroch gescheit fehl '
    'verweiger ungültig gesperrt sperr überschritt falsch fällig geplant '
    'rabatt rechnung ratenzahl '
    'bestritten eingefror angehalten verschoben aufgeschob gestoppt gelöscht '
    'betrug verdächt pfänd reklamat unterbrech ungeklärt '
    'erinner storno abgewiesen nichtausführ unterbroch';
const _notDoneWords =
    'not never cannot due will code passcode otp locked confirm approve '
    'awaiting waiting paused stopped held '
    'спор сбой '
    'не нет будет будут код кода пароль '
    'спір збій '
    'ні немає буде будуть '
    'spór '
    'nie brak będzie kod kodem hasło termin terminie terminu czeka '
    'nicht kein keine wird werden tan passwort';

final notDone = ruleRegExp(
  // `Payment by 24.12.2026` is still to be made.
  // `Purchase from €5.00` is of an offer.
  '\\b(?:(?:by|do|до|bis)\\s+\\d'
  '|(?:получили сч[её]т|отримали рахунок)\\b'
  '|(?:from|от|від|od|ab) (?:[€\$£₴₽]|[\\d .,]*\\d ?(?:[€\$£₴₽]|(?:zł|грн|р|руб'
  '|eur|pln|uah|rub|usd|gbp)\\b))'
  '|(?:${_notDoneWords.replaceAll(' ', '|')})\\b'
  '|(?:${_notDoneStems.replaceAll(' ', '|')})'
  "|[a-z]+n['’]t\\b)"
  // An invoice, but not `Счёт *1234`.
  '|(?:^|[\n.!])\\s*(?:сч[её]т|рахунок)\\s*(?:[\n.!:]\\s*(?![\\s*•№\\d])|\$)'
  '|(?:❌|✖|✗|🚫|⛔|🛑|↩|🔙|⚠|❗|⏳|⌛|🔒)',
);
