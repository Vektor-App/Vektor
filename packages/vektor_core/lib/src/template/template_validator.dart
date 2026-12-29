import 'dart:convert';

import '../errors/domain_error.dart';
import '../json_reader.dart';
import '../limits.dart';
import 'template.dart';

/// The rules come from users and files. The server also calls this, so they are
/// only read here, never run.
abstract final class TemplateValidator {
  /// Empty when the template can be saved.
  static List<FieldError> validate(Template template) => switch (template) {
    NotificationTemplate(
      :final package,
      :final amount,
      :final expenseIf,
      :final incomeIf,
      :final merchant,
      :final balance,
      :final holdIf,
      :final skipIf,
      :final knownWords,
    ) =>
      [
        if (!isPackage(package)) const FieldError('package'),
        for (final (field, rule, group) in [
          ('amount', amount, 'amount'),
          ('expenseIf', expenseIf, null),
          ('incomeIf', incomeIf, null),
          ('merchant', merchant, 'merchant'),
          ('balance', balance, 'balance'),
          ('holdIf', holdIf, null),
          ('skipIf', skipIf, null),
        ])
          if (rule != null && !_isRule(rule, group)) FieldError(field),
        if (knownWords.length > maxKnownWords || !knownWords.every(_isWord))
          const FieldError('knownWords'),
      ],
    StatementTemplate() => _ofStatement(template),
  };

  static List<FieldError> _ofStatement(StatementTemplate template) {
    final StatementTemplate(
      :name,
      :header,
      :fileName,
      :columnCount,
      :columnStarts,
      :description,
      :amount,
      :sign,
      :expense,
      :income,
      :balance,
      :balanceLine,
      :balanceAfter,
    ) = template;
    final isPdf = template.fileType == StatementFileType.pdf;
    final isCount =
        columnCount == null ||
        columnCount >= 1 && columnCount <= maxStatementColumns;
    // A wrong number of columns is an error already.
    final columns = isPdf
        ? columnStarts?.length
        : isCount
        ? columnCount ?? maxStatementColumns
        : null;
    bool isColumn(int? column) =>
        column == null || columns == null || column >= 1 && column <= columns;

    return [
      if (name != null &&
          (name.trim().isEmpty ||
              name.length > maxNameLength ||
              !_canBeStored(name)))
        const FieldError('name'),
      if (header == null && fileName == null ||
          !_isMark(header, maxStatementLineLength))
        const FieldError('header'),
      if (!_isMark(fileName, maxNameLength)) const FieldError('fileName'),
      if ((template.encoding == null) != isPdf) const FieldError('encoding'),
      if ((template.separator == null) != isPdf) const FieldError('separator'),
      if ((columnCount != null) != (!isPdf && header == null) || !isCount)
        const FieldError('columnCount'),
      if ((columnStarts != null) != isPdf || !_areStarts(columnStarts))
        const FieldError('columnStarts'),
      if (!statementDateFormats.contains(template.dateFormat))
        const FieldError('dateFormat'),
      if (!isColumn(template.date)) const FieldError('date'),
      if (description.isEmpty ||
          description.length > _maxDescriptions ||
          description.toSet().length != description.length ||
          !description.every(isColumn))
        const FieldError('description'),
      if (amount == null
          ? expense == null && income == null
          : expense != null || income != null || !isColumn(amount))
        const FieldError('amount'),
      if ((sign == null) != (amount == null)) const FieldError('sign'),
      if (expense == null && income != null || !isColumn(expense))
        const FieldError('expense'),
      if (income == null && expense != null ||
          income != null && income == expense ||
          !isColumn(income))
        const FieldError('income'),
      if (!isColumn(template.currency)) const FieldError('currency'),
      if (!isColumn(template.bankId)) const FieldError('bankId'),
      if (!isColumn(balance)) const FieldError('balance'),
      if ((balanceLine == null) != (balance == null))
        const FieldError('balanceLine'),
      if (balance != null && balanceAfter != null ||
          !_isMark(balanceAfter, maxNameLength))
        const FieldError('balanceAfter'),
    ];
  }

  static const _maxDescriptions = 5;

  static bool _areStarts(List<int>? starts) =>
      starts == null ||
      starts.isNotEmpty &&
          starts.length <= maxStatementColumns &&
          starts.first >= 0 &&
          [for (var i = 1; i < starts.length; i++) starts[i] > starts[i - 1]]
              .every((isInOrder) => isInOrder);

  /// A text of the bank that is the same in all its statements. It gets into the
  /// exported file, so it has no number of a card or an account.
  static bool _isMark(String? text, int maxLength) =>
      text == null ||
      text.trim().isNotEmpty &&
          text.length <= maxLength &&
          _canBeStored(text) &&
          !_hasLongNumber(text);

  /// Also with a mask, such as `411111******1111`.
  static bool _hasLongNumber(String text) => _longNumber
      .allMatches(text)
      .any((number) => _digit.allMatches(number[0]!).length >= 4);

  static final _digit = RegExp(r'\d');
  static final _longNumber = RegExp(
    r'[\d*•xXхХ](?:[\p{Z}\p{Pd}\p{Cf}.\-−/_]{0,3}[\d*•xXхХ]){7,}',
    unicode: true,
  );

  /// The name of an Android app. It gets into the name of a file and into the
  /// lists of the app.
  static bool isPackage(String text) => isName(text) && _package.hasMatch(text);

  static final _package = RegExp(
    r'^[A-Za-z][A-Za-z0-9_]*(?:\.[A-Za-z][A-Za-z0-9_]*)+$',
  );

  /// It gets into the rules, so it has no character that means something there.
  static bool _isWord(String word) => isName(word) && _word.hasMatch(word);

  static final _word = RegExp(r"^[\p{L}\p{M}'’-]+$", unicode: true);

  static bool _isRule(String rule, String? group) {
    if (rule.trim().isEmpty || !_canBeStored(rule)) return false;

    try {
      ruleRegExp(rule);
    } on FormatException {
      return false;
    }

    return group == null || _withoutText(rule).contains('(?<$group>');
  }

  /// PostgreSQL has neither the character 0 nor half of a surrogate pair.
  static bool _canBeStored(String text) =>
      !text.contains('\u0000') && utf8.decode(utf8.encode(text)) == text;

  /// Without what only looks like a group.
  static String _withoutText(String rule) => rule
      .replaceAll(RegExp(r'\\.', dotAll: true), '')
      .replaceAll(RegExp(r'\[[^\]]*\]'), '');
}
