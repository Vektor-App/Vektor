import 'dart:math';

import 'package:vektor_core/vektor_core.dart';

import 'amount_text.dart';
import 'bank_text.dart';
import 'bank_words.dart';

/// A part of a text, from [start] to [end].
typedef Span = ({int start, int end});

/// A number that is not a date, a time or a part of a card.
class BankNumber {
  const BankNumber._({
    required this.digits,
    required this.span,
    required this.text,
    required this.sign,
    required this.currencies,
    required this.isMoney,
  });

  final Span digits;

  /// With the sign and the currency.
  final Span span;
  final String text;

  /// 1 or -1. Null when the number has none of its own.
  final int? sign;

  /// What the currency next to it can be. Null when there is none.
  final Set<String>? currencies;

  /// Whether it can be an amount: it has a currency, or is right after a word
  /// of the bank, and is surely one whole number.
  final bool isMoney;
}

/// A text of a bank, taken apart: what is a number, and what is known by its
/// form.
class BankText {
  BankText._(this.plain, this._grouped)
    : _text = _forms.fold(
        plain,
        (text, form) =>
            text.replaceAllMapped(form, (match) => _hidden * match[0]!.length),
      );

  /// Null for a text that is too long.
  static BankText? of(String text) => text.length > maxBankTextLength
      ? null
      : BankText._(plainBankText(text), groupedBankText(text));

  final String plain;
  final String _grouped;

  /// [plain] with [_hidden] in place of dates, times, cards and accounts.
  final String _text;

  late final List<BankNumber> numbers = [
    for (final match in _number.allMatches(_text)) _read(match),
  ];

  BankNumber _read(Match match) {
    final before = _text.substring(max(0, match.start - _reach), match.start);
    final after = _text.substring(
      match.end,
      min(_text.length, match.end + _reach),
    );
    final left = currencyAtEnd.firstMatch(before);
    final right = currencyAtStart.firstMatch(after);
    final written = [
      for (final currency in [left, right].nonNulls) currenciesOf(currency[1]!),
    ];
    final currencies = written.isEmpty
        ? null
        : written.reduce((a, b) => a.intersection(b));
    final sign = signBefore(_text, match.start);
    final signAt = sign == null
        ? null
        : before.lastIndexOf(RegExp('[+−–-]')) + match.start - before.length;

    // `VISA1234`, `3D`, `5.00-`.
    final isCut =
        left == null && _attachedBefore.hasMatch(before) ||
        _cutBefore.hasMatch(before) ||
        _cutAfter.hasMatch(after) ||
        // `24.12` without a year.
        written.isEmpty && _shortDate.hasMatch(match[0]!);
    // `Route 66 150.00`: a plain space can part two numbers. The bank itself
    // often keeps the thousands together with a space that does not break.
    final canBeTwo = _grouped.substring(match.start, match.end).contains(' ');

    return BankNumber._(
      digits: (start: match.start, end: match.end),
      span: (
        start: signAt ?? match.start - (left == null ? 0 : left[0]!.length),
        end: match.end + (right == null ? 0 : right[0]!.length),
      ),
      text: match[0]!,
      sign: sign,
      currencies: currencies,
      isMoney:
          !isCut &&
          (!_isLeftFor(match.start) || _isBalanceAfter(match)) &&
          (left != null ||
              sign != null ||
              currencies != null &&
                  (!canBeTwo || _afterForm.hasMatch(before)) ||
              _isAfterWord(before)),
    );
  }

  /// `Available on your card for payment`: nothing is paid. It is not clear what
  /// a number is with a word of a balance and then one of an operation between
  /// it and the one before.
  bool _isLeftFor(int numberStart) {
    final before = _text.substring(0, numberStart);
    final between = before.substring(before.lastIndexOf(_digit) + 1);

    return wordsOf(between)
        .map((word) => word.kind)
        .skipWhile((kind) => kind != WordKind.balance)
        .any((kind) => kind == WordKind.expense || kind == WordKind.income);
  }

  /// `Balance after payment €95.00` at the end of a text with another sum before
  /// it: the operation is that one. With any other number it is not clear which
  /// one is the payment.
  bool _isBalanceAfter(Match match) {
    final all = _number.allMatches(_text).toList();
    if (all case [final amount, final last]
        when last.start == match.start && amount[0] != match[0]) {
      return _balanceAfter.hasMatch(_text.substring(0, match.start)) &&
          (currencyAtEnd.hasMatch(_text.substring(0, amount.start)) ||
              currencyAtStart.hasMatch(_text.substring(amount.end)));
    }

    return false;
  }

