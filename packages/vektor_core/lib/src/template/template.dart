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
      'statement' => StatementTemplate(
        name: fields.optional('name', readString),
        fileType: fields.required(
          'fileType',
          readEnum(StatementFileType.values),
        ),
        header: fields.optional('header', readString),
        fileName: fields.optional('fileName', readString),
        encoding: fields.optional('encoding', readEnum(TextEncoding.values)),
        separator: fields.optional(
          'separator',
          readEnum(ColumnSeparator.values),
        ),
        columnCount: fields.optional('columnCount', readInt),
        columnStarts: fields.optional('columnStarts', readList(readInt)),
        decimal: fields.required('decimal', readEnum(DecimalSign.values)),
        dateFormat: fields.required('dateFormat', readString),
        date: fields.required('date', readInt),
        description: fields.required('description', readList(readInt)),
        amount: fields.optional('amount', readInt),
        sign: fields.optional('sign', readEnum(AmountSign.values)),
        expense: fields.optional('expense', readInt),
        income: fields.optional('income', readInt),
        currency: fields.optional('currency', readInt),
        bankId: fields.optional('bankId', readInt),
        balance: fields.optional('balance', readInt),
        balanceLine: fields.optional(
          'balanceLine',
          readEnum(BalanceLine.values),
        ),
        balanceAfter: fields.optional('balanceAfter', readString),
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

enum StatementFileType { csv, pdf }

enum TextEncoding { utf8, windows1250, windows1251 }

enum ColumnSeparator {
  semicolon(';'),
  comma(','),
  tab('\t');

  const ColumnSeparator(this.character);

  final String character;
}

enum DecimalSign { comma, point }

/// What an amount in one column is without a minus, and with it the opposite.
enum AmountSign { minusIsExpense, plusIsExpense }

/// Which line of the file has the newest balance.
enum BalanceLine { first, last }

/// The dates that a statement can have. `dd.MM` has no year: it is the last such
/// day that is not in the future.
const statementDateFormats = [
  'dd.MM.yyyy',
  'dd.MM.yy',
  'dd.MM',
  'dd-MM-yyyy',
  'dd/MM/yyyy',
  'MM/dd/yyyy',
  'yyyy-MM-dd',
  'yyyy.MM.dd',
  'yyyy/MM/dd',
];

/// The columns are counted from 1. The columns of a table are parted by the
/// [separator], those of a PDF are where the [columnStarts] say.
class StatementTemplate extends Template {
  const StatementTemplate({
    this.name,
    required this.fileType,
    this.header,
    this.fileName,
    this.encoding,
    this.separator,
    this.columnCount,
    this.columnStarts,
    required this.decimal,
    required this.dateFormat,
    required this.date,
    required this.description,
    this.amount,
    this.sign,
    this.expense,
    this.income,
    this.currency,
    this.bankId,
    this.balance,
    this.balanceLine,
    this.balanceAfter,
  });

  /// How the user calls it in the lists. It can be a name of a person, so it
  /// does not get into the exported file.
  final String? name;
  final StatementFileType fileType;

  /// What the file is recognized by: the line of a table with the names of the
  /// columns, the transactions come after it; in a PDF a text of the first
  /// page.
  final String? header;

  /// A part of the name of the file, it also recognizes the file.
  final String? fileName;

  /// Only of a table, as the [separator].
  final TextEncoding? encoding;
  final ColumnSeparator? separator;

  /// Only of a table without a [header], which would tell it: up to the last
  /// column that is ever filled. A longer row has moved cells.
  final int? columnCount;

  /// Only of a PDF: the left edges of the columns, in points from the left of
  /// the page.
  final List<int>? columnStarts;
  final DecimalSign decimal;

  /// One of [statementDateFormats]. A time after it is not read.
  final String dateFormat;
  final int date;

  /// Their texts make one, in this order.
  final List<int> description;

  /// One column with the [sign], or two: [expense] and [income].
  final int? amount;
  final AmountSign? sign;
  final int? expense;
  final int? income;

  /// Only the lines in the currency of the account are read.
  final int? currency;

  /// The id that the bank gives a transaction.
  final int? bankId;

  /// The balance after a transaction, taken from the [balanceLine].
  final int? balance;
  final BalanceLine? balanceLine;

  /// The balance has no column but stands after this text.
  final String? balanceAfter;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'statement',
    'name': ?name,
    'fileType': fileType.name,
    'header': ?header,
    'fileName': ?fileName,
    'encoding': ?encoding?.name,
    'separator': ?separator?.name,
    'columnCount': ?columnCount,
    'columnStarts': ?columnStarts,
    'decimal': decimal.name,
    'dateFormat': dateFormat,
    'date': date,
    'description': description,
    'amount': ?amount,
    'sign': ?sign?.name,
    'expense': ?expense,
    'income': ?income,
    'currency': ?currency,
    'bankId': ?bankId,
    'balance': ?balance,
    'balanceLine': ?balanceLine?.name,
    'balanceAfter': ?balanceAfter,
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
