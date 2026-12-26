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
          ['Date;Text;Original;Value', '2026-12-01;Shop;-4.00;-1.00'],
          'amount',
        ),
        (
          'no amount has a minus',
          ['Date;Text;Value', '2026-12-01;Shop;1.00'],
          'amount',
        ),
        (
          'two columns have texts',
          ['Date;Text;Kind;Amount', '2026-12-01;Shop;Card;-1.00'],
          'description',
        ),
        (
          'the only column with a minus is the balance',
          [
            'Date;Text;Value;Total',
            '2026-12-01;A;23.60;-123.60',
            '2026-12-02;B;8.10;-131.70',
          ],
          'amount',
        ),
        (
          'the only column with a minus is a fee',
          [
            'Date;Text;Value;Fee',
            '2026-12-01;A;23.60;0.00',
            '2026-12-02;B;8.10;-0.50',
          ],
          'amount',
        ),
        (
          'the fee has decimals and the amount has none',
          ['Date;Text;Value;Fee', '2026-12-01;A;-23;-0.50'],
          'amount',
        ),
        (
          'the amounts are in another currency',
          ['Date;Text;Original;Value', '2026-12-01;A;-4.00 PLN;-1.00'],
          'amount',
        ),
        (
          'the incomes are in a column of their own',
          ['Date;Text;Out;In', '2026-12-01;A;-5.00;', '2026-12-02;B;;7.00'],
          'amount',
        ),
        (
          'the same without a header',
          ['2026-12-01;A;-5.00', '2026-12-02;B;;7.00', '2026-12-03;C;-1.00'],
          'amount',
        ),
        (
          'the day of the purchase and the one of the booking',
          ['Day;Booked;Text;Amount', '2026-12-01;2026-12-03;A;-1.00'],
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
          'the amounts are written in a way that is not read',
          ['Date;Text;Value;Total', '2026-12-01;Shop;23 kr.;-123.00'],
          'amount',
        ),
        (
          'the amounts have a currency that nobody knows',
          ['Datum;Text;Betrag;Saldo', '2026-12-01;Shop;Fr. 23.-;-123.00'],
          'amount',
        ),
        (
          'the amounts have a currency that nobody knows and a fraction',
          ['Datum;Text;Betrag;Saldo', '2026-12-01;Shop;Fr. 23.50;-123.00'],
          'amount',
        ),
        (
          'the amounts have a dash and no minus',
          ['Date;Text;Value;Total', '2026-12-01;Shop;23.-;-123.00'],
          'amount',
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

    test('are those that the names of the columns say', () async {
      const signed = {'sign': 'minusIsExpense'};
      for (final (header, rows, fields) in [
        // The minus alone does not say which.
        (
          'Дата;Описание;Категория;Комиссия;Сумма',
          ['2026-12-01;Кафе;Еда;-0.50;-4.00'],
          {
            'date': 1,
            'description': [2],
            'amount': 5,
            ...signed,
          },
        ),
        (
          'Posted;Date;Type;Description;Number;AMOUNT, EUR',
          ['2026-12-03;2026-12-01;Card;Cafe;100200;-4.00'],
          {
            'date': 2,
            'description': [4],
            'amount': 6,
          },
        ),
        for (final texts in [
          ['REF123456', 'REF123457'],
          ['No 123456', 'No 123457'],
          ['MCC 5411', 'MCC 5812'],
          ['PL 12 3456', 'PL 12 3457'],
          ['TK 1234 Shop', 'BP 5521 Fuel'],
        ])
          for (final name in ['Amount', 'Value'])
            (
              'Date;Description;Reference;$name',
              [
                '2026-12-01;Shop;${texts.first};-23.60',
                '2026-12-02;Ann;${texts.last};100.00',
              ],
              {'amount': 4, ...signed},
            ),
        (
          'Date;Description;Amount;Exchange rate',
          ['2026-12-01;Shop;-23.60;4.30'],
          {'amount': 3, ...signed},
        ),
        // The balances say what the minus is.
        (
          'Type;Completed Date;Description;Amount;Fee;Currency;State;Balance',
          [
            'CARD;2026-12-01;A;-1.00;0.00;EUR;DONE;9.00',
            'TOPUP;2026-12-02;B;5.00;0.00;EUR;DONE;14.00',
          ],
          {'amount': 4, ...signed, 'currency': 6, 'balance': 8},
        ),
        (
          'Date;Details;Amount;Balance;Limit',
          ['2026-12-01;A;-1.00;9.00;500.00', '2026-12-02;B;-2.00;7.00;500.00'],
          {'amount': 3, ...signed, 'balance': 4, 'balanceLine': 'last'},
        ),
        (
          'Дата;Описание;Сумма комиссии;Сумма',
          ['2026-12-01;A;-0.50;-1.00'],
          {'amount': 4, ...signed},
        ),
        // Whether they are expenses is still a question.
        (
          'Дата;Описание;Сумма',
          ['2026-12-01;Кафе;4.00'],
          {'amount': 3, 'sign': null},
        ),
        (
          'Date;Details;Amount;Original',
          ['2026-12-01;1.00;-1.00', '2026-12-02;B;2.00;-2.00'],
          {'amount': 3, 'sign': null},
        ),
        (
          'Date;Details;Amount;Original',
          [
            '2026-12-01;A;1.00;-1.00',
            '2026-12-02;2.00;-2.00',
            '2026-12-03;C;3.00;-3.00',
          ],
          {'amount': 3, 'sign': null},
        ),
        (
          'Date;Details;Amount;Balance',
          ['2026-12-01;A;-1.00;11.00', '2026-12-02;B;2.00;9.00'],
          {'amount': 3, 'sign': null, 'balance': null},
        ),
        (
          'Дата;Описание;Дебет;Кредит;Остаток',
          ['2026-12-01;A;5.00;;95.00', '2026-12-02;B;;7.00;102.00'],
          {'expense': 3, 'income': 4, 'balance': 5, 'balanceLine': 'last'},
        ),
        (
          'Date;Details;Paid out;Paid in',
          ['2026-12-01;A;5.00;0.00', '2026-12-02;B;0.00;7.00'],
          {'expense': 3, 'income': 4, 'amount': null},
        ),
        (
          'Дата;Описание;Сумма списания;Сумма зачисления',
          ['2026-12-01;A;5.00;'],
          {'expense': 3, 'income': 4, 'amount': null},
        ),
      ]) {
        final trial = await _tryRows([header, ...rows]);

        for (final MapEntry(:key, :value) in fields.entries) {
          expect(trial.fields[key], value, reason: '$header: $key');
        }
      }
    });

    test('are left out when the names do not say it clearly', () async {
      for (final (header, rows, fields) in [
        (
          'Дата;Описание;Сумма;Сумма в валюте счёта',
          ['2026-12-01;A;4.00;-1.00'],
          ['amount'],
        ),
        (
          'Дата операции;Дата проводки;Описание;Сумма',
          ['2026-12-01;2026-12-01;A;-1.00'],
          ['date'],
        ),
        (
          'Когда;Дата проводки;Описание;Сумма',
          ['2026-12-01;2026-12-03;A;-1.00'],
          ['date'],
        ),
        (
          'Date;Details;Merchant;Amount',
          ['2026-12-01;1234;A;-1.00'],
          ['description'],
        ),
        (
          'Date;Text;Description;Amount',
          ['2026-12-01;A;12;-1.00'],
          ['description'],
        ),
        (
          'Date;Details;Amount;Debit;Credit',
          ['2026-12-01;A;-1.00;1.00;'],
          ['amount', 'expense', 'income'],
        ),
        ('Date;Details;Debit', ['2026-12-01;A;-1.00'], ['amount', 'expense']),
        // The name is above the balance.
        (
          'Дата;Описание;Операция;Сумма',
          ['2026-12-01;A;-5.00;-95.00', '2026-12-02;B;-7.00;-102.00'],
          ['amount'],
        ),
        (
          'Дата;Описание;Остаток;Сумма',
          [
            '2026-12-01;A;-5.00;-95.00',
            '2026-12-02;B;-7.00;x',
            '2026-12-03;C;-1.00;-103.00',
          ],
          ['amount', 'balance'],
        ),
        // The amounts have no signs, and a row has moved cells.
        (
          'Сумма;Операция;Описание;Дата',
          [
            '100.00;5.00;A;2026-12-01',
            '-7.00;107.00;B;2026-12-02',
            '-4.00;A;2026-12-03',
            '-5.00;1.00;B;2026-12-04',
          ],
          ['amount'],
        ),
        // The balance counts the fee too.
        (
          'Date;Details;Amount;Fee;Balance',
          ['2026-12-01;A;-1.00;0.00;9.00', '2026-12-02;B;-1.00;-0.50;7.50'],
          ['amount', 'balance'],
        ),
        // The view of the bank, not that of the user.
        (
          'Дата;Описание;Дебет;Кредит;Остаток',
          ['2026-12-01;A;5.00;;95.00', '2026-12-02;B;;7.00;88.00'],
          ['expense', 'income', 'balance'],
        ),
        (
          'Date;Details;Amount;Credit card',
          ['2026-12-01;A;-1.00;*1234'],
          ['amount'],
        ),
        (
          'Дата;Описание;Приход;Расход',
          ['2026-12-01;A;-1.00;'],
          ['expense', 'income'],
        ),
        (
          'Date;Details;Amount;Charged',
          ['2026-12-01;A;-4.00 PLN;-1.00'],
          ['amount'],
        ),
        (
          'Date;Details;Value;Fee amount',
          ['2026-12-01;A;1.00;-0.50'],
          ['amount'],
        ),
        // Which of the two was paid?
        (
          'Date;Details;Amount;Charged',
          ['2026-12-01;A;-25.00;-23.60'],
          ['amount'],
        ),
        (
          'Date;Details;Amount;Charged',
          ['2026-12-01;A;-25.00;23.60', '2026-12-02;B;-5.00;4.80'],
          ['amount'],
        ),
        // The kind says what is an expense, the minus is of a refund.
        (
          'Date;Details;Type;Amount',
          ['2026-12-01;A;Purchase;5.00', '2026-12-02;B;Refund;-7.00'],
          ['sign'],
        ),
        (
          'Дата;Описание;Вид операции;Списано',
          ['2026-12-01;A;Покупка;5.00', '2026-12-02;B;Возврат;-7.00'],
          ['sign'],
        ),
        // Nothing checks the name: the other amounts are not read.
        (
          'Дата;Описание;Операция;Сумма',
          ['2026-12-01;A;-948 kr.;29.80', '2026-12-02;B;-90 kr.;-60.20'],
          ['amount'],
        ),
        // The names are of other columns.
        (
          'Date;Amount;Balance',
          ['2026-12-01;-0.50;-1.00;9.00', '2026-12-02;0.00;-1.00;8.00'],
          ['amount'],
        ),
      ]) {
        final trial = await _tryRows([header, ...rows]);

        for (final field in fields) {
          expect(trial.fields, isNot(contains(field)), reason: header);
        }
      }
    });

    test('have no amount when several columns have a currency', () async {
      const file = [
        'Date;Details;Amount;Currency;Charged;Account currency',
        '2026-12-01;A;-4.00;PLN;-1.00;EUR',
        '2026-12-02;B;-9.00;EUR;-9.00;EUR',
      ];
      final trial = await _tryRows(file);

      expect(trial.hasCurrencies, isTrue);
      for (final field in ['amount', 'sign', 'currency']) {
        expect(trial.fields, isNot(contains(field)));
      }

      final chosen = await _tryRows(
        file,
        fields: {
          ...trial.fields,
          'amount': 5,
          'sign': 'minusIsExpense',
          'currency': 6,
        },
      );
      expect(_minors(chosen), [-100, -900]);
      expect((await _tryRows([_header, ..._rows])).hasCurrencies, isFalse);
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
      expect(ukrainian.fields, containsPair('expense', 3));
      expect(ukrainian.fields, containsPair('income', 4));
      expect(_minors(ukrainian), [-4500, 120050]);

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

  group('nothing of the user leaves the device:', () {
    for (final (name, rows, header) in [
      (
        'the name above the lines',
        [
          'Клиент;Иванов Иван Иванович;',
          '01.12.2026;Магазин;-100,50',
          '02.12.2026;Кафе;-20,00',
        ],
        null,
      ),
      (
        'a line that has no day yet',
        [
          'Дата;Сумма;Описание',
          'В обработке;-1 500,00 RUB;Перевод Петрову Петру',
          '01.12.2026;-100,50;Магазин',
        ],
        'Дата;Сумма;Описание',
      ),
      (
        'the name under the header',
        [
          'Дата;Описание;Сумма',
          'Клиент;Иванов Иван;',
          '01.12.2026;Магазин;-100,50',
        ],
        'Дата;Описание;Сумма',
      ),
      (
        'the card, the name and the balance',
        [
          'Карта *1234;Иванов И.И.;Остаток: 5 000,12 р.',
          '01.12.2026;Магазин;-100,50',
        ],
        null,
      ),
      (
        'the name beside the names of the columns',
        ['Дата;Описание;Сумма;Иванов Иван', '01.12.2026;Магазин;-100,50;'],
        null,
      ),
      (
        'the number beside the names of the columns',
        ['Дата;Описание;Сумма, карта 1234', '01.12.2026;Магазин;-100,50'],
        null,
      ),
    ]) {
      test(name, () async {
        final trial = await _tryRows(rows, currency: 'RUB');

        expect(trial.fields['header'], header);
        for (final sent in _sent(trial.fields)) {
          for (final text in ['Иван', 'Петров', '1234', '5 000', 'обработке']) {
            expect(sent, isNot(contains(text)));
          }
        }
      });
    }

    test('what is offered as a header has no amount and no day', () async {
      final trial = await _tryRows([
        'Клиент;Иванов Иван;',
        'Период;с 01.12.2026;',
        'Дата;Сумма;Описание',
        'В обработке;-100,00 RUB;Перевод',
        'В обработке;100 RUB;Перевод',
        '01.12.2026;-100,50;Магазин',
      ], currency: 'RUB');

      expect(trial.headers, ['Клиент;Иванов Иван;', 'Дата;Сумма;Описание']);
    });

    test('no cell of a random file', () {
      final random = Random(1);
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      var known = 0;

      for (var i = 0; i < 3000; i++) {
        String person() => one([
          'Иванов Иван',
          'Anna Smith',
          'PL6110901014',
          'Карта *1234',
          'ООО Ромашка',
          'Client: J. Doe',
        ]);
        final cells = <String>{};
        String own(String text) {
          cells.add(text);

          return text;
        }

        List<String> about() => [
          for (var n = 1 + random.nextInt(4); n > 0; n--)
            // Such a word can be beside a name, and it says nothing alone.
            random.nextInt(3) == 0
                ? one(['Счёт', 'Account', 'Остаток', ''])
                : own(person()),
        ];
        List<String> line(int day) => [
          one([own('2026-12-0$day'), own('В обработке')]),
          own(one(['Перевод Петрову', 'Shop 5', person()])),
          own('-${1 + random.nextInt(99)}.${10 + random.nextInt(89)}'),
        ];
        final header = one([
          ['Дата', 'Описание', 'Сумма'],
          ['Date', 'Details', 'Amount'],
          ['Дата', 'Описание', own('Сумма Иванова')],
          null,
        ]);
        final rows = [
          for (var n = random.nextInt(3); n > 0; n--) about(),
          ?header,
          for (var n = random.nextInt(2); n > 0; n--) about(),
          for (var day = 1; day < 5; day++) line(day),
          for (var n = random.nextInt(2); n > 0; n--) about(),
        ];
        final text = rows.map((row) => row.join(';')).join('\n');
        final task = StatementTrialTask(
          [PlainFile(null, utf8.encode(text))],
          fileName: 'december.csv',
          currency: currencies['EUR']!,
          today: LocalDate(2026, 12, 20),
        );
        final result =
            StatementTrialTask.perform(task.toJson(), task.files)!
                as Map<String, Object?>;
        final fields = result['fields']! as StatementFields;

        if (fields['header'] != null) known++;
        for (final sent in _sent(fields)) {
          for (final cell in cells) {
            expect(sent, isNot(contains(cell)), reason: text);
          }
        }
      }
      expect(known, greaterThan(300));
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

  test('reads an amount that ends with a dash', () async {
    final trial = await _tryRows([
      'Date;Text;Amount',
      '2026-12-01;Shop;-23.-',
      "2026-12-01;Shop;-1'200.–",
      '2026-12-01;Shop;-5.50',
    ]);

    expect(_minors(trial), [-2300, -120000, -550]);
  });

  test('says that a column looks like the balance', () async {
    final fields = {
      ...(await _tryRows([_header, ..._rows])).fields,
      'header': 'Date;Text;Amount;Total',
    };
    final without = {...fields}
      ..removeWhere((field, _) => field == 'balance' || field == 'balanceLine');
    Future<bool> says(StatementFields fields, String last) async =>
        (await _tryRows([
          '${fields['header']}',
          ..._rows.take(2),
          last,
        ], fields: fields)).hasBalance;

    expect(await says(without, _rows.last), isTrue);
    expect(await says({...without, 'header': _header}, 'x'), isTrue);
    expect(await says(fields, _rows.last), isFalse);
    expect(await says(without, '2026-12-02;Salary;10.00;5.00'), isFalse);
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

  test('a column of numbers with letters changes nothing about the amount', () {
    for (var seed = 0; seed < 500; seed++) {
      final random = Random(seed);
      T one<T>(List<T> of) => of[random.nextInt(of.length)];
      final header = one([
        ['Date', 'Details', 'Amount', 'Balance'],
        ['Дата', 'Описание', 'Сумма', 'Остаток'],
        ['Day', 'What', 'Value', 'Total'],
      ]);
      final last = one([3, 4]);
      final hasHeader = random.nextBool();
      final texts = one([
        (int i) => 'REF${random.nextInt(900000) + 100000}',
        (int i) => 'No ${random.nextInt(900000) + 100000}',
        (int i) => 'PL ${10 + i} ${1000 + random.nextInt(9000)}',
        (int i) => one(['TK 1234 Shop', 'BP 5521 Fuel', 'Tel 069 12']),
      ]);
      var balance = 100000;
      final rows = [
        if (hasHeader) header.take(last).toList(),
        for (var i = 1; i < 6; i++)
          [
            '2026-12-0$i',
            one(['Shop', 'Cafe']),
            ...[
              () {
                final minor = one([-1, -1, 1]) * (1 + random.nextInt(9999));
                balance += minor;

                return (minor / 100).toStringAsFixed(2);
              }(),
              (balance / 100).toStringAsFixed(2),
            ].take(last - 2),
          ],
      ];
      StatementFields guess(List<List<String>> rows) {
        final task = StatementTrialTask(
          [
            PlainFile(
              null,
              utf8.encode(rows.map((row) => row.join(';')).join('\n')),
            ),
          ],
          fileName: 'december.csv',
          currency: currencies['EUR']!,
          today: LocalDate(2026, 12, 20),
        );
        final result =
            StatementTrialTask.perform(task.toJson(), task.files)!
                as Map<String, Object?>;

        return result['fields']! as StatementFields;
      }

      final without = guess(rows);
      final with_ = guess([
        for (final (i, row) in rows.indexed)
          [
            ...row.take(2),
            if (i == 0 && hasHeader) 'Reference' else texts(i),
            ...row.skip(2),
          ],
      ]);
      for (final field in ['amount', 'balance']) {
        expect(with_[field], switch (without[field]) {
          null => null,
          final column => (column as int) + 1,
        }, reason: 'seed $seed\n$rows');
      }
      expect(with_['sign'], without['sign'], reason: 'seed $seed\n$rows');
    }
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

/// What leaves the device with the template: the command and the export. What the
/// file does not say is filled in.
List<String> _sent(StatementFields fields) {
  final template = Template.fromJson({
    'decimal': 'point',
    'dateFormat': 'yyyy-MM-dd',
    'date': 1,
    'description': [2],
    if (fields['header'] == null) 'fileName': 'december',
    if (fields['amount'] == null && fields['expense'] == null) 'amount': 3,
    if (fields['expense'] == null) 'sign': 'minusIsExpense',
    ...fields,
  }) as StatementTemplate;
  expect(TemplateValidator.validate(template), isEmpty);

  return [
    jsonEncode(
      CommandCodec.encode(
        SaveTemplate(
          CommandId.random(SecureRandomSource()),
          template: template,
        ),
      ),
    ),
    TemplateExport.toPortable(template),
  ];
}

/// By what is in the column, also names that say nothing.
const _names = {
  'Date': ['Date', 'Дата операции', 'Day'],
  'Booked': ['Booked', 'Дата проводки', 'Value date'],
  'Text': ['Text', 'Описание', 'Details'],
  'Kind': ['Kind', 'Тип', 'Description'],
  'Amount': ['Amount', 'Сумма', 'Value', 'Сумма в валюте счёта'],
  'Debit': ['Debit', 'Дебет', 'Out', 'Сумма списания'],
  'Credit': ['Credit', 'Кредит', 'In', 'Сумма зачисления'],
  'Fee': ['Fee', 'Комиссия', 'Сумма комиссии'],
  'Original': ['Original', 'Сумма операции', 'Amount in currency'],
  'Number': ['Number', 'Номер'],
  'Reference': ['Reference', 'Документ'],
  'Balance': ['Balance', 'Остаток', 'Total'],
  'Note': ['Note', 'Комментарий'],
};

/// Names of another column.
const _deceptive = {
  'Amount': ['Остаток', 'Операция'],
  'Balance': ['Сумма', 'Amount'],
  'Debit': ['Credit', 'Приход'],
  'Credit': ['Debit', 'Расход'],
  'Booked': ['Date'],
  'Number': ['Description'],
};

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
  // How the bank writes 23 without a fraction.
  final writing = isRare() ? one(['.-', '.–', ' kr.']) : null;
  String amountText(int minor) => writing == null
      ? money(minor)
      : '${minor < 0 ? '-' : ''}${minor.abs() ~/ 100}$writing';
  final count = 1 + random.nextInt(8);
  final kinds = [
    'Date',
    'Text',
    if (isRare()) 'Booked',
    if (isRare()) 'Kind',
    ...isRare() ? ['Debit', 'Credit'] : ['Amount'],
    if (isRare()) 'Fee',
    if (isRare()) 'Original',
    if (isRare()) 'Number',
    if (isRare()) 'Reference',
    if (random.nextBool()) 'Balance',
    if (isRare()) 'Note',
  ];
  if (random.nextBool()) kinds.shuffle(random);
  // Without a balance nothing shows it.
  final isDeceptive = isRare() && count > 3 && kinds.contains('Balance');
  final names = [
    for (final kind in kinds)
      one(
        isDeceptive && _deceptive.containsKey(kind)
            ? _deceptive[kind]!
            : _names[kind]!,
      ),
  ];
  final hasHeader = random.nextInt(3) > 0;
  // Two separators at the end of a row without names are not read: a cell can
  // have moved.
  final end = !hasHeader && const {'Note', 'Fee', 'Credit'}.contains(kinds.last)
      ? ''
      : one(['', separator]);
  final broken = random.nextBool() ? random.nextInt(count) : null;
  final rows = <String>[];
  final expected = <int, (String, int)>{};
  var balance = minor() * 10;

  for (var i = 0; i < count; i++) {
    final value =
        one([-1, -1, 1]) *
        (writing == null ? minor() : 100 * (1 + random.nextInt(999)));
    balance += value;
    final day = '2026-12-${'${1 + i}'.padLeft(2, '0')}';
    final cells = [
      for (final kind in kinds)
        switch (kind) {
          'Date' => day,
          'Booked' =>
            '2026-12-${'${1 + i + random.nextInt(3)}'.padLeft(2, '0')}',
          'Text' => one(['Shop $i', 'Rent', '4070$i', 'Cafe 12.50']),
          'Kind' => one(['Card', 'Transfer']),
          'Amount' => amountText(hasSigns ? value : value.abs()),
          'Debit' => value > 0 ? '' : amountText(hasSigns ? value : -value),
          'Credit' => value > 0 ? amountText(value) : '',
          'Fee' => one(['0.00', '-0.50', '']),
          'Original' => one([money(value), '${money(value)} PLN', '-4.00 PLN']),
          'Number' => '${100000 + i}',
          'Reference' => one(['REF12340$i', 'No 1234$i', 'TK 1234 Shop']),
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
