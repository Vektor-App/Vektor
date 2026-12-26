@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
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
          'the only column with a minus is the balance',
          [_header, '2026-12-01;A;23.60;-123.60', '2026-12-02;B;8.10;-131.70'],
          'amount',
        ),
        (
          'the only column with a minus is a fee',
          [
            'Date;Text;Amount;Fee',
            '2026-12-01;A;23.60;0.00',
            '2026-12-02;B;8.10;-0.50',
          ],
          'amount',
        ),
        (
          'the fee has decimals and the amount has none',
          ['Date;Text;Amount;Fee', '2026-12-01;A;-23;-0.50'],
          'amount',
        ),
        (
          'the amounts are in another currency',
          ['Date;Text;Original;Amount', '2026-12-01;A;-4.00 PLN;-1.00'],
          'amount',
        ),
        (
          'the incomes are in a column of their own',
          [
            'Date;Text;Debit;Credit',
            '2026-12-01;A;-5.00;',
            '2026-12-02;B;;7.00',
          ],
          'amount',
        ),
        (
          'the same without a header',
          ['2026-12-01;A;-5.00', '2026-12-02;B;;7.00', '2026-12-03;C;-1.00'],
          'amount',
        ),
        (
          'the day of the purchase and the one of the booking',
          ['Date;Booked;Text;Amount', '2026-12-01;2026-12-03;A;-1.00'],
          'date',
        ),
        (
          'a note is in few rows',
          [
            'Date;Text;Amount;Note',
            '2026-12-01;1234;-1.00;',
            '2026-12-01;Bus;-1.00;',
            '2026-12-01;Shop 5;-1.00;gift',
          ],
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
        if (field != 'date') {
          expect(trial.fields['date'], 1, reason: name);
        }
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

    test('is not made wider by a row with moved cells', () async {
      final first = await _tryRows([for (final row in rows) '$row;']);
      const moved = '2026-12-03;Invoice; 12;-23.60';

      for (final file in [
        [for (final row in rows) '$row;', moved],
        // As many of both.
        ['${rows.first};', moved],
      ]) {
        final trial = await _tryRows(
          file,
          fields: {...first.fields, 'fileName': 'december'},
        );
        expect(trial.fields['columnCount'], 3);
        expect(_minors(trial), isNot(contains(1200)));
        expect(trial.statement!.unparsed.single.text, contains('Invoice'));
        expect((await _tryRows(file)).fields['columnCount'], 3);
      }
    });

    test('is as wide as the columns that the user has chosen', () async {
      const file = [
        '2026-12-01;Shop;-1.00',
        '2026-12-02;Rent;-5.00',
        '2026-12-02;Cafe;-2.00;92.00',
      ];
      final first = await _tryRows(file);
      expect(first.fields['columnCount'], 3);
      expect(first.columns, hasLength(4));

      final fields = {
        ...first.fields,
        'fileName': 'december',
        'description': [2],
        'amount': 3,
        'sign': 'minusIsExpense',
        'balance': 4,
        'balanceLine': 'last',
      };
      expect((await _tryRows(file, fields: fields)).fields['columnCount'], 4);

      // No more than there are.
      final other = await _tryRows(file, fields: {...fields, 'balance': 9});
      expect(wrongFields(other.fields), {'balance'});
    });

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

  test('a random table is read right, or the user is asked', () {
    var ready = 0;
    for (var seed = 0; seed < 3000; seed++) {
      if (_checkGuess(seed)) ready++;
    }

    // Else it would show nothing.
    expect(ready, greaterThan(300));
  });
}

