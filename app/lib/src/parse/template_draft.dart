import 'package:vektor_core/vektor_core.dart';

import 'bank_reading.dart';
import 'bank_words.dart';
import 'notification_parser.dart';
import 'template_preview.dart';

/// A template from one text of a bank. Of the text only the known words of banks
/// get into it (T-I1), so no name and no number does. What is not found or not
/// clear is left for the user; the words that are not known are in
/// [NotificationParser.unknownWords].
abstract final class TemplateDraft {
  static NotificationTemplate fromText(String text, {String package = ''}) {
    final bank = BankText.of(text);
    final empty = NotificationTemplate(package: package, amount: '');
    // The parser would not read it with any template.
    if (bank == null || notDone.hasMatch(bank.plain)) return empty;

    final money = bank.numbers.where((number) => number.isMoney).toList();
    final amount = money
        .where((number) => !bank.isBalance(number))
        .singleOrNull;
    if (amount == null) return empty;

    final balance = money.where(bank.isBalance).firstOrNull;
    final spans = [amount.span, ?balance?.span];
    final merchant = _merchantRule(bank, amount);
    final (text: rest, hasMore: _) = bank.without([
      ...spans,
      ?bank.takeMerchant(merchant),
    ]);
    final kinds = {for (final word in wordsOf(rest)) word.kind};
    // Words of both kinds, or of none, say nothing.
    final hasSign =
        amount.sign != null ||
        kinds.contains(WordKind.expense) && canBeExpense(rest) ||
        kinds.contains(WordKind.income) && canBeIncome(rest);

    final template = NotificationTemplate(
      package: package,
      amount: _numberRule(bank, amount, 'amount'),
      expenseIf: hasSign ? expenseRule : null,
      incomeIf: hasSign ? incomeRule : null,
      merchant: merchant,
      balance: _numberRule(bank, balance ?? amount, 'balance'),
      // The next text of the bank can have one.
      holdIf: _hold,
    );
    final currency = currencies[amount.currencies?.firstOrNull ?? 'EUR']!;
    // Nothing that the user could add would make it clear.
    final isUnclear =
        hasSign &&
        NotificationParser.unknownWords(template, text).isEmpty &&
        NotificationParser.parse(template, text, currency) == null;

    return isUnclear ? empty : template;
  }

  /// Where [fromText] finds nothing: every number, with the known words. The
  /// parser still reads only a text where everything is clear.
  static NotificationTemplate anyNumber({String package = ''}) =>
      NotificationTemplate(
        package: package,
        amount: '(?<amount>$amountRule)',
        expenseIf: expenseRule,
        incomeIf: incomeRule,
        merchant: '(?:$_afterWord$_name',
        balance: '(?<balance>$amountRule)',
        holdIf: _hold,
      );

  /// The [template] that reads the name of the shop in this place of the texts,
  /// in any letters. The place is right after the amount, or a line or a sentence
  /// of its own. Null when no word that the app does not know is there.
  static ShopMark? markShop(NotificationTemplate template, String text) {
    final bank = BankText.of(text);
    final amount = bank?.take(template.amount, 'amount', isBalance: false);
    if (bank == null || amount == null) return null;

    final sum = _sumRule(bank, amount);
    for (final place in [
      '$sum ',
      '$sum[,;.]\\s+',
      '$sum\\n',
      r'^(?=[^\n.]+(?:\n|\. ))',
      r'\.\s+',
      r'\n',
    ]) {
      final marked = _withMerchant(
        template,
        _withPlace(template.merchant, place),
      );
      final span = bank.takeMerchant(marked.merchant!, inAnyCase: true);
      final before = NotificationParser.unknownWords(template, text);

      if (span != null &&
          NotificationParser.unknownWords(marked, text).length <
              before.length) {
        return (
          name: bank.plain.substring(span.start, span.end),
          template: marked,
        );
      }
    }

    return null;
  }

  static NotificationTemplate _withMerchant(
    NotificationTemplate template,
    String merchant,
  ) => Template.fromJson({
    ...template.toJson(),
    'merchant': merchant,
    'merchantInAnyCase': true,
  }) as NotificationTemplate;

  /// One more place for a [rule] of this class. Any other one is replaced.
  static String _withPlace(String? rule, String place) =>
      rule != null && rule.startsWith('(?:') && rule.endsWith(_name)
      ? '${rule.substring(0, rule.length - _name.length)}|$place$_name'
      : '(?:$_afterWord|$place$_name';

  /// Every number with the same currency, or every one if there is none: the
  /// parser tells an amount from a balance by the words, so one template reads a
  /// purchase, a withdrawal and an income of the bank.
  static String _numberRule(BankText bank, BankNumber number, String group) {
    final (left, right) = _currencyOf(bank, number);
    final value = '(?<$group>$amountRule)';

    return right.isEmpty
        ? '${left.isEmpty ? '' : '${RegExp.escape(left)}\\s*'}$value'
        : '$value\\s*${RegExp.escape(right)}';
  }

  static (String, String) _currencyOf(BankText bank, BankNumber number) => (
    bank.plain
        .substring(number.span.start, number.digits.start)
        .replaceAll(RegExp(r'[\s+−–-]'), ''),
    bank.plain.substring(number.digits.end, number.span.end).trim(),
  );

  /// After a word such as `at`, or else also beside the amount, if the shop of
  /// this text is there. It ends where the parser says.
  static String _merchantRule(BankText bank, BankNumber amount) {
    String rule([String beside = '']) => '(?:$_afterWord$beside$_name';

    final (left, right) = _currencyOf(bank, amount);
    if (bank.takeMerchant(rule()) != null || left.isEmpty && right.isEmpty) {
      return rule();
    }

    final sum = _sumRule(bank, amount);

    return [
          for (final mark in [' ', r'[,;.]\s+', r'\n']) rule('|$sum$mark'),
        ].where((rule) => bank.takeMerchant(rule) != null).firstOrNull ??
        rule();
  }

  static String _sumRule(BankText bank, BankNumber number) {
    final (left, right) = _currencyOf(bank, number);

    return '${RegExp.escape(left)}\\s*$amountRule\\s*${RegExp.escape(right)}';
  }

  static const _hold = 'on hold|pending|холд';

  static final _afterWord = '\\b(?:$_beforeName)\\b:?\\s+';

  /// The end of the rule: the group before it is closed here.
  static const _name = r')(?<merchant>(?![\d(]).+)';

  static final _beforeName = [
    for (final MapEntry(key: word, value: kind) in bankWords.entries)
      if (beforeName.contains(kind)) word,
  ].join('|');
}