  /// Right after the beginning or a known word, but not after one that stands
  /// before a name: `at 24`.
  static bool _isAfterWord(String before) {
    final rest = before.replaceFirst(_marks, '');
    if (rest.isEmpty) return true;

    final word = wordsOf(rest).lastOrNull;
    final kind = word?.span.end == rest.length ? word?.kind : null;

    return kind != null && !beforeName.contains(kind);
  }

  /// Whether the nearest word that says something of the money is one of a
  /// balance.
  bool isBalance(BankNumber number) {
    final all = _text.substring(0, number.span.start);
    if (_balanceAfter.hasMatch(all)) return true;

    // `Bal. 5.00`
    final before = _balanceBefore.hasMatch(all)
        ? all.replaceFirst(_abbreviation, '')
        : all;
    bool isMoneyWord(BankWord word) =>
        word.kind == WordKind.balance ||
        word.kind == WordKind.expense ||
        word.kind == WordKind.income;

    final nearest =
        wordsOf(before.split(_sentenceEnd).last)
            .where(isMoneyWord)
            .lastOrNull ??
        _after(number);

    return nearest?.kind == WordKind.balance;
  }

  /// The word right after the [number], if it does not begin with another one:
  /// `$50 left`, but not `$5 balance: $50`.
  BankWord? _after(BankNumber number) {
    final after = _text.substring(number.span.end);
    final word = wordsOf(after).firstOrNull;
    final isAlone =
        word != null && !_numberNext.hasMatch(after.substring(word.span.end));

    return isAlone ? word : null;
  }

  /// The first number that the [rule] of a template takes as [group] and that is
  /// a balance, or is not one. Null when there is no such whole number.
  BankNumber? take(String rule, String group, {required bool isBalance}) {
    for (final span in _spansOf(rule, group)) {
      final digits = _digits.firstMatch(plain.substring(span.start, span.end));
      if (digits == null) continue;

      for (final number in numbers) {
        if (number.digits.start == span.start + digits.start &&
            number.digits.end == span.start + digits.end &&
            number.isMoney &&
            this.isBalance(number) == isBalance) {
          return number;
        }
      }
    }

    return null;
  }

  /// The first shop that the [rule] finds, see [_shopAt].
  Span? takeMerchant(String rule, {bool inAnyCase = false}) =>
      _spansOf(rule, 'merchant')
          .map((span) => _shopAt(span.start, span.end, inAnyCase))
          .nonNulls
          .firstOrNull;

  /// The name that begins at [from]: up to a mark, a known word, a card or a
  /// sum. Null when there is none.
  Span? _shopAt(int from, int to, bool inAnyCase) {
    final start = _spaces.matchAsPrefix(plain, from)!.end;
    if (start >= to) return null;

    var end = to;
    void endAt(int at) => end = at < end ? max(at, start) : end;

    final mark = _merchantEnd.allMatches(_text, start).firstOrNull;
    if (mark != null) endAt(mark.start);
    for (final number in numbers) {
      final isName =
          number.currencies == null &&
          number.sign == null &&
          !number.text.contains(RegExp('[^0-9]'));
      if (!isName && number.span.end > start) endAt(number.span.start);
    }
    for (final word in _words) {
      final isName = switch (word.kind) {
        null || WordKind.link => true,
        final kind => beforeName.contains(kind),
      };
      // `at Cafe for 5`: the number is not of the shop.
      final isBeforeNumber =
          word.kind == WordKind.link &&
          _spaceNumber.matchAsPrefix(_text, word.span.end) != null;
      if ((!isName || isBeforeNumber) && word.span.end > start) {
        endAt(word.span.start);
      }
    }

    // The words before the mark can belong to it: `LIDL by card`.
    final words = _wordsIn(start, end);
    final last = words.where((word) => word.kind == null).lastOrNull;
    if (last == null) return null;

    // `The Corner`, but `from Anna` is not a shop with such a name.
    final first = words.first;
    if (first.kind != null &&
        (first.kind != WordKind.link || !_isBig(first.text[0]))) {
      return null;
    }

    final next = words.where((word) => word.span.start >= last.span.end);
    if (next.isNotEmpty) end = next.first.span.start;
    end = start + plain.substring(start, end).trimRight().length;

    // `at 31 Cafe`
    if (plain.substring(start, first.span.start).contains(_digit)) return null;

    // Only the letters tell a name from a word that the app does not know. After
    // `at` it is a capital one: not `at Cafe bounced`. Anywhere else, as in
    // `5.00 EUR, Contested`, only capital ones. `example.com` is a name by its
    // form.
    final before = _words.where((word) => word.span.end <= start).lastOrNull;
    final isAfterAt =
        before != null &&
        beforeName.contains(before.kind) &&
        _colon.hasMatch(plain.substring(before.span.end, start));
    final isFirst = _sentenceStart.hasMatch(plain.substring(0, start));
    final isName = words
        .where((word) => word.kind == null)
        .every(
          (word) =>
              _isBig(isAfterAt ? word.text[0] : word.text) ||
              !isFirst && _isSite(word.span.start, word.span.end),
        );
    // The user has said that a shop is here.
    if (inAnyCase &&
        (_isAfterAmount(start) || isFirst && _isWholeSentence(end))) {
      return (start: start, end: end);
    }

    return isName && (isAfterAt || !_isBig(plain))
        ? (start: start, end: end)
        : null;
  }