/// Whether the fields that the file gives are enough for a template. Then every
/// line has the day and the amount of its row.
bool _checkGuess(int seed) {
  final random = Random(seed);
  T one<T>(List<T> of) => of[random.nextInt(of.length)];
  bool isRare() => random.nextInt(8) == 0;
  String money(int minor) =>
      '${minor < 0 ? '-' : ''}${minor.abs() ~/ 100}.'
      '${'${minor.abs() % 100}'.padLeft(2, '0')}';
  int minor() => 1 + random.nextInt(99999);

  final separator = one([';', ',', '\t']);
  final hasSigns = !isRare();
  final names = [
    'Date',
    'Text',
    if (isRare()) 'Booked',
    if (isRare()) 'Kind',
    ...isRare() ? ['Debit', 'Credit'] : ['Amount'],
    if (isRare()) 'Fee',
    if (isRare()) 'Original',
    if (isRare()) 'Number',
    if (random.nextBool()) 'Balance',
    if (isRare()) 'Note',
  ];
  if (random.nextBool()) names.shuffle(random);
  final hasHeader = random.nextInt(3) > 0;
  // Two separators at the end of a row without names are not read: a cell can
  // have moved.
  final end = !hasHeader && const {'Note', 'Fee', 'Credit'}.contains(names.last)
      ? ''
      : one(['', separator]);
  final count = 1 + random.nextInt(8);
  final broken = random.nextBool() ? random.nextInt(count) : null;
  final rows = <String>[];
  final expected = <int, (String, int)>{};
  var balance = minor() * 10;

  for (var i = 0; i < count; i++) {
    final value = one([-1, -1, 1]) * minor();
    balance += value;
    final day = '2026-12-${'${1 + i}'.padLeft(2, '0')}';
    final cells = [
      for (final name in names)
        switch (name) {
          'Date' => day,
          'Booked' =>
            '2026-12-${'${1 + i + random.nextInt(3)}'.padLeft(2, '0')}',
          'Text' => one(['Shop $i', 'Rent', '4070$i', 'Cafe 12.50']),
          'Kind' => one(['Card', 'Transfer']),
          'Amount' => money(hasSigns ? value : value.abs()),
          'Debit' => value > 0 ? '' : money(hasSigns ? value : -value),
          'Credit' => value > 0 ? money(value) : '',
          'Fee' => one(['0.00', '-0.50', '']),
          'Original' => one([money(value), '${money(value)} PLN', '-4.00 PLN']),
          'Number' => '${100000 + i}',
          'Balance' => money(balance),
          _ => one(['', '', 'gift', '12']),
        },
    ];
    if (i == broken) {
      final at = random.nextInt(cells.length);
      switch (random.nextInt(4)) {
        case 0:
          cells.removeAt(at);
        case 1:
          cells.insert(at, one(['', ' 12', ' Ltd', '-3.00']));
        case 2:
          cells[at] = '';
        case _:
          cells[at] = 'x';
      }
    }
    rows.add(cells.join(separator) + end);
    expected[i + (hasHeader ? 2 : 1)] = (day, value);
  }

  final text = [if (hasHeader) names.join(separator), ...rows].join('\n');
  StatementTrial tried(StatementFields? fields) {
    final task = StatementTrialTask(
      [PlainFile(null, utf8.encode(text))],
      fileName: 'december.csv',
      currency: currencies['EUR']!,
      today: LocalDate(2026, 12, 20),
      fields: fields,
    );

    return task.readResult(
      jsonDecode(
        jsonEncode(StatementTrialTask.perform(task.toJson(), task.files)),
      ),
      const <Uint8List>[],
    )!;
  }

  final first = tried(null).fields;
  // It is known by its name then.
  final trial = tried({
    ...first,
    if (first['header'] == null) 'fileName': 'dec',
  });
  if (wrongFields(trial.fields).isNotEmpty) return false;

  final reason = 'seed $seed\n$text\n${trial.fields}';
  final ParsedStatement(:lines, :unparsed) = trial.statement!;
  for (final ImportLine(:lineNo, :occurredOn, :amount) in lines) {
    // What a broken row means nobody knows.
    if (broken != null && lineNo == broken + (hasHeader ? 2 : 1)) continue;

    expect(('$occurredOn', amount.minor), expected[lineNo], reason: reason);
  }
  if (broken == null) expect(unparsed, isEmpty, reason: reason);

  return true;
}
