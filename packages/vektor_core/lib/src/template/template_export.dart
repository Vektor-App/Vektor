import 'dart:convert';

import '../errors/domain_error.dart';
import '../json_reader.dart';
import '../limits.dart';
import 'template.dart';
import 'template_validator.dart';

/// The file is corrupted or of an incompatible version.
class TemplateUnreadable implements Exception {
  const TemplateUnreadable();

  @override
  String toString() => 'TemplateUnreadable';
}

/// A template as a file for another user.
abstract final class TemplateExport {
  static const _version = 1;

  /// Only what is named here gets into the file, so a new field of a template
  /// cannot leak (T-I5). Without `knownWords`: one of them can be a name. Without
  /// `merchantInAnyCase`: its risk is accepted by each user. Without `name`: it is
  /// a text of the user.
  static String toPortable(Template template) =>
      const JsonEncoder.withIndent('  ').convert({
        'vektorTemplate': _version,
        ...switch (template) {
          NotificationTemplate() => {
            'kind': 'notification',
            'package': template.package,
            'amount': template.amount,
            'expenseIf': ?template.expenseIf,
            'incomeIf': ?template.incomeIf,
            'merchant': ?template.merchant,
            'balance': ?template.balance,
            'balanceKind': template.balanceKind.name,
            'holdIf': ?template.holdIf,
            'skipIf': ?template.skipIf,
          },
          StatementTemplate() => {
            'kind': 'statement',
            'fileType': template.fileType.name,
            'header': ?template.header,
            'fileName': ?template.fileName,
            'encoding': ?template.encoding?.name,
            'separator': ?template.separator?.name,
            'columnCount': ?template.columnCount,
            'columnStarts': ?template.columnStarts,
            'decimal': template.decimal.name,
            'dateFormat': template.dateFormat,
            'date': template.date,
            'description': template.description,
            'amount': ?template.amount,
            'sign': ?template.sign?.name,
            'expense': ?template.expense,
            'income': ?template.income,
            'currency': ?template.currency,
            'bankId': ?template.bankId,
            'balance': ?template.balance,
            'balanceLine': ?template.balanceLine?.name,
            'balanceAfter': ?template.balanceAfter,
          },
        },
      });

  /// Throws [TemplateUnreadable].
  static Template fromPortable(String text) {
    if (utf8.encode(text).length > maxTemplateBytes) {
      throw const TemplateUnreadable();
    }

    try {
      final json = {...jsonDecode(text) as Map<String, Object?>};
      if (json.remove('vektorTemplate') != _version ||
          json.containsKey('knownWords') ||
          json.containsKey('merchantInAnyCase') ||
          json.containsKey('name')) {
        throw const TemplateUnreadable();
      }

      final template = Template.fromJson(
        json,
        const JsonPlace('template', strict: true),
      );
      if (TemplateValidator.validate(template).isNotEmpty) {
        throw const TemplateUnreadable();
      }

      return template;
    } on FormatException {
      throw const TemplateUnreadable();
    } on TypeError {
      throw const TemplateUnreadable();
    } on DomainError {
      throw const TemplateUnreadable();
    }
  }
}
