@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/container_unpacker.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/statement_parser.dart';
import 'package:vektor_app/src/parse/statement_trial.dart';
import 'package:vektor_core/vektor_core.dart';

const _runner = IsolateParseRunner();
const _timeout = Duration(minutes: 1);

Future<StatementTrial> _try(
  List<int> bytes, {
  StatementFields? fields,
  String fileName = 'december.csv',
  String currency = 'EUR',
}) async {
  final unpacked = await const ContainerUnpacker(
    _runner,
    timeout: _timeout,
  ).unpack(Uint8List.fromList(bytes));

  final trial = await _runner.run(
    StatementTrialTask(
      unpacked.files,
      fileName: fileName,
      currency: currencies[currency]!,
      today: LocalDate(2026, 12, 20),
      fields: fields,
    ),
    _timeout,
  );

  return trial!;
}

Future<StatementTrial> _tryRows(
  List<String> rows, {
  StatementFields? fields,
  String currency = 'EUR',
}) => _try(utf8.encode(rows.join('\n')), fields: fields, currency: currency);

List<int> _fixture(String name) =>
    File('test/fixtures/statements/$name').readAsBytesSync();

List<int> _minors(StatementTrial trial) => [
  for (final line in trial.statement!.lines) line.amount.minor,
];

const _header = 'Date;Text;Amount;Balance';
const _rows = [
  '2026-12-01;Shop;-1.00;99.00',
  '2026-12-02;Rent;-5.00;94.00',
  '2026-12-02;Salary;10.00;104.00',
];

