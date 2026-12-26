import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _csv = <String, Object?>{
  'kind': 'statement',
  'name': 'Card, statement',
  'fileType': 'csv',
  'header': 'Date;Description;Amount;Balance',
  'fileName': 'statement',
  'encoding': 'windows1250',
  'separator': 'semicolon',
  'decimal': 'comma',
  'dateFormat': 'dd.MM.yyyy',
  'date': 1,
  'description': [2, 5],
  'amount': 3,
  'sign': 'minusIsExpense',
  'currency': 6,
  'bankId': 7,
  'balance': 4,
  'balanceLine': 'last',
};

final _headless = _with(_csv, {'header': null, 'columnCount': 7});

const _pdf = <String, Object?>{
  'kind': 'statement',
  'fileType': 'pdf',
  'header': 'Statement of account',
  'columnStarts': [40, 120, 380, 460],
  'decimal': 'point',
  'dateFormat': 'dd.MM',
  'date': 1,
  'description': [2],
  'expense': 3,
  'income': 4,
  'balanceAfter': 'Closing balance',
};

/// Null removes the field.
Map<String, Object?> _with(
  Map<String, Object?> json,
  Map<String, Object?> changes,
) => {...json, ...changes}..removeWhere((_, value) => value == null);

List<String> _errors(Map<String, Object?> json) => [
  for (final error in TemplateValidator.validate(Template.fromJson(json)))
    error.field,
];

