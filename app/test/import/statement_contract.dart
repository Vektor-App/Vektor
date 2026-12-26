import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/container_unpacker.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/import/signed_file.dart';
import 'package:vektor_app/src/import/unpack_task.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/statement_parser.dart';
import 'package:vektor_app/src/parse/statement_trial.dart';
import 'package:vektor_app/src/parse/template_matcher.dart';
import 'package:vektor_core/vektor_core.dart';

import 'unpacker_contract.dart' show throwsUnreadable;

const _header = 'Date;Text;Amount';

/// Of a table with [_header].
const _table = <String, Object?>{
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
};

/// Of the table in the made-up PDF files.
const _page = <String, Object?>{
  'kind': 'statement',
  'fileType': 'pdf',
  'header': 'Grocery store',
  'columnStarts': [40, 140, 380],
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
};

/// Null removes the field.
StatementTemplate _with(
  Map<String, Object?> json, [
  Map<String, Object?> changes = const {},
]) {
  final template = Template.fromJson(
    {...json, ...changes}..removeWhere((_, value) => value == null),
  );
  final errors = TemplateValidator.validate(template);
  if (errors.isNotEmpty) throw StateError('$errors');

  return template as StatementTemplate;
}

Unpacked _file(String text) =>
    Unpacked([PlainFile(null, utf8.encode(text))], SignatureCheck.none);

/// A page of rows 20 points apart: a row has the texts and where they begin.
/// Null is a larger space.
PdfPage _pageOf(List<List<(double, String)>?> rows) => PdfPage(
  width: 595,
  height: 842,
  runs: [
    for (final (i, row) in rows.indexed)
      for (final (left, text) in row ?? const <(double, String)>[])
        PdfTextRun(text, left, 20.0 * i, left + 5 * text.length, 20.0 * i + 12),
  ],
);

/// Of a line: the day, the amount and the text.
List<Object?> _brief(ParsedStatement statement) => [
  for (final ImportLine(:occurredOn, :amount, :statementLine)
      in statement.lines)
    ('$occurredOn', amount.minor, statementLine),
];

List<Object?> _left(ParsedStatement statement) => [
  for (final (:lineNo, text: _, :reason) in statement.unparsed)
    (lineNo, reason.name),
];

