@Tags(['harness'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/statement_import.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/capture_harness.dart';

const _table = <String, Object?>{
  'kind': 'statement',
  'fileType': 'csv',
  'header': 'Date;Text;Amount',
  'encoding': 'utf8',
  'separator': 'semicolon',
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
  'balanceAfter': 'Closing balance',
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

/// Everything but the two lines and the balance stays on the device.
const _text = '''
Holder-mark;PL00-mark
Date;Text;Amount
2026-12-01;Grocery store;-23.60
2026-12-02;Unread-mark;none
2026-12-02;Pharmacy;-12.95
Closing balance 2026-12-03;;963.45
Footer-mark;;
''';

void main() {
  late CaptureHarness phone;
  late StatementImport import;

  setUp(() async {
    phone = await CaptureHarness.start();
    import = StatementImport(phone.session, phone.parser);
    for (final template in [_table, _page]) {
      await phone.session.data.submit(
        SaveTemplate(
          phone.session.data.newCommandId(),
          template: Template.fromJson(template),
        ),
      );
    }
    phone.client.sent.clear();
  });

  Future<StatementPreview> preview(
    String name,
    List<int> bytes, {
    String? password,
  }) async {
    final files = FakeFileAccess()..next = (name: name, bytes: bytes);
    await import.preview(
      (await files.pick(['csv', 'pdf']))!,
      accountId: await phone.card,
      password: password,
    );

    return import.state.value as StatementPreview;
  }

  /// The requests of an import: the preview and the command.
  List<Map<String, Object?>> payloads() => [
    for (final request in phone.client.sent)
      if (request.url.path == '/v1/import/preview')
        jsonDecode(request.body) as Map<String, Object?>,
    for (final command in phone.client.commands)
      command['payload']! as Map<String, Object?>,
  ];

  test('S-17g only the lines, the balance and the details of the import reach '
      'the server', () async {
    final shown = await preview('december.csv', utf8.encode(_text));
    expect(shown.statement.unparsed.map((line) => line.lineNo), [4, 7]);
    expect(shown.result!.lines.map((line) => line.status), [
      ImportLineStatus.added,
      ImportLineStatus.added,
    ]);
    await import.confirm(shown);

    final sent = payloads();
    expect(sent, hasLength(2));
    expect(sent.last, sent.first);
    expect(sent.first.keys.toSet(), {
      'accountId',
      'fileName',
      'fileHash',
      'period',
      'lines',
      'balance',
      'templateId',
      'signatureInvalidAccepted',
    });
    expect(sent.first['lines'], [
      for (final (number, day, text, minor) in [
        (3, '2026-12-01', 'Grocery store', -2360),
        (5, '2026-12-02', 'Pharmacy', -1295),
      ])
        {
          'lineNo': number,
          'amount': {'minor': minor, 'currency': 'EUR'},
          'occurredOn': day,
          'merchant': text,
          'statementLine': text,
        },
    ]);
    expect(sent.first['balance'], {
      'amount': {'minor': 96345, 'currency': 'EUR'},
      'date': '2026-12-03',
    });

    final everything = phone.client.sent.join('\n');
    expect(everything, isNot(contains('mark')));
    expect(everything, isNot(contains(base64Encode(utf8.encode(_text)))));

    // And this is all that it has of the file.
    final [row] = await phone.serverRows('imports');
    expect(row['file_name'], 'december.csv');
    expect(jsonEncode(row), isNot(contains('mark')));
    expect(await phone.serverRows('transactions'), hasLength(2));
  });

  test('S-17g a password does not leave the device', () async {
    final shown = await preview(
      'december.pdf',
      File('test/fixtures/statements/password_aes256.pdf').readAsBytesSync(),
      password: 'пароль-1',
    );
    await import.confirm(shown);

    expect(await phone.serverRows('transactions'), hasLength(2));
    final everything = phone.client.sent.join('\n');
    expect(everything, contains('/v1/import/preview'));
    expect(everything, isNot(contains('пароль')));
    expect(everything, isNot(contains('%PDF')));
    for (final file in phone.storage.databases) {
      expect(
        latin1.decode(file.readAsBytesSync()),
        isNot(contains(latin1.decode(utf8.encode('пароль')))),
        reason: file.path,
      );
    }
  });

  test('after a lost answer the same import is sent again, once is all that '
      'is recorded', () async {
    final shown = await preview('december.csv', utf8.encode(_text));
    var isLost = false;
    phone.client.losesAnswer = (request) =>
        !isLost && (isLost = request.url.path == '/v1/commands');
    await expectLater(
      import.confirm(shown),
      throwsA(
        isA<DomainError>().having(
          (error) => error.code,
          'code',
          DomainErrorCode.serverUnavailable,
        ),
      ),
    );
    expect(await phone.serverRows('transactions'), hasLength(2));

    await import.confirm(shown);

    expect(import.state.value, isA<StatementImported>());
    final [first, second] = phone.client.commands;
    expect(second, first);
    expect(await phone.serverRows('transactions'), hasLength(2));
    expect(await phone.serverRows('imports'), hasLength(1));

    // Chosen anew, the file is known.
    final again = await preview('december.csv', utf8.encode(_text));
    expect(again.result!.alreadyImportedAt, isNotNull);
    expect(again.canImport, isFalse);
  });

  test('two lines with one number of the bank are both recorded', () async {
    await phone.session.data.submit(
      SaveTemplate(
        phone.session.data.newCommandId(),
        template: Template.fromJson({
          ..._table,
          'header': 'Date;Text;Amount;Number',
          'bankId': 4,
        }),
      ),
    );

    final shown = await preview(
      'december.csv',
      utf8.encode('''
Date;Text;Amount;Number
2026-12-01;Grocery store;-23.60;77
2026-12-01;Fee;-1.00;77
'''),
    );
    expect(shown.result!.lines.map((line) => line.status), [
      ImportLineStatus.added,
      ImportLineStatus.added,
    ]);
    await import.confirm(shown);

    final rows = await phone.serverRows('transactions');
    expect(rows.map((row) => row['amount']), unorderedEquals([-2360, -100]));
  });

  test('while another device checks a statement the server is busy, then the '
      'same file goes on', () async {
    final accountId = await phone.card;
    final templates = await phone.session.data.statementTemplates.firstWhere(
      (templates) => templates.isNotEmpty,
    );
    final day = LocalDate(2026, 12, 1);
    final long = ImportRequest(
      accountId: accountId,
      fileName: 'long.csv',
      fileHash: 'a' * 64,
      period: (from: day, to: day),
      templateId: templates.first.id,
      lines: [
        for (var i = 1; i <= 10000; i++)
          ImportLine(
            lineNo: i,
            amount: Money(-i, eur),
            occurredOn: day,
            statementLine: 'Shop $i',
          ),
      ],
    );
    var isDone = false;
    final checked = () async {
      while (true) {
        try {
          return await phone.other.previewImport(long);
        } on DomainError catch (error) {
          // The phone was first.
          if (error.code != DomainErrorCode.loginBusy) rethrow;
        }
      }
    }().whenComplete(() => isDone = true);

    DomainErrorCode? refusal;
    while (refusal == null && !isDone) {
      try {
        await preview('december.csv', utf8.encode(_text));
      } on DomainError catch (error) {
        refusal = error.code;
      }
    }
    expect(refusal, DomainErrorCode.loginBusy);
    final kept = import.state.value as StatementPreview;
    expect(kept.result, isNull);

    await checked;
    await import.check(kept);
    await import.confirm(import.state.value as StatementPreview);

    expect(await phone.serverRows('transactions'), hasLength(2));
  });
}