  bool _isAfterAmount(int start) => numbers.any(
    (number) =>
        number.isMoney &&
        number.span.end <= start &&
        _onlyMarks.hasMatch(plain.substring(number.span.end, start)) &&
        !isBalance(number),
  );

  /// `Contested purchase 5.00` does not begin with a shop.
  bool _isWholeSentence(int end) =>
      _sentenceStop.matchAsPrefix(plain, end) != null;

  late final List<BankWord> _words = [
    for (final word in wordsOf(_text))
      // In `Z4418` it is not the word `z`.
      _digit.matchAsPrefix(_text, word.span.end) == null
          ? word
          : (text: word.text, kind: null, span: word.span),
  ];

  List<BankWord> _wordsIn(int start, int end) => [
    for (final word in _words)
      if (word.span.start >= start && word.span.end <= end) word,
  ];

  bool _isSite(int start, int end) =>
      _siteEnd.hasMatch(plain.substring(end)) ||
      _siteStart.hasMatch(plain.substring(0, start));

  /// `ß` has no capital letter.
  static bool _isBig(String text) =>
      text == text.toUpperCase() && text != text.toLowerCase();

  /// The kind of the word before the [span].
  WordKind? kindBefore(Span span) =>
      _words.where((word) => word.span.end <= span.start).lastOrNull?.kind;

  /// Whether a date in it is after [day], or is none. One without a year is the
  /// nearest to [day].
  bool hasDateAfter(LocalDate day) =>
      _dates.expand((form) => form.allMatches(plain)).any((match) {
        int? read(String name) => match.groupNames.contains(name)
            ? int.tryParse(match.namedGroup(name) ?? '')
            : null;
        final month =
            read('m') ??
            1 +
                _months.indexWhere(
                  (names) =>
                      names.matchAsPrefix(match.namedGroup('name')!) != null,
                );
        final year = read('y');

        try {
          final dates = [
            for (final y
                in year == null
                    ? [day.year - 1, day.year, day.year + 1]
                    : [year < 100 ? 2000 + year : year])
              day.daysUntil(LocalDate(y, month, read('d')!)),
          ]..sort((a, b) => a.abs().compareTo(b.abs()));

          return dates.first > 0;
        } on FormatException {
          return true;
        }
      });

  /// What is left without the [spans]: the text, and whether there is more in
  /// it than words, such as a number or a picture.
  ({String text, bool hasMore}) without(Iterable<Span> spans) {
    final text = spans.fold(
      _text,
      (text, span) => text.replaceRange(
        span.start,
        span.end,
        _hidden * (span.end - span.start),
      ),
    );

    return (text: text, hasMore: _more.hasMatch(text.replaceAll(_word, '')));
  }

  /// Where the [group] of a rule can be. A match says only its text, and that can
  /// be in it twice. The next match can begin inside of this one.
  Iterable<Span> _spansOf(String rule, String group) sync* {
    final regExp = ruleRegExp(rule);
    var from = 0;

    while (true) {
      final match = regExp.allMatches(plain, from).firstOrNull;
      if (match == null || !match.groupNames.contains(group)) return;

      final value = match.namedGroup(group) ?? '';
      if (value.isNotEmpty) {
        for (final found in value.allMatches(match[0]!)) {
          yield (
            start: match.start + found.start,
            end: match.start + found.end,
          );
        }
      }
      from = match.start + 1;
      if (from > plain.length) return;
    }
  }

  static const _reach = 60;
}

typedef BankWord = ({String text, WordKind? kind, Span span});

/// The words and the phrases of a [text]. The kind is null for one that the app
/// does not know.
Iterable<BankWord> wordsOf(String text) {
  final found = <BankWord>[
    for (final (kind, rule) in bankPhrases)
      for (final match in rule.allMatches(text))
        (
          text: match[0]!,
          kind: kind,
          span: (start: match.start, end: match.end),
        ),
  ];

  for (final match in _word.allMatches(text)) {
    if (found.any(
      (word) => word.span.start <= match.start && match.end <= word.span.end,
    )) {
      continue;
    }

    found.add((
      text: match[0]!,
      kind: bankWords[match[0]!.toLowerCase()],
      span: (start: match.start, end: match.end),
    ));
  }

  return found..sort((a, b) => a.span.start.compareTo(b.span.start));
}