void main() {
  group('the first fields', () {
    test('of a clear table are ready', () async {
      final trial = await _tryRows(['Account;EUR', _header, ..._rows]);

      expect(trial.fields, {
        'kind': 'statement',
        'fileType': 'csv',
        'header': _header,
        'encoding': 'utf8',
        'separator': 'semicolon',
        'decimal': 'point',
        'dateFormat': 'yyyy-MM-dd',
        'date': 1,
        'description': [2],
        'amount': 3,
        'sign': 'minusIsExpense',
        'balance': 4,
        'balanceLine': 'last',
      });
      expect(_minors(trial), [-100, -500, 1000]);
      expect(trial.statement!.balance!.amount.minor, 10400);
      expect(trial.isRecognized, isTrue);
      expect(trial.linesWithoutBalance, isNull);
      expect(trial.types, [StatementFileType.csv]);
      expect(trial.columns.map((column) => column.name), [
        'Date',
        'Text',
        'Amount',
        'Balance',
      ]);
      expect(trial.columns[1].samples, ['Shop', 'Rent', 'Salary']);

      final newestFirst = await _tryRows([_header, ..._rows.reversed]);
      expect(newestFirst.fields['balanceLine'], 'first');
    });

    test('are only what is clear', () async {
      for (final (name, rows, field) in [
        (
          'two formats read every day',
          ['Date;Text;Amount', '01/02/2026;Shop;-1.00', '03/04/2026;A;2.00'],
          'dateFormat',
        ),
        (
          'both signs are decimal ones',
          ['Date;Text;Amount;Fee', '2026-12-01;Shop;-1.00;2,00'],
          'decimal',
        ),
        (
          'whole amounts say nothing of the sign',
          ['Date;Text;Amount', '2026-12-01;Shop;-100'],
          'decimal',
        ),
        (
          'two columns have expenses',
          ['Date;Text;Original;Amount', '2026-12-01;Shop;-4.00;-1.00'],
          'amount',
        ),
        (
          'no amount has a minus',
          ['Date;Text;Amount', '2026-12-01;Shop;1.00'],
          'amount',
        ),
        (
          'two columns have texts',
          ['Date;Text;Kind;Amount', '2026-12-01;Shop;Card;-1.00'],
          'description',
        ),
        (
          'the balance does not follow',
          [_header, '2026-12-01;A;-1.00;9.00', '2026-12-02;B;-1.00;5.00'],
          'balance',
        ),
      ]) {
        final trial = await _tryRows(rows);

        expect(trial.fields, isNot(contains(field)), reason: name);
        expect(trial.fields['date'], 1, reason: name);
        if (field != 'balance') {
          expect(wrongFields(trial.fields), contains(field), reason: name);
          expect(trial.statement, isNull, reason: name);
        }
      }
    });

    test('of the tables of other systems', () async {
      final polish = await _try(_fixture('windows1250.csv'), currency: 'PLN');
      expect(polish.fields, containsPair('encoding', 'windows1250'));
      expect(polish.fields, containsPair('decimal', 'comma'));
      expect(polish.fields, containsPair('dateFormat', 'dd.MM.yyyy'));
      expect(polish.fields, containsPair('currency', 4));
      expect(polish.fields['header'], startsWith('Data operacji;'));
      expect(_minors(polish), [-2360, 150000]);

      final ukrainian = await _try(_fixture('windows1251.csv'));
      expect(ukrainian.fields, containsPair('encoding', 'windows1251'));
      expect(ukrainian.columns.map((column) => column.name), [
        'Дата',
        'Опис',
        'Дебет',
        'Кредит',
      ]);
      // Which of the two columns has the expenses is not clear.
      expect(wrongFields(ukrainian.fields), {'amount'});

      for (final (separator, name) in [(',', 'comma'), ('\t', 'tab')]) {
        final trial = await _tryRows([
          for (final row in [_header, ..._rows]) row.replaceAll(';', separator),
        ]);
        expect(trial.fields['separator'], name);
        expect(_minors(trial), [-100, -500, 1000]);
      }
    });

    test('of a page mark its columns', () async {
      final trial = await _try(_fixture('plain.pdf'), fileName: 'december.pdf');

      expect(trial.fields['fileType'], 'pdf');
      expect(trial.fields['columnStarts'], hasLength(3));
      expect(trial.fields, containsPair('date', 1));
      expect(trial.fields, containsPair('description', [2]));
      expect(trial.fields, containsPair('amount', 3));
      // What is the same on the next one only the user knows.
      expect(wrongFields(trial.fields), {'header'});

      final named = await _try(
        _fixture('plain.pdf'),
        fields: {...trial.fields, 'header': 'Grocery store'},
        fileName: 'december.pdf',
      );
      expect(named.isRecognized, isTrue);
      expect(named.statement!.lines, isNotEmpty);
    });

    test('there are none in a page without a text', () async {
      final result = await _runner.run(
        StatementTrialTask(
          const [
            PdfFile(null, [PdfPage(width: 1, height: 1, runs: [])]),
          ],
          fileName: 'x.pdf',
          currency: currencies['EUR']!,
          today: LocalDate(2026, 12, 20),
        ),
        _timeout,
      );

      expect(result, isNull);
    });
  });

  group('a table without a header', () {
    const rows = ['2026-12-01;Shop;-1.00', '2026-12-02;Rent;-5.00'];

    test(
      'has as many columns as the file, not as many as somebody says',
      () async {
        final first = await _tryRows(rows);
        expect(first.fields['columnCount'], 3);
        expect(wrongFields(first.fields), {'header'});

        // With 5 the 12 of the text would be an income.
        const moved = '2026-12-03;Invoice; 12;-23.60';
        final trial = await _tryRows(
          [...rows, moved],
          fields: {...first.fields, 'fileName': 'december', 'columnCount': 5},
        );
        expect(trial.fields['columnCount'], 3);
        expect(_minors(trial), [-100, -500]);
        expect(
          trial.statement!.unparsed.single.reason,
          UnparsedReason.movedCells,
        );
      },
    );

    test('has the count of the bank also with separators at the end', () async {
      final trial = await _tryRows([for (final row in rows) '$row;']);

      expect(trial.fields['columnCount'], 3);
    });

    test('a header that is chosen takes its place', () async {
      final trial = await _tryRows(
        [_header, ..._rows],
        fields: {...(await _tryRows(rows)).fields, 'header': _header},
      );

      expect(trial.fields, isNot(contains('columnCount')));
      expect(_minors(trial), [-100, -500, 1000]);
    });
  });

  test('says what is read without a balance that is in doubt', () async {
    // The bank writes the balance only after the last line of a day.
    final trial = await _tryRows(
      [
        _header,
        '2026-12-01;Shop;-1.00',
        '2026-12-01;Rent;-5.00;94.00',
        '2026-12-02;Shop;-2.00',
        '2026-12-02;Shop;-3.00;89.00',
      ],
      fields: {
        ...(await _tryRows([_header, ..._rows])).fields,
        'balance': 4,
        'balanceLine': 'last',
      },
    );

    expect(trial.statement!.lines, hasLength(2));
    expect(trial.linesWithoutBalance, 4);
  });

  test('says that the template is for another file', () async {
    final fields = (await _tryRows([_header, ..._rows])).fields;

    final other = await _tryRows([
      'Day;What',
      '2026-12-01;Shop',
    ], fields: fields);
    expect(other.isRecognized, isFalse);

    final page = await _try(_fixture('plain.pdf'), fields: fields);
    expect(page.error, UnreadableReason.wrongTemplate);
    expect(page.types, [StatementFileType.pdf]);
  });
}
