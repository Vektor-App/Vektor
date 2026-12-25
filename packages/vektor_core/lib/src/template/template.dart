import '../commands/command.dart';
import '../json_reader.dart';

/// How the texts of a bank are read (UC-17). Without samples and accounts: a
/// text never leaves the device that caught it.
sealed class Template {
  const Template();

  /// Checks only the form of the JSON; the values are checked by
  /// `TemplateValidator`.
  factory Template.fromJson(
    Object? json, [
    JsonPlace at = const JsonPlace('template'),
  ]) => readObject(
    json,
    at,
    (fields) => switch (fields.required('kind', readString)) {
      'notification' => NotificationTemplate(
        package: fields.required('package', readString),
        amount: fields.required('amount', readString),
        expenseIf: fields.optional('expenseIf', readString),
        incomeIf: fields.optional('incomeIf', readString),
        merchant: fields.optional('merchant', readString),
        balance: fields.optional('balance', readString),
        balanceKind: fields.required(
          'balanceKind',
          readEnum(BalanceKind.values),
        ),
        holdIf: fields.optional('holdIf', readString),
        skipIf: fields.optional('skipIf', readString),
        knownWords:
            fields.optional('knownWords', readList(readString)) ?? const [],
        merchantInAnyCase:
            fields.optional('merchantInAnyCase', readBool) ?? false,
      ),
      _ => throw fields.invalid('kind'),
    },
  );

  Map<String, Object?> toJson();
}

/// The rules are regular expressions, see [ruleRegExp]. A rule for a value has
/// a group with the name of the value.
class NotificationTemplate extends Template {
  const NotificationTemplate({
    required this.package,
    required this.amount,
    this.expenseIf,
    this.incomeIf,
    this.merchant,
    this.balance,
    this.balanceKind = BalanceKind.available,
    this.holdIf,
    this.skipIf,
    this.knownWords = const [],
    this.merchantInAnyCase = false,
  });

  /// Of the banking app.
  final String package;
  final String amount;

  /// What the text has when an amount without a sign of its own is an expense,
  /// and when it is an income. Both or none of them: the sign is not known.
  final String? expenseIf;
  final String? incomeIf;
  final String? merchant;
  final String? balance;
  final BalanceKind balanceKind;
  final String? holdIf;

  /// Of a text that is not about a transaction, such as one with a code.
  final String? skipIf;

  /// Words of this bank that say nothing of the money. A text with a word that
  /// is neither here nor known to the app is not read. Only the user fills it:
  /// a word of a text can be a name.
  final List<String> knownWords;

  /// The user has marked where the name of the shop is, so there it needs no
  /// capital letters. Then a refusal that the app does not know is also taken
  /// for a shop: only the user can accept that.
  final bool merchantInAnyCase;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'notification',
    'package': package,
    'amount': amount,
    'expenseIf': ?expenseIf,
    'incomeIf': ?incomeIf,
    'merchant': ?merchant,
    'balance': ?balance,
    'balanceKind': balanceKind.name,
    'holdIf': ?holdIf,
    'skipIf': ?skipIf,
    if (knownWords.isNotEmpty) 'knownWords': knownWords,
    if (merchantInAnyCase) 'merchantInAnyCase': true,
  };
}

/// Upper and lower case are the same, `.` is also the end of a line, and `\b`
/// knows the letters of Europe, not only those of English. Throws a
/// [FormatException] with the rule in it.
RegExp ruleRegExp(String rule) => RegExp(
  rule.replaceAllMapped(
    _escapeOrClass,
    (match) => match[0] == r'\b' ? _wordEdge : match[0]!,
  ),
  caseSensitive: false,
  dotAll: true,
);

/// A class that is not closed goes to the end, else every `[` of a hostile rule
/// is a search to the end.
final _escapeOrClass = RegExp(r'\\.|\[(?:\\.|[^\]\\])*(?:\]|$)', dotAll: true);

/// Latin with its marks, Greek and Cyrillic.
const _letter = r'[0-9A-Za-z_\u00C0-\u024F\u0370-\u052F]';
const _wordEdge = '(?:(?<=$_letter)(?!$_letter)|(?<!$_letter)(?=$_letter))';