/// Whether nothing in the [text] says that the money has come.
bool canBeExpense(String text) =>
    !wordsOf(text).any((word) => word.kind == WordKind.income) &&
    !toOwnAccount.hasMatch(withoutPhrases(text, WordKind.expense));

/// Whether nothing in the [text] says that the money has gone.
bool canBeIncome(String text) =>
    !wordsOf(text).any((word) => word.kind == WordKind.expense) &&
    !fromOwnAccount.hasMatch(text);

/// With groups of thousands, or without any.
const amountRule =
    r"(?<!\d|\d[.,])(?:\d{1,3}(?:[ .,'’]\d{3})+|\d{1,3}(?:,\d{2})+,\d{3}|\d+)"
    r'(?:[.,]\d{1,3})?(?![.,]?\d)';

/// The words with a name after them.
const beforeName = {WordKind.at, WordKind.from, WordKind.to};

/// Stands for what is known by its form.
const _hidden = '\u0001';

final _number = RegExp(amountRule);
final _digits = RegExp(r'\d(?:.*\d)?', dotAll: true);
final _word = RegExp(
  r"\p{L}[\p{L}\p{M}]*(?:['’-]\p{L}[\p{L}\p{M}]*)*",
  unicode: true,
);
final _spaceNumber = RegExp(r' *\d');
final _spaces = RegExp(r'\s*');
final _marks = RegExp(r'[\s.,:;!?(+−–-]+$');
final _shortDate = RegExp(r'^(?:0?[1-9]|[12]\d|3[01])\.(?:0[1-9]|1[0-2])$');
final _abbreviation = RegExp(r'\. ?$');
final _balanceBefore = RegExp(
  '(?<!\\p{L})(?:${[for (final word in bankWords.entries)
    if (word.value == WordKind.balance) word.key].join('|')})\\. ?\$',
  caseSensitive: false,
  unicode: true,
);

/// Only of what is there, not of what is left to spend.
final _balanceAfter = RegExp(
  '(?<!\\p{L})(?:balance|bal|баланс|остаток|залишок|saldo|kontostand)'
  ' (?:${_wordsOf(WordKind.after)}) (?:your |the )?'
  '(?:${_wordsOf(WordKind.expense)}|${_wordsOf(WordKind.income)}):? ?'
  '(?:$currencyPattern ?)?\$',
  caseSensitive: false,
  unicode: true,
);
String _wordsOf(WordKind kind) => [
  for (final word in bankWords.entries)
    if (word.value == kind) word.key,
].join('|');
final _onlyMarks = RegExp(r'^[\s,;.:–—-]*$');
final _sentenceStop = RegExp(r'\s*(?:[.!?](?:\s|$)|\n|$)');
final _numberNext = RegExp('^\\W*(?:$currencyPattern ?)?\\d', unicode: true);
final _afterForm = RegExp('$_hidden[\\s.,:;]*\$');
final _digit = RegExp(r'\d');
final _colon = RegExp(r'^:?\s*$');
final _sentenceStart = RegExp(r'(?:^|[.!?]\s|\n)\s*$');
final _siteStart = RegExp(r'[\p{L}\d]\.$', unicode: true);
final _siteEnd = RegExp(r'^\.\p{L}', unicode: true);
final _sentenceEnd = RegExp(r'[.!?;]\s|\n');
final _merchantEnd = RegExp('[.,;:!?](?=\\s|\$)|[\\n*()$_hidden]');
final _attachedBefore = RegExp(r'(?:\p{L}[-–−_]?|[*•#№_])$', unicode: true);
final _cutBefore = RegExp(r"(?:\d[:/–-]?|[.,'’])$");
final _cutAfter = RegExp(r"^(?:[.,'’:/]?\d|[-−–%*])");

/// Not a letter, a space or a mark of a sentence.
final _more = RegExp(
  '[^\\s$_hidden.,:;!()/|"\'«»„“”*•·№#_+−–—\\[\\]💳\uFE0F-]',
  unicode: true,
);

final _time = r'(?:[01]?\d|2[0-3]):[0-5]\d(?::[0-5]\d)?';