/// The same for every [ParseRunner].
void testStatements(
  ParseRunner Function() create,
  FutureOr<Uint8List> Function(String name) read,
) {
  Future<Unpacked> unpack(Uint8List bytes, [String? password]) =>
      ContainerUnpacker(create()).unpack(bytes, password: password);

  Future<ParsedStatement> parse(
    StatementTemplate template,
    Unpacked unpacked, {
    String currency = 'EUR',
  }) => StatementParser(create()).parse(
    template,
    unpacked,
    currency: currencies[currency]!,
    today: LocalDate(2026, 12, 20),
  );

  /// The [rows] under the header of [_table], with a name for every column that
  /// the template uses.
  Future<ParsedStatement> parseRows(
    List<String> rows, [
    Map<String, Object?> changes = const {},
  ]) {
    final last = [
      for (final column in changes.values)
        if (column is int) column else if (column is List<int>) ...column,
    ].fold(3, max);
    final header = [
      _header,
      for (var column = 4; column <= last; column++) 'Column $column',
    ].join(';');

    return parse(
      _with(_table, {'header': header, ...changes}),
      _file([header, ...rows].join('\n')),
    );
  }

  test('S-17a a PDF with the right password is parsed', () async {
    final unpacked = await unpack(
      await read('password_aes256.pdf'),
      'пароль-1',
    );
    final statement = await parse(_with(_page), unpacked);

    expect(_brief(statement), [
      ('2026-12-01', -2360, 'Grocery store'),
      ('2026-12-02', 150000, '1 500.00'),
    ]);
    expect(statement.lines.first.merchant, 'Grocery store');
    expect(statement.lines.last.merchant, isNull);
    expect(statement.unparsed, isEmpty);
    expect(statement.period, (
      from: LocalDate(2026, 12, 1),
      to: LocalDate(2026, 12, 2),
    ));
    expect(statement.balance, isNull);
  });

  test('S-17a the table that is attached is parsed as well', () async {
    final unpacked = await unpack(
      await read('password_aes256.pdf'),
      'пароль-1',
    );
    final template = _with(_table, {
      'header': 'Date;Amount;Text',
      'description': [3],
      'amount': 2,
    });

    expect(_brief(await parse(template, unpacked)), [
      ('2026-12-01', -2360, 'Grocery store'),
    ]);
  });

  final signed = _with(_table, {
    'header': null,
    'columnCount': 3,
    'fileName': 'statement',
    'date': 2,
    'description': [1],
  });

  test('S-17b what is signed is parsed', () async {
    final table = await unpack(await read('digit.p7s'));
    expect(table.signature.state, SignatureState.valid);
    expect(_brief(await parse(signed, table)), [('2026-12-01', -2360, '1')]);

    final pages = await unpack(await read('rsa.p7s'));
    expect(_brief(await parse(_with(_page), pages)).first, (
      '2026-12-01',
      -2360,
      'Grocery store',
    ));
  });

  test('S-17c the state of the signature stays next to the lines', () async {
    final bytes = Uint8List.fromList(await read('digit.p7s'));
    final at = latin1.decode(bytes).indexOf('23.60');
    bytes[at] = '9'.codeUnitAt(0);
    final unpacked = await unpack(bytes);

    expect(unpacked.signature.state, SignatureState.invalid);
    expect(_brief(await parse(signed, unpacked)), [('2026-12-01', -9360, '1')]);
  });

  group('S-17d test_oversized_file_rejected:', () {
    /// A file of exactly [size] bytes with [count] transactions.
    Uint8List fileOf(int count, {int? size}) {
      final lines = List.filled(count, '2026-12-01;їжа;-1.00');
      final text = [_header, ...lines].join('\n');
      if (size == null) return utf8.encode(text);

      final missing = size - utf8.encode(text).length;
      final each = missing ~/ count ~/ 2;
      final longer = List.filled(count, '2026-12-01;їжа${'ї' * each};-1.00');
      final rest = size - utf8.encode([_header, ...longer].join('\n')).length;

      return utf8.encode(
        [
          _header,
          ...longer.take(count - 1),
          '${longer.last}${' ' * rest}',
        ].join('\n'),
      );
    }

    test('20,000,000 bytes and 10,000 lines are accepted', () async {
      final bytes = fileOf(maxImportLines, size: maxStatementBytes);
      expect(bytes, hasLength(20000000));

      final statement = await parse(_with(_table), await unpack(bytes));
      expect(statement.lines, hasLength(10000));
      expect(statement.unparsed, isEmpty);
      expect(
        statement.lines.last.statementLine.length,
        lessThanOrEqualTo(maxStatementLineLength),
      );
    });

    test('a byte more is refused', () {
      expect(
        unpack(fileOf(maxImportLines, size: maxStatementBytes + 1)),
        throwsUnreadable(UnreadableReason.tooLarge),
      );
    });

    test('a line more is refused, also when it cannot be read', () async {
      for (final bytes in [
        fileOf(10001),
        fileOf(12000),
        Uint8List.fromList([...fileOf(10000), ...utf8.encode('\n;Total;')]),
      ]) {
        await expectLater(
          parse(_with(_table), await unpack(bytes)),
          throwsUnreadable(UnreadableReason.tooLarge),
        );
      }
    });

    test('the lines of a PDF are counted after the reading', () async {
      Unpacked pdf(int count) => Unpacked([
        PdfFile(null, [
          for (var i = 0; i < count; i += 40)
            _pageOf([
              for (var j = i; j < i + 40 && j < count; j++)
                [(50, '2026-12-01'), (150, 'Grocery store'), (400, '-1.00')],
            ]),
        ]),
      ], SignatureCheck.none);

      expect((await parse(_with(_page), pdf(10000))).lines, hasLength(10000));
      await expectLater(
        parse(_with(_page), pdf(10001)),
        throwsUnreadable(UnreadableReason.tooLarge),
      );
    });
  });

  test('S-17e a file that the template is not for is told', () async {
    final page = Unpacked([
      PdfFile(null, [
        _pageOf([
          [(150, 'Grocery store')],
          [(50, '2026-12-01'), (150, 'Shop'), (400, '-1.00')],
          [(50, 'Balance on 2026-12-01: 5.00')],
        ]),
      ]),
    ], SignatureCheck.none);
    expect((await parse(_with(_page), page)).lines, hasLength(1));

    for (final (template, unpacked) in [
      // The columns are somewhere else.
      (
        _with(_page, {
          'columnStarts': [500, 520, 540],
        }),
        page,
      ),
      (
        _with(_page, {
          'columnStarts': [500, 520, 540],
          'balanceAfter': 'Balance',
        }),
        page,
      ),
      (_with(_table), _file('')),
      (_with(_table), _file('\n;;\n')),
      (_with(_page), _file(_header)),
      (_with(_table), const Unpacked([], SignatureCheck.none)),
      // Not UTF-8.
      (_with(_table), await unpack(await read('windows1250.csv'))),
      // 0x81 is no character of windows-1250.
      (
        _with(_table, {'encoding': 'windows1250'}),
        Unpacked([
          PlainFile(null, Uint8List.fromList([0x81])),
        ], SignatureCheck.none),
      ),
      // A page without a text, as of a scan.
      (
        _with(_page),
        Unpacked([
          PdfFile(null, [_pageOf([])]),
        ], SignatureCheck.none),
      ),
    ]) {
      await expectLater(
        parse(template, unpacked),
        throwsUnreadable(UnreadableReason.wrongTemplate),
      );
    }
  });

  test('a page with only a balance is not a wrong file', () async {
    final statement = await parse(
      _with(_page, {'balanceAfter': 'Saldo'}),
      Unpacked([
        PdfFile(null, [
          _pageOf([
            [(150, 'Grocery store')],
            [(50, 'Saldo on 2026-12-19: 7.00')],
          ]),
        ]),
      ], SignatureCheck.none),
    );

    expect(statement.lines, isEmpty);
    expect(statement.unparsed, isEmpty);
    expect(statement.balance, (
      amount: Money(700, currencies['EUR']!),
      date: LocalDate(2026, 12, 19),
    ));
  });

  test('a month without transactions is not a wrong file', () async {
    final statement = await parse(_with(_table), _file(_header));

    expect(statement.lines, isEmpty);
    expect(statement.unparsed, isEmpty);
    expect(statement.period, isNull);
  });

  test('S-17k what takes too long is told', () async {
    expect(StatementParser.parseTimeout, const Duration(seconds: 30));

    await expectLater(
      StatementParser(create(), timeout: const Duration(milliseconds: 1)).parse(
        _with(_table),
        _file('$_header\n${'a;' * 5000000}'),
        currency: currencies['EUR']!,
        today: LocalDate(2026, 12, 20),
      ),
      throwsUnreadable(UnreadableReason.timeout),
    );
  });

  test('a Polish table: windows-1250, newest first, a balance', () async {
    final template = _with(_table, {
      'header': 'Data operacji;Opis operacji;Kwota;Waluta;Saldo po operacji',
      'encoding': 'windows1250',
      'decimal': 'comma',
      'dateFormat': 'dd.MM.yyyy',
      'currency': 4,
      'balance': 5,
      'balanceLine': 'first',
    });
    final unpacked = await unpack(await read('windows1250.csv'));
    final statement = await parse(template, unpacked, currency: 'PLN');

    expect(_brief(statement), [
      ('2026-12-18', -2360, 'Sklep "Żabka"; Łódź'),
      ('2026-12-17', 150000, 'Zwrot za kurs'),
    ]);
    // What is above the header is not a line, and the numbers are of the file.
    expect(statement.lines.map((line) => line.lineNo), [5, 6]);
    expect(statement.unparsed, isEmpty);
    expect(statement.balance, (
      amount: Money(147640, currencies['PLN']!),
      date: LocalDate(2026, 12, 18),
    ));

    final other = await parse(template, unpacked);
    expect(other.lines, isEmpty);
    expect(_left(other), [(5, 'otherCurrency'), (6, 'otherCurrency')]);
  });

  test('a Ukrainian table: windows-1251, two columns, a last row', () async {
    final template = _with(_table, {
      'header': 'Дата;Опис;Дебет;Кредит',
      'encoding': 'windows1251',
      'decimal': 'comma',
      'dateFormat': 'dd.MM.yyyy',
      'amount': null,
      'sign': null,
      'expense': 3,
      'income': 4,
      'balanceAfter': 'Вихідний залишок',
    });
    final unpacked = await unpack(await read('windows1251.csv'));
    final statement = await parse(template, unpacked, currency: 'UAH');

    expect(_brief(statement), [
      ('2026-12-17', -4500, 'Продукти, їжа'),
      ('2026-12-18', 120050, 'Повернення'),
    ]);
    expect(statement.unparsed, isEmpty);
    expect(statement.balance, (
      amount: Money(315550, currencies['UAH']!),
      date: LocalDate(2026, 12, 18),
    ));
  });

  test('of several files the one with the header is read', () async {
    final statement = await parse(
      _with(_table),
      Unpacked([
        PlainFile('about.csv', utf8.encode('About;this;file')),
        PlainFile('lines.csv', utf8.encode('$_header\n2026-12-01;Shop;-1.00')),
      ], SignatureCheck.none),
    );

    expect(_brief(statement), [('2026-12-01', -100, 'Shop')]);
    expect(statement.hasOtherFiles, isFalse);
  });

  test(
    'of several files with the header one is read, and that is told',
    () async {
      PlainFile file(String text) => PlainFile(
        '$text.csv',
        utf8.encode('$_header\n2026-12-01;$text;-1.00'),
      );
      final statement = await parse(
        _with(_table),
        Unpacked([file('Main'), file('Savings')], SignatureCheck.none),
      );

      expect(_brief(statement), [('2026-12-01', -100, 'Main')]);
      expect(statement.hasOtherFiles, isTrue);
    },
  );

  test('without its header a table is read from the first row', () async {
    final rows = List.filled(100, '2026-12-01;Shop;-1.00').join('\n');
    final statement = await parse(
      _with(_table),
      _file('$rows\n$_header\n2026-12-02;Shop;-1.00'),
    );

    // The header is too far down.
    expect(statement.lines, hasLength(101));
    expect(_left(statement), [(101, 'noAmount')]);
  });

  test('a line that cannot be read is left out with its number', () async {
    final statement = await parseRows([
      '2026-12-01;Commission;',
      '2026-12-32;Pharmacy;-8.10',
      '',
      'Page total;;',
      '2026-12-01;Fee;0.00',
      '2026-12-21;Rent;-5.00',
      '2026-12-01;Shoes;-5.00 USD',
      '2026-12-01;Bus;-1.2.3',
      '2026-12-02;Cinema;-21.00',
    ]);

    expect(_left(statement), [
      (2, 'noAmount'),
      (3, 'noDate'),
      (5, 'noAmount'),
      (6, 'zeroAmount'),
      (7, 'futureDate'),
      (8, 'otherCurrency'),
      (9, 'noAmount'),
    ]);
    expect(statement.unparsed.first.text, '2026-12-01;Commission;');
    expect(_brief(statement), [('2026-12-02', -2100, 'Cinema')]);
    // Without the day that has not come.
    expect(statement.period, (
      from: LocalDate(2026, 12, 1),
      to: LocalDate(2026, 12, 2),
    ));
  });

  test('quotes hold separators and line breaks, and swallow no rows', () async {
    final statement = await parseRows([
      '2026-12-01;"Shop; ""North""\nstreet 5";-1.00',
      '2026-12-02;"Shop" Ltd;-2.00',
      '2026-12-03;"Bakery;-3.00',
      '2026-12-04;Cafe;"-4.00"',
      '2026-12-05;"Bar;-5.00',
    ]);

    expect(_brief(statement), [
      ('2026-12-01', -100, 'Shop; "North" street 5'),
      ('2026-12-02', -200, '"Shop" Ltd'),
      ('2026-12-03', -300, '"Bakery'),
      ('2026-12-04', -400, 'Cafe'),
      ('2026-12-05', -500, '"Bar'),
    ]);
    expect(statement.lines.map((line) => line.lineNo), [2, 4, 5, 6, 7]);
  });

  test('a quote that is not closed takes no other row along', () async {
    final statement = await parseRows([
      '2026-12-01;"Pyaterochka trunc;-5.00',
      '2026-12-02;Rent;-700.00',
      '2026-12-03;TV 55";-100.00',
      '2026-12-04;"Shop;-1.00',
      '2026-12-32;Bad day;-2.00',
      'a total 5";',
      '2026-12-05;"Two rows',
      'of text";-3.00;',
      '2026-12-06;"Without an amount',
      '2026-12-07',
      'end";-4.00',
    ]);

    expect(_brief(statement), [
      ('2026-12-01', -500, '"Pyaterochka trunc'),
      ('2026-12-02', -70000, 'Rent'),
      ('2026-12-03', -10000, 'TV 55"'),
      ('2026-12-04', -100, '"Shop'),
      ('2026-12-05', -300, 'Two rows of text'),
    ]);
    expect(_left(statement), [
      (6, 'noDate'),
      (7, 'noAmount'),
      (10, 'noAmount'),
      (11, 'noAmount'),
      (12, 'noAmount'),
    ]);
  });

  test('a row with line breaks has the cells of the header', () async {
    Future<List<Object?>> left(List<String> rows) async =>
        _left(await parseRows(rows));

    // Too few, too many.
    final few = await parseRows(['2026-12-01;"Shop;-4.00', 'Total 5"']);
    expect(_brief(few), [('2026-12-01', -400, '"Shop')]);
    expect(_left(few), [(3, 'noAmount')]);
    expect(
      await left([
        '2026-12-01;Shop;-3.00',
        '2026-12-01;Shop;-1.00;"A note',
        'of text"',
      ]),
      [(3, 'movedCells'), (4, 'noAmount')],
    );

    // A row in it, with a day that cannot be read.
    for (final (row, end) in [
      ('2026-13-01;Rent;', ''),
      ('2026-13-01;Rent;-7.00', ';'),
    ]) {
      final statement = await parseRows([
        '2026-12-01;"Shop;-1.00',
        row,
        'x";-2.00$end',
      ]);
      expect(_brief(statement), [('2026-12-01', -100, '"Shop')]);
      expect(statement.unparsed.map((line) => line.lineNo), [3, 4]);
    }
  });

  test('a row with more cells than the header is not read', () async {
    const commas = {
      'header': 'Date,Text,Amount',
      'separator': 'comma',
      'decimal': 'comma',
    };
    Future<ParsedStatement> read(
      List<String> rows, [
      Map<String, Object?> changes = const {},
    ]) => parse(
      _with(_table, {...commas, ...changes}),
      _file(['Date,Text,Amount', ...rows].join('\n')),
    );

    final statement = await read([
      '2026-12-01,Shop,-5,50',
      '2026-12-01,,-5,50',
      '2026-12-01,Shop,"-5,50",',
      '2026-12-01,Shop,-5',
    ]);
    expect(_brief(statement), [('2026-12-01', -550, 'Shop')]);
    expect(_left(statement), [
      (2, 'movedCells'),
      (3, 'movedCells'),
      (5, 'noAmount'),
    ]);

    // Without the header the row has just enough cells.
    final headless = await read(
      ['2026-12-01,Shop,-5,50'],
      {'header': null, 'columnCount': 3, 'fileName': 'x'},
    );
    expect(headless.lines, isEmpty);
    expect(headless.unparsed, hasLength(2));
  });

  test('an amount is never taken from a cell that has moved', () async {
    Future<ParsedStatement> of(
      String separator,
      String row, {
      String header = _header,
      Map<String, Object?> changes = const {},
    }) {
      final names = header.replaceAll(';', separator);

      return parse(
        _with(_table, {
          'header': names,
          'separator': switch (separator) {
            ',' => 'comma',
            '\t' => 'tab',
            _ => 'semicolon',
          },
          ...changes,
        }),
        _file('$names\n$row'),
      );
    }

    for (final (separator, row) in [
      (';', '2026-12-01;Invoice; 12;-23.60'),
      (',', '2026-12-01,Shop, 5,-23.60'),
      ('\t', '2026-12-01\tShop\t2\t-23.60'),
      (';', '2026-12-01;Card;1234;-23.60'),
      // A cell without a name is not known either.
      (';', '2026-12-01;Shop;-1.00;x'),
    ]) {
      final statement = await of(separator, row);
      expect(statement.lines, isEmpty, reason: row);
      expect(_left(statement), [(2, 'movedCells')], reason: row);
    }

    // The last cells are empty, so only their number tells it.
    const withNote = '$_header;Note';
    for (final (header, row) in [
      (withNote, '2026-12-01;Invoice; 12;-23.60;'),
      ('$_header;', '2026-12-01;Invoice; 12;-23.60'),
      ('$withNote;', '2026-12-01;Invoice; 12;-23.60;;'),
    ]) {
      final statement = await of(';', row, header: header);
      expect(statement.lines, isEmpty, reason: row);
      expect(_left(statement), [(2, 'movedCells')], reason: row);
    }
    final income = await of(
      ';',
      '2026-12-01;Shop; Ltd;23.60;',
      header: 'Date;Text;Out;In',
      changes: {'amount': null, 'sign': null, 'expense': 3, 'income': 4},
    );
    expect(_left(income), [(2, 'movedCells')]);

    // Without a header the template tells it.
    final headless = await parse(
      _with(_table, {'header': null, 'columnCount': 3, 'fileName': 'x'}),
      _file(
        'Account;EUR\n2026-12-01;Shop;-1.00;\n2026-12-01;Invoice; 12;-23.60;',
      ),
    );
    expect(_brief(headless), [('2026-12-01', -100, 'Shop')]);
    expect(_left(headless), [(1, 'noAmount'), (3, 'movedCells')]);

    // Nothing has moved here.
    expect(_brief(await of(';', '2026-12-01;Shop;-1.00;')), [
      ('2026-12-01', -100, 'Shop'),
    ]);
    expect(
      _brief(
        await of(';', '2026-12-01;Shop;-1.00;;', header: '$_header;Note;'),
      ),
      [('2026-12-01', -100, 'Shop')],
    );

    // Without the header of the template a column can have moved.
    final moved = await parse(
      _with(_table),
      _file('Date;Text;Fee;Amount\n2026-12-01;Shop;5.00;-1.00'),
    );
    expect(moved.lines, isEmpty);
    expect(moved.unparsed, hasLength(2));
  });

  /// What is read, with the [rows] under the [header], and what is not.
  Future<List<List<Object?>>> readRows(
    String header,
    List<String> rows, [
    Map<String, Object?> changes = const {},
  ]) async {
    final statement = await parse(
      _with(_table, {'header': header, ...changes}),
      _file([header, ...rows].join('\n')),
    );

    return [
      [for (final line in statement.lines) line.amount.minor],
      _left(statement),
    ];
  }

  test('a table without a header needs the number of its columns', () async {
    Future<ParsedStatement> read(List<String> rows, {required int? count}) =>
        parse(
          StatementTemplate(
            fileType: StatementFileType.csv,
            fileName: 'x',
            encoding: TextEncoding.utf8,
            separator: ColumnSeparator.semicolon,
            columnCount: count,
            decimal: DecimalSign.point,
            dateFormat: 'yyyy-MM-dd',
            date: 1,
            description: const [2],
            amount: 3,
            sign: AmountSign.minusIsExpense,
          ),
          _file(rows.join('\n')),
        );

    // Every row has moved, so the rows do not tell it.
    for (final rows in [
      ['2026-12-01;Invoice; 12;-23.60'],
      ['2026-12-01;Card;1234;-23.60', '2026-12-02;Card;1234;-7.00'],
    ]) {
      final statement = await read(rows, count: 3);
      expect(statement.lines, isEmpty, reason: '$rows');
      expect(_left(statement), [
        for (var i = 1; i <= rows.length; i++) (i, 'movedCells'),
      ]);
    }
    expect(_brief(await read(['2026-12-01;Shop;-23.60;'], count: 3)), [
      ('2026-12-01', -2360, 'Shop'),
    ]);
    await expectLater(
      read(['2026-12-01;Shop;-23.60'], count: null),
      throwsUnreadable(UnreadableReason.wrongTemplate),
    );
  });

  test('a separator at the end of every row moves nothing', () async {
    const names = '$_header;Balance';
    const rows = ['2026-12-01;Shop;-1.00;99.00', '2026-12-02;Rent;-5;94.00'];
    final withEnds = [for (final row in rows) '$row;'];

    for (final (header, lines) in [
      (names, withEnds),
      ('$names;', rows),
      ('$names;', withEnds),
    ]) {
      expect(await readRows(header, lines), [
        [-100, -500],
        <Object?>[],
      ], reason: '$header $lines');
    }
    // The header of the file is not written as that of the template.
    final other = await parse(
      _with(_table, {'header': names}),
      _file(['$names;', ...withEnds].join('\n')),
    );
    expect(other.lines, hasLength(2));

    // Here one has moved.
    for (final row in [
      '2026-12-01;Invoice; 12;-23.60;;',
      '2026-12-01;Invoice; 12;-23.60;',
      '2026-12-01;Card;1234;;',
    ]) {
      expect(await readRows(names, [row]), [
        <Object?>[],
        [(2, 'movedCells')],
      ], reason: row);
    }
    expect(await readRows(_header, ['2026-12-01;Invoice; 12;']), [
      <Object?>[],
      [(2, 'movedCells')],
    ]);
    // The others show that the bank does not end its rows so.
    expect(
      await readRows('$names;', [...rows, '2026-12-03;Invoice;12.00;-3.00;']),
      [
        [-100, -500],
        [(4, 'movedCells')],
      ],
    );
  });

  test('an amount with a comma in it is not cut', () async {
    const commas = {'separator': 'comma'};

    for (final (header, row) in [
      ('Date,Text,Amount,Balance', '2026-12-01,Rent,-1,234.50'),
      ('Date,Text,Amount,Balance', '2026-12-01,Rent,-1,234'),
      ('Date,Text,Amount,Balance,Note', '2026-12-01,Rent,€1,234,567.00'),
    ]) {
      expect(await readRows(header, [row], commas), [
        <Object?>[],
        [(2, 'movedCells')],
      ], reason: row);
    }
    expect(
      await readRows('Date,Text,Amount,Balance', [
        '2026-12-01,Rent,"-1,234.50",234.50',
        '2026-12-01,Rent,-1.00,234.50',
        '2026-12-01,Rent,-1,1234.50',
      ], commas),
      [
        [-123450, -100, -100],
        <Object?>[],
      ],
    );
  });

  test('a row without one of its cells is not read', () async {
    const names = '$_header;Balance';
    const changes = {'balance': 4, 'balanceLine': 'last'};

    for (final row in ['2026-12-02;-5.00;94.00', '2026-12-02;-5.00;94.00;']) {
      expect(
        await readRows(names, ['2026-12-01;Shop;-1.00;99.00', row], changes),
        [
          [-100],
          [(3, 'movedCells')],
        ],
        reason: row,
      );
    }
    // Also when the balance is not marked.
    expect(
      await readRows(names, [
        '2026-12-01;Shop;-1.00;99.00',
        '2026-12-02;-5.00;94.00',
      ]),
      [
        [-100],
        [(3, 'movedCells')],
      ],
    );
    // The amount itself is not there.
    expect(
      await readRows(names, [
        '2026-12-01;Shop;-1.00;99.00',
        '2026-12-02;Rent;94.00',
      ], changes),
      [
        [-100],
        [(3, 'movedCells')],
      ],
    );
    // No row has the last cell.
    expect(await readRows('$_header;Note', ['2026-12-01;-7.00;-1.00']), [
      [-100],
      <Object?>[],
    ]);
    // The day before the amount is no amount.
    expect(
      await readRows(
        'Date;Amount;Text;Note',
        ['01.12.2026;-1.00;Shop;x', '02.12.2026;-5.00;Rent'],
        const {
          'dateFormat': 'dd.MM.yyyy',
          'amount': 2,
          'description': [3],
        },
      ),
      [
        [-100, -500],
        <Object?>[],
      ],
    );
    // The bank writes the balance only at the end of a day.
    expect(
      await readRows(names, [
        '2026-12-01;Shop;-1.00;',
        '2026-12-01;Rent;-5.00;94.00',
      ], changes),
      [
        [-100, -500],
        <Object?>[],
      ],
    );
  });

  test('the form of a template shows what is read in a page', () async {
    final files = (await unpack(await read('plain.pdf'))).files;
    Future<StatementTrial?> tried([StatementFields? fields]) => create().run(
      StatementTrialTask(
        files,
        fileName: 'december.pdf',
        currency: currencies['EUR']!,
        today: LocalDate(2026, 12, 20),
        fields: fields,
      ),
      const Duration(minutes: 1),
    );

    final first = (await tried())!;
    expect(first.fields['columnStarts'], hasLength(3));
    expect(first.page, isNotNull);

    final trial = (await tried({...first.fields, 'header': 'Grocery store'}))!;
    expect(trial.statement!.lines, isNotEmpty);
    expect(trial.isRecognized, isTrue);
  });

  test('an ordinary statement is read as a whole', () async {
    const last = {'balance': 4, 'balanceLine': 'last'};

    for (final (name, header, rows, changes, minor) in [
      (
        'a day before the amount',
        'Date;Text;Booked;Amount;Balance',
        [
          '01.12.2026;Shop;02.12.2026;-1.00;',
          '01.12.2026;Rent;02.12.2026;-5.00;94.00',
          '03.12.2026;Shop;04.12.2026;-2.00;',
        ],
        {
          'dateFormat': 'dd.MM.yyyy',
          'amount': 4,
          'balance': 5,
          'balanceLine': 'last',
        },
        [-100, -500, -200],
      ),
      (
        'the amount in the currency of the shop',
        'Date;Text;Original;Amount;Balance',
        [
          '2026-12-01;Shop;-4.00 PLN;-1.00;',
          '2026-12-01;Rent;-5.00;-5.00;94.00',
          '2026-12-02;Shop;-8.00 PLN;-2.00;',
        ],
        {'amount': 4, 'balance': 5, 'balanceLine': 'last'},
        [-100, -500, -200],
      ),
      (
        'the balance of the end of the day in every row',
        '$_header;Balance',
        [
          '2026-12-01;A;-1.00;99.00',
          '2026-12-02;B;-2.00;94.00',
          '2026-12-02;C;-3.00;94.00',
          '2026-12-03;D;10.00;104.00',
        ],
        last,
        [-100, -200, -300, 1000],
      ),
      (
        'whole amounts and a separator at the end',
        _header,
        ['2026-12-01;Shop;12;', '2026-12-02;Rent;120;'],
        const <String, Object?>{},
        [1200, 12000],
      ),
      (
        'whole amounts with a balance and a separator at the end',
        '$_header;Balance',
        ['2026-12-01;Shop;12;500;', '2026-12-02;Rent;120;620;'],
        last,
        [1200, 12000],
      ),
    ]) {
      expect(await readRows(header, rows, changes), [
        minor,
        <Object?>[],
      ], reason: name);
    }

    // An amount is left out, and the balance stands in its place. The bank ends
    // its rows with a separator.
    const last5 = {'amount': 4, 'balance': 5, 'balanceLine': 'last'};
    const two = 'Date;Text;Original;Amount;Balance';
    const lacking = '2026-12-02;Cafe;-1.00;91.00;';
    expect(
      await readRows(two, [
        '2026-12-01;Rent;-5.00;-5.00;94.00;',
        '2026-12-01;Shop;-2.00;-2.00;92.00;',
        lacking,
      ], last5),
      [
        [-500, -200],
        [(4, 'movedCells')],
      ],
    );
    // Of two rows nobody knows how the bank ends them.
    expect(
      await readRows(two, [
        '2026-12-01;Rent;-5.00;-5.00;92.00;',
        lacking,
      ], last5),
      [
        <int>[],
        [(2, 'movedCells'), (3, 'movedCells')],
      ],
    );
    // The same without a balance and a separator.
    expect(
      await readRows(
        'Date;Text;Original;Kind;Amount;Note',
        ['2026-12-01;Rent;-5.00;Card;-5.00;', '2026-12-02;Cafe;-1.00;Card;12'],
        {'amount': 5},
      ),
      [
        [-500],
        [(3, 'movedCells')],
      ],
    );
    // The text is left out, although the bank writes two amounts.
    expect(
      await readRows(
        'Date;Text;Original;Amount;Balance',
        ['2026-12-01;Shop;-1.00;-1.00;99.00', '2026-12-02;-5.00;-5.00;94.00;'],
        {'amount': 4, 'balance': 5, 'balanceLine': 'last'},
      ),
      [
        [-100],
        [(3, 'movedCells')],
      ],
    );
    // A row with a cell more than the bank writes.
    expect(
      await readRows(_header, [
        '2026-12-01;Shop;12;',
        '2026-12-02;Rent;120;',
        '2026-12-03;Invoice;7;;',
      ]),
      [
        [1200, 12000],
        [(4, 'movedCells')],
      ],
    );
  });

  group('a balance that does not follow from the others:', () {
    const names = '$_header;Balance';
    const rows = [
      '2026-12-01;A;-1.00;99.00',
      '2026-12-02;B;-2.00;97.00',
      '2026-12-02;C;-3.00;94.00',
      '2026-12-03;D;10.00;104.00',
    ];
    const last = {'balance': 4, 'balanceLine': 'last'};
    const first = {'balance': 4, 'balanceLine': 'first'};

    test('its line is not read', () async {
      expect(await readRows(names, rows, last), [
        [-100, -200, -300, 1000],
        <Object?>[],
      ]);
      expect(await readRows(names, rows.reversed.toList(), first), [
        [1000, -300, -200, -100],
        <Object?>[],
      ]);

      const moved = '2026-12-03;Invoice; 12;-23.60';
      expect(await readRows(names, [...rows, moved], last), [
        [-100, -200, -300, 1000],
        [(6, 'otherBalance')],
      ]);
      expect(await readRows(names, [moved, ...rows.reversed], first), [
        [1000, -300, -200, -100],
        [(2, 'otherBalance')],
      ]);
      // The line after it is right.
      expect(
        await readRows(names, [
          ...rows,
          moved,
          '2026-12-04;E;-4.00;76.40',
          '2026-12-04;F;-6.40;70.00',
        ], last),
        [
          [-100, -200, -300, 1000, -400, -640],
          [(6, 'otherBalance')],
        ],
      );
      // Nothing says which one of the first two it is.
      expect(await readRows(names, [moved, ...rows], last), [
        [-200, -300, 1000],
        [(2, 'otherBalance'), (3, 'otherBalance')],
      ]);
    });

    test('it is not the balance of the account', () async {
      final statement = await parseRows([
        ...rows,
        '2026-12-03;Invoice; 12;-23.60',
      ], last);

      expect(statement.balance, isNull);
    });

    test('not when the bank does not count so', () async {
      // In another order within a day, and after a line that is left out.
      expect(
        await readRows(names, [
          '2026-12-01;B;-2.00;97.00',
          rows[0],
          rows[2],
          '2026-12-03;Fee;?;93.00',
          '2026-12-03;D;10.00;103.00',
        ], last),
        [
          [-200, -100, -300, 1000],
          [(5, 'noAmount')],
        ],
      );
      // The limit of a credit card grows with an expense.
      const debt = ['2026-12-01;A;-1.00;11.00', '2026-12-02;B;-2.00;13.00'];
      expect((await readRows(names, debt, last)).first, [-100, -200]);
    });
  });

  test('the ends of the lines of every system are known', () async {
    for (final end in ['\n', '\r\n', '\r']) {
      final statement = await parse(
        _with(_table),
        _file('\uFEFF$_header$end${end}2026-12-01;A;-1.00${end}x;B;-1.00$end'),
      );

      expect(statement.lines.single.lineNo, 3, reason: jsonEncode(end));
      expect(_left(statement), [(4, 'noDate')], reason: jsonEncode(end));
    }
  });

  test('the decimal sign of the template decides', () async {
    for (final (decimal, text, minor) in [
      ('point', '1,684', 168400),
      ('point', '-1,684.2', -168420),
      ('point', '1 684.20', 168420),
      ('point', "1'684.20", 168420),
      ('point', '1.684,20', null),
      ('point', '1.684', null),
      ('point', '12,50', null),
      ('point', '5.500', 550),
      ('comma', '1.684', 168400),
      ('comma', '−1 684,20', -168420),
      ('comma', '1\u00A0684\u00A0000,2', 168400020),
      ('comma', '1.684 000,20', null),
      ('comma', '12.50', null),
      ('comma', '-12,50 zł', null),
      ('comma', '€ -12,50', -1250),
      ('comma', '-€12,50', -1250),
      ('comma', '12,50 EUR', 1250),
      ('comma', '12,5O', null),
    ]) {
      final statement = await parseRows(
        ['2026-12-01;Shop;$text'],
        {'decimal': decimal},
      );

      expect(
        statement.lines.firstOrNull?.amount.minor,
        minor,
        reason: '$decimal $text',
      );
    }
  });

  test('one column with a plus for an expense, or two columns', () async {
    final plus = await parseRows(
      ['2026-12-01;Shop;5.00', '2026-12-01;Refund;-3.00'],
      {'sign': 'plusIsExpense'},
    );
    expect(plus.lines.map((line) => line.amount.minor), [-500, 300]);

    final two = await parseRows(
      [
        '2026-12-01;Shop;5.00;0.00',
        '2026-12-01;Shop;-6.00;',
        '2026-12-01;Refund;-;7.00',
        '2026-12-01;Both;8.00;9.00',
        '2026-12-01;Taken back;;-9.00',
        '2026-12-01;None;;',
        '2026-12-01;Zero;0.00;0.00',
        '2026-12-01;Broken;x1;9.00',
      ],
      {'amount': null, 'sign': null, 'expense': 3, 'income': 4},
    );
    expect(two.lines.map((line) => line.amount.minor), [-500, -600, 700]);
    expect(_left(two), [
      (5, 'noAmount'),
      (6, 'noAmount'),
      (7, 'noAmount'),
      (8, 'zeroAmount'),
      (9, 'noAmount'),
    ]);
  });

  test('every format of the dates is read', () async {
    for (final (format, text, date) in [
      ('dd.MM.yyyy', '05.12.2026', '2026-12-05'),
      ('dd.MM.yyyy', '5.12.2026 14:20', '2026-12-05'),
      ('dd.MM.yyyy', '05.12.20261', null),
      ('dd.MM.yyyy', '2026-12-05', null),
      ('dd.MM.yy', '05.12.26', '2026-12-05'),
      ('dd.MM.yy', '05.12.2026', null),
      ('dd-MM-yyyy', '05-12-2026', '2026-12-05'),
      ('dd/MM/yyyy', '05/12/2026', '2026-12-05'),
      ('MM/dd/yyyy', '12/05/2026', '2026-12-05'),
      ('yyyy-MM-dd', '2026-12-05T14:20:00', '2026-12-05'),
      ('yyyy.MM.dd', '2026.12.05', '2026-12-05'),
      ('yyyy/MM/dd', '2026/12/05', '2026-12-05'),
      ('dd.MM', '05.12', '2026-12-05'),
      ('dd.MM', '20.12', '2026-12-20'),
      ('dd.MM', '21.12', '2025-12-21'),
      ('dd.MM', '29.02', null),
      ('dd.MM', '05.12.2025', null),
    ]) {
      final statement = await parseRows(
        ['$text;Shop;-1.00'],
        {'dateFormat': format},
      );

      expect(
        statement.lines.firstOrNull?.occurredOn.toString(),
        date,
        reason: '$format $text',
      );
    }
  });

  test('a long text is cut, and an id that comes twice is no id', () async {
    final long = '${'a' * 199}😀${'b' * 1000}';
    final statement = await parseRows(
      [
        '2026-12-01;$long;-1.00;id-1',
        '2026-12-01;Shop;-1.00;id-2',
        '2026-12-02;Shop;-1.00;id-2',
        '2026-12-02;Shop;-1.00;${'9' * 201}',
        '2026-12-02;Shop;-1.00;',
      ],
      {
        'bankId': 4,
        'description': [2, 5],
      },
    );

    expect(statement.lines.map((line) => line.externalId), [
      'id-1',
      null,
      null,
      null,
      null,
    ]);
    expect(statement.lines.first.merchant, 'a' * 199);
    expect(statement.lines.first.statementLine, long.substring(0, 1000));
  });

  test('a balance that is not clearly the last one is not taken', () async {
    Future<StatementBalance?> balance(
      List<String> rows, {
      String line = 'last',
    }) async =>
        (await parseRows(rows, {'balance': 4, 'balanceLine': line})).balance;
    const first = '2026-12-01;A;-1.00;9.00';
    const second = '2026-12-02;B;-1.00;8.00';

    expect(await balance([first, second]), (
      amount: Money(800, currencies['EUR']!),
      date: LocalDate(2026, 12, 2),
    ));
    expect(await balance([second, first], line: 'first'), isNotNull);
    // The order is another one.
    expect(await balance([second, first]), isNull);
    // A total is not a line.
    expect(await balance([first, second, ';Total;-2.00']), isNotNull);
    expect(await balance([first, second, ';C;-1.00;7.00']), isNull);
    expect(await balance([first, second, '2026-12-02;C;-1.00;?']), isNull);
    expect(await balance([first, second, '2026-12-21;C;-1.00;7.00']), isNull);
  });

  test('a balance is not that of another currency', () async {
    Future<StatementBalance?> balance(List<String> rows) async =>
        (await parseRows(rows, {
          'balance': 4,
          'balanceLine': 'last',
          'currency': 5,
        })).balance;
    const mine = '2026-12-01;A;-1.00;100.00;EUR';

    for (final day in ['01', '02']) {
      expect(await balance([mine, '2026-12-$day;B;-1.00;999.00;USD']), (
        amount: Money(10000, currencies['EUR']!),
        date: LocalDate(2026, 12, 1),
      ));
    }

    // One cell too many: which one is the balance is not clear.
    expect(await balance([mine, '2026-12-01;B;-1;50;999.00;EUR']), isNull);

    // It is of this account, so the balance before it is out of date.
    expect(
      (await parseRows(
        ['2026-12-01;A;-1.00;100.00', '2026-12-01;B;-1.00 USD;999.00'],
        {'balance': 4, 'balanceLine': 'last'},
      )).balance,
      isNull,
    );
  });

  test('a transaction that names the balance is not the balance', () async {
    final statement = await parseRows(
      [
        '2026-12-01;Saldo shop;-1.00',
        '2026-12-02;Transfer from Saldo savings;-5.00 USD',
        '2026-12-02;Saldo club;5.00-',
        '2026-12-32;Saldo;-6.00',
        ';Saldo club;-7.00',
        '31.02;Saldo;',
        'Saldo;;',
        'Saldo on 2026-12-19: 8.00;;',
      ],
      {'balanceAfter': 'Saldo'},
    );

    expect(_brief(statement), [('2026-12-01', -100, 'Saldo shop')]);
    expect(_left(statement), [
      (3, 'otherCurrency'),
      (4, 'noAmount'),
      (5, 'noDate'),
      (6, 'noDate'),
      (7, 'noAmount'),
      (8, 'noAmount'),
    ]);
    expect(statement.balance, (
      amount: Money(800, currencies['EUR']!),
      date: LocalDate(2026, 12, 19),
    ));

    // A number in the column of the amounts is the balance only when the row
    // begins with the text.
    final transfer = await parseRows(
      ['2026-12-01;Shop;-1.00', ';Transfer to Saldo;-9.00'],
      {'balanceAfter': 'Saldo'},
    );
    expect(transfer.balance, isNull);
    expect(_left(transfer), [(3, 'noDate')]);

    final inText = await parseRows(
      ['2026-12-01;Shop;-1.00', 'Your Saldo: 8.00;;'],
      {'balanceAfter': 'Saldo'},
    );
    expect(inText.balance!.amount.minor, 800);

    // What is not taken is shown.
    final two = await parseRows(
      ['2026-12-01;Shop;-1.00', ';Saldo;8.00', ';Saldo;9.00'],
      {'balanceAfter': 'Saldo'},
    );
    expect(two.balance, isNull);
    expect(_left(two), [(3, 'noDate'), (4, 'noDate')]);

    final dollars = await parseRows(
      ['2026-12-01;Shop;-1.00', ';Saldo;8.00', ';Saldo;9.00 USD'],
      {'balanceAfter': 'Saldo'},
    );
    expect(dollars.balance!.amount.minor, 800);
    expect(_left(dollars), [(4, 'otherCurrency')]);

    final one = await parseRows(
      ['2026-12-01;Shop;-1.00', ';Saldo;8.00'],
      {'balanceAfter': 'Saldo'},
    );
    expect(one.balance!.amount.minor, 800);
    expect(one.unparsed, isEmpty);
  });

  test('a balance after a text needs one answer', () async {
    Future<StatementBalance?> balance(List<String> texts) async =>
        (await parseRows(
          ['2026-12-01;A;-1.00', ...texts],
          {'balanceAfter': 'Closing balance', 'dateFormat': 'yyyy-MM-dd'},
        )).balance;

    expect(await balance(['CLOSING  balance;;12.50 EUR']), (
      amount: Money(1250, currencies['EUR']!),
      date: LocalDate(2026, 12, 1),
    ));
    expect((await balance(['Closing balance on 2026-12-19: -5.00;;']))!, (
      amount: Money(-500, currencies['EUR']!),
      date: LocalDate(2026, 12, 19),
    ));
    expect(await balance([]), isNull);
    expect(await balance(['Closing balance;12.50;13.50']), isNull);
    expect(await balance(['Closing balance;12.50 USD;']), isNull);
    expect(await balance(['Closing balance 2026-12-21;12.50;']), isNull);
    expect(
      await balance(['Closing balance;1.00;', 'Closing balance;2.00;']),
      isNull,
    );
  });

  test('a page: rows by their height, descriptions in more rows', () async {
    final statement = await parse(
      _with(_page, {
        'header': 'statement of account',
        'dateFormat': 'dd.MM',
        'balanceAfter': 'Closing balance',
      }),
      Unpacked([
        PdfFile('statement.pdf', [
          _pageOf([
            [(50, 'Statement  of account'), (300, 'Example Bank')],
            [(50, 'Date'), (150, 'Description'), (400, 'Amount')],
            [(50, '18.12'), (150, 'Grocery'), (200, 'store'), (400, '-23.60')],
            [(150, 'North street')],
            null,
            [(150, 'Page 1 of 2')],
            [(50, '18.12'), (150, 'Closing balance fee'), (400, '-1.00')],
          ]),
          _pageOf([
            [(150, 'Example Bank')],
            [(50, '17.12'), (150, 'Salary'), (390, '1'), (400, '500.00')],
            [(50, 'Total'), (150, 'of the page')],
            [(50, '32.12'), (150, 'A wrong day')],
            [(150, 'Without a day'), (400, '1.00-')],
            [(50, '16.12'), (150, 'Without an amount')],
            [(1, 'Closing balance'), (400, '10.12')],
          ]),
        ]),
      ], SignatureCheck.none),
    );

    expect(_brief(statement), [
      ('2026-12-18', -2360, 'Grocery store North street'),
      ('2026-12-18', -100, 'Closing balance fee'),
      ('2026-12-17', 150000, 'Salary'),
    ]);
    expect(statement.lines.map((line) => line.lineNo), [3, 6, 8]);
    expect(_left(statement), [
      (5, 'noAmount'),
      (10, 'noAmount'),
      (11, 'noAmount'),
      (12, 'noAmount'),
    ]);
    expect(statement.balance, (
      amount: Money(1012, currencies['EUR']!),
      date: LocalDate(2026, 12, 18),
    ));
  });

  test('a page: a description that names the balance stays', () async {
    final statement = await parse(
      _with(_page, {'balanceAfter': 'Saldo'}),
      Unpacked([
        PdfFile(null, [
          _pageOf([
            [(150, 'Grocery store')],
            [(50, '2026-12-01'), (150, 'Transfer from'), (400, '-1.00')],
            [(150, 'Saldo savings')],
            [(50, '2026-12-01'), (150, 'Shop'), (400, '-2.00')],
            [(50, 'Saldo: 7.00')],
          ]),
        ]),
      ], SignatureCheck.none),
    );

    expect(_brief(statement), [
      ('2026-12-01', -100, 'Transfer from Saldo savings'),
      ('2026-12-01', -200, 'Shop'),
    ]);
    expect(statement.unparsed, isEmpty);
    expect(statement.balance?.amount.minor, 700);
  });

  test('a page: of two balances none is taken, and both are shown', () async {
    final statement = await parse(
      _with(_page, {'balanceAfter': 'Saldo'}),
      Unpacked([
        PdfFile(null, [
          _pageOf([
            [(150, 'Grocery store')],
            [(50, '2026-12-01'), (150, 'Shop'), (400, '-1.00')],
            [(50, 'Saldo: 2.00')],
            [(50, '2026-12-01'), (150, 'Shop'), (400, '-2.00')],
            [(50, 'Saldo: 7.00')],
          ]),
        ]),
      ], SignatureCheck.none),
    );

    expect(statement.lines, hasLength(2));
    expect(statement.balance, isNull);
    expect(_left(statement), [(3, 'noAmount'), (5, 'noAmount')]);
  });

  group('the template is found', () {
    Future<StatementTemplate?> pick(
      List<StatementTemplate> templates,
      Unpacked unpacked, {
      String? fileName,
    }) =>
        TemplateMatcher(create()).pick(templates, unpacked, fileName: fileName);

    final table = _with(_table);
    final page = _with(_page);
    final spaced = _file('Example Bank;\n\n date ;"TEXT";Amount;;\n');

    test('by the names of the columns or by the first page', () async {
      expect(await pick([page, table], spaced), same(table));
      expect(
        await pick([page, table], await unpack(await read('attachments.pdf'))),
        same(page),
      );
      expect(await pick([], spaced), isNull);
      expect(await pick([page], spaced), isNull);
    });

    test('S-17e not when a column is new or has moved', () async {
      for (final header in [
        'Date;Text;Amount;Balance',
        'Text;Date;Amount',
        'Date;Text',
        'Date,Text,Amount',
      ]) {
        expect(await pick([table], _file(header)), isNull, reason: header);
      }
      // Not UTF-8.
      expect(
        await pick([table], await unpack(await read('windows1250.csv'))),
        isNull,
      );
      // Too far down.
      expect(await pick([table], _file('${'x\n' * 100}$_header')), isNull);
      expect(await pick([table], _file('${'x\n' * 99}$_header')), same(table));
    });

    test('by the name of the file too', () async {
      final named = _with(_table, {'fileName': 'Main_'});
      final onlyName = _with(_table, {
        'header': null,
        'columnCount': 3,
        'fileName': 'main_',
      });

      for (final template in [named, onlyName]) {
        expect(
          await pick([template], spaced, fileName: 'my_MAIN_2026.csv'),
          same(template),
        );
        expect(await pick([template], spaced, fileName: 'x.csv'), isNull);
        expect(await pick([template], spaced), isNull);
      }
      expect(
        await pick([page, onlyName], _file(''), fileName: 'main_.csv'),
        same(onlyName),
      );
    });

    test('and not chosen between several', () async {
      expect(
        await pick([
          table,
          _with(_table, {'decimal': 'comma'}),
        ], spaced),
        isNull,
      );
    });
  });
}