void main() {
  test('a template of statements is read and written', () {
    for (final json in [_csv, _headless, _pdf]) {
      final template = Template.fromJson(
        json,
        const JsonPlace('template', strict: true),
      );

      expect(template, isA<StatementTemplate>());
      expect(template.toJson(), json);
      expect(TemplateValidator.validate(template), isEmpty);
    }
  });

  test('S-18a a template of statements with an error', () {
    final long = 'a' * 1001;

    for (final (name, json, changes, field) in [
      (
        'nothing to recognize by',
        _csv,
        {'header': null, 'columnCount': 7, 'fileName': null},
        'header',
      ),
      ('a table with no header', _csv, {'header': null}, 'columnCount'),
      ('a count next to a header', _csv, {'columnCount': 7}, 'columnCount'),
      ('no columns', _csv, {'header': null, 'columnCount': 0}, 'columnCount'),
      ('a count for a PDF', _pdf, {'columnCount': 4}, 'columnCount'),
      (
        'a column that the table has not',
        _csv,
        {'header': null, 'columnCount': 6},
        'bankId',
      ),
      ('an empty name', _csv, {'name': ' '}, 'name'),
      ('a long name', _csv, {'name': 'a' * 201}, 'name'),
      ('half of a character', _csv, {'name': 'a\uD800'}, 'name'),
      ('an empty header', _csv, {'header': ' '}, 'header'),
      ('a long header', _csv, {'header': long}, 'header'),
      ('half of a character', _csv, {'header': 'a\uD800'}, 'header'),
      ('a card in the header', _pdf, {'header': 'No 4000 0000 00'}, 'header'),
      for (final (name, text) in [
        ('spaces', '4111 1111 1111 1111'),
        ('no-break spaces', '4111\u00A01111\u00A01111\u00A01111'),
        ('narrow spaces', '4111\u202F1111\u202F1111\u202F1111'),
        ('dashes', '4111–1111—1111‑1111'),
        ('dots', '4111.1111.1111.1111'),
        ('hidden marks', '4111\u200B1111\u200B1111'),
        ('a mask', '411111******1111'),
        ('a mask with spaces', '4111 11** **** 1111'),
        ('another mask', '4111xxxxxxxx1111'),
        ('dots of a mask', '•••• •••• •••• 1111'),
      ])
        ('a card with $name', _pdf, {'header': 'Card $text'}, 'header'),
      ('a long file name', _csv, {'fileName': 'a' * 201}, 'fileName'),
      ('an account in the name', _csv, {'fileName': 'a_12345678'}, 'fileName'),
      ('a table without an encoding', _csv, {'encoding': null}, 'encoding'),
      ('a table without a separator', _csv, {'separator': null}, 'separator'),
      (
        'a table with places',
        _csv,
        {
          'columnStarts': [1],
        },
        'columnStarts',
      ),
      ('a PDF with an encoding', _pdf, {'encoding': 'utf8'}, 'encoding'),
      ('a PDF with a separator', _pdf, {'separator': 'tab'}, 'separator'),
      ('a PDF without places', _pdf, {'columnStarts': null}, 'columnStarts'),
      (
        'places not in order',
        _pdf,
        {
          'columnStarts': [40, 120, 120, 460],
        },
        'columnStarts',
      ),
      (
        'a place before the page',
        _pdf,
        {
          'columnStarts': [-1, 120, 380, 460],
        },
        'columnStarts',
      ),
      ('an unknown date', _csv, {'dateFormat': 'dd MMM'}, 'dateFormat'),
      ('column 0', _csv, {'date': 0}, 'date'),
      ('column 101', _csv, {'date': 101}, 'date'),
      ('a column that a PDF has not', _pdf, {'date': 5}, 'date'),
      ('no description', _csv, {'description': <int>[]}, 'description'),
      (
        'one column twice',
        _csv,
        {
          'description': [2, 2],
        },
        'description',
      ),
      (
        'many descriptions',
        _csv,
        {
          'description': [2, 5, 8, 9, 10, 11],
        },
        'description',
      ),
      ('no amount', _csv, {'amount': null, 'sign': null}, 'amount'),
      ('no sign', _csv, {'sign': null}, 'sign'),
      ('a sign for two columns', _pdf, {'sign': 'minusIsExpense'}, 'sign'),
      ('both kinds of amounts', _csv, {'expense': 8, 'income': 9}, 'amount'),
      ('only expenses', _pdf, {'income': null}, 'income'),
      ('only incomes', _pdf, {'expense': null}, 'expense'),
      ('one column for both', _pdf, {'income': 3}, 'income'),
      ('column 0 of the currency', _csv, {'currency': 0}, 'currency'),
      ('column 0 of the id', _csv, {'bankId': 0}, 'bankId'),
      ('column 0 of the balance', _csv, {'balance': 0}, 'balance'),
      ('which balance', _csv, {'balanceLine': null}, 'balanceLine'),
      ('a line without a balance', _csv, {'balance': null}, 'balanceLine'),
      ('two balances', _csv, {'balanceAfter': 'Balance'}, 'balanceAfter'),
      (
        'an account at the balance',
        _pdf,
        {'balanceAfter': 'Balance 12-345-678'},
        'balanceAfter',
      ),
    ]) {
      expect(_errors(_with(json, changes)), [field], reason: name);
    }
  });

  test('numbers that are no cards can be in the texts', () {
    for (final header in [
      'Statement 2026',
      'Date;Amount 1;Amount 2;Amount 3;Fee 100 %;Rate 20.5',
      '1;2;3;4;5;6;7;8;9;10',
      '***** Statement *****',
      'Tax ** 23 %',
    ]) {
      expect(_errors(_with(_csv, {'header': header})), isEmpty, reason: header);
    }
  });

  test('a wrong form of a template of statements is refused', () {
    for (final (field, value) in [
      ('fileType', 'xls'),
      ('encoding', 'latin1'),
      ('separator', ';'),
      ('decimal', ','),
      ('date', '1'),
      ('description', 2),
      ('sign', 'plus'),
      ('balanceLine', 3),
    ]) {
      expect(
        () => Template.fromJson(_with(_csv, {field: value})),
        throwsA(
          isA<DomainError>().having((e) => e.params, 'params', {
            'field': 'template.$field',
          }),
        ),
        reason: field,
      );
    }
  });

  test('S-18b test_portable_template_has_no_personal_fields of statements', () {
    for (final json in [_csv, _headless, _pdf]) {
      final text = TemplateExport.toPortable(Template.fromJson(json));
      // The name is a text of the user.
      final shared = _with(json, {'name': null});

      // Exactly these: a new field of a template needs a decision here.
      expect(jsonDecode(text), {'vektorTemplate': 1, ...shared});
      expect(TemplateExport.fromPortable(text).toJson(), shared);

      for (final (field, value) in [
        ('accountId', '3f2504e0-4f89-41d3-9a0c-0305e82c3301'),
        ('name', 'Card'),
      ]) {
        expect(
          () => TemplateExport.fromPortable(
            jsonEncode({'vektorTemplate': 1, ...shared, field: value}),
          ),
          throwsA(isA<TemplateUnreadable>()),
          reason: field,
        );
      }
    }
  });

  test('a template of statements is saved by the same command', () {
    Map<String, Object?> save(Map<String, Object?> template) => {
      'id': '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
      'type': 'saveTemplate',
      'payload': {'template': template},
    };

    final command = CommandCodec.decode(save(_csv)) as SaveTemplate;
    expect(command.template.toJson(), _csv);

    expect(
      () => CommandCodec.decode(save(_with(_csv, {'date': 0}))),
      throwsA(
        isA<DomainError>()
            .having((e) => e.code, 'code', DomainErrorCode.templateInvalid)
            .having((e) => e.params, 'params', {
              'fields': ['date'],
            }),
      ),
    );
  });
}
