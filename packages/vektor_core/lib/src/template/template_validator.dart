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
  };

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