/// The beginnings of the names, from January.
final _months = [
  for (final names in const [
    'jan|янв|січ|sty|jän',
    'feb|фев|лют|lut',
    'mar|мар|бер|mär',
    'apr|апр|кві|kwi',
    'may|мая|тра|maj|mai',
    'jun|июн|чер|cze',
    'jul|июл|лип|lip',
    'aug|авг|сер|sie',
    'sep|сен|вер|wrz',
    'oct|окт|жов|paź|okt',
    'nov|ноя|лис|lis',
    'dec|дек|гру|gru|dez',
  ])
    RegExp(names, caseSensitive: false),
];
const _monthName =
    '(?<name>jan(?:uary|uar)?|jänner|янв(?:аря)?|січ(?:ня)?|sty(?:cznia)?'
    '|feb(?:ruary|ruar)?|фев(?:раля|р)?|лют(?:ого)?|lut(?:ego)?'
    '|mar(?:ch|ca)?|марта?|бер(?:езня)?|märz|mär'
    '|apr(?:il)?|апр(?:еля)?|квіт(?:ня)?|kwi(?:etnia)?'
    '|may|мая|трав(?:ня)?|maja|maj|mai'
    '|june?|juni|июня?|черв(?:ня)?|cze(?:rwca)?'
    '|july?|juli|июля?|лип(?:ня)?|lip(?:ca)?'
    '|aug(?:ust)?|авг(?:уста)?|серп(?:ня)?|sierpnia'
    '|sept?(?:ember)?|сент?(?:ября)?|вер(?:есня)?|wrz(?:eśnia)?'
    '|oct(?:ober)?|окт(?:ября)?|жовт(?:ня)?|paź(?:dziernika)?|okt(?:ober)?'
    '|nov(?:ember)?|ноя(?:бря|б)?|лист(?:опада)?|lis(?:topada)?'
    '|dec(?:ember)?|дек(?:абря)?|груд(?:ня)?|gru(?:dnia)?|dez(?:ember)?)';
const _day = '(?<d>0?[1-9]|[12]\\d|3[01])';
final _dates = [
  RegExp('(?<![\\d.,/-])(?<y>\\d{4})-(?<m>\\d{2})-(?<d>\\d{2})(?![\\d-])'),
  RegExp(
    '(?<![\\d.,/-])$_day(?<mark>[./-])(?<m>0?[1-9]|1[0-2])'
    '\\k<mark>(?<y>(?:20)?\\d\\d)(?![\\d/-]|[.,]\\d)',
  ),
  ruleRegExp(
    '(?<![\\d.,:/-])$_day(?:st|nd|rd|th|\\.)? $_monthName\\b'
    '(?:\\.?,? (?<y>20\\d\\d)(?!\\d|[.,]\\d))?',
  ),
  ruleRegExp(
    '\\b$_monthName\\.? $_day(?:st|nd|rd|th)?(?!\\d|[.,:/-]\\d| ?$currencyPattern)'
    '(?:,? (?<y>20\\d\\d)(?!\\d|[.,]\\d))?',
  ),
  // Without a year it can also be a sum, so only next to a time.
  RegExp(
    '(?<![\\d.,/-])(?<d>0[1-9]|[12]\\d|3[01])[./](?<m>0[1-9]|1[0-2])'
    '(?=,? ?(?:в |at |o |um )?(?:$_hidden|$_time(?![\\d:])))',
  ),
];
final _forms = [
  RegExp('(?<![\\d:.,])$_time(?![\\d:])'),
  ..._dates,
  // `*1234`, `1234****5678`, `10*1234`.
  RegExp(r'(?<!\d)(?:\d{1,6})?[*•·xX]{1,12} ?\d{4}(?![\d.,]\d|\d)'),
  RegExp(
    r'(?<!\p{L})(?:visa|mastercard|maestro|ecmc|mc|mir|мир|amex|сч[её]т)[ -]?[*•]*\d{4}(?!\d|[.,]\d)',
    caseSensitive: false,
    unicode: true,
  ),
  // Not `карта 1234 ₽`.
  RegExp(
    '(?<=(?<!\\p{L})(?:card|account|ending|ending in|atm|карт(?:а|ы|е|у|ой)|'
    'сч[её]т[ае]?|картк(?:а|и|у|ою)|картці|рахунок|рахунку|рахунка|'
    'kart[aąyęe]|kart(?:ą|ę)|karcie|kont[aou]|rachun(?:ek|ku)|bankomat|банкомат|'
    'karte|konto)[.:]? (?:nr |no |№ ?)?)'
    '(?:\\d{4,28}|\\d{2}(?: \\d{4}){2,6})(?!\\d|[.,]\\d| ?$currencyPattern)',
    caseSensitive: false,
    unicode: true,
  ),
];
