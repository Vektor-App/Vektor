import 'package:vektor_core/vektor_core.dart';

import 'bank_reading.dart';
import 'bank_words.dart';
import 'notification_parser.dart';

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
      holdIf: 'on hold|pending|холд',
    );
    final currency = currencies[amount.currencies?.firstOrNull ?? 'EUR']!;
    // Nothing that the user could add would make it clear.
    final isUnclear =
        hasSign &&
        NotificationParser.unknownWords(template, text).isEmpty &&
        NotificationParser.parse(template, text, currency) == null;

    return isUnclear ? empty : template;
  }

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
    String rule([String beside = '']) =>
        '(?:\\b(?:$_beforeName)\\b:?\\s+$beside)(?<merchant>(?![\\d(]).+)';

    final (left, right) = _currencyOf(bank, amount);
    if (bank.takeMerchant(rule()) != null || left.isEmpty && right.isEmpty) {
      return rule();
    }

    final sum =
        '${RegExp.escape(left)}\\s*$amountRule\\s*${RegExp.escape(right)}';

    return [
          for (final mark in [' ', r'[,;.]\s+', r'\n']) rule('|$sum$mark'),
        ].where((rule) => bank.takeMerchant(rule) != null).firstOrNull ??
        rule();
  }

  static final _beforeName = [
    for (final MapEntry(key: word, value: kind) in bankWords.entries)
      if (beforeName.contains(kind)) word,
  ].join('|');
}
