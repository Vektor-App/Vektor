import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';

const csv = 'Date;Amount;Text\n2026-12-01;-23.60;Grocery store\n';

/// The table of the made-up statements: the texts and where they begin.
const table = [
  ('2026-12-01', 50, 55),
  ('Grocery store', 150, 55),
  ('-23.60', 400, 55),
  ('2026-12-02', 50, 75),
  ('1 500.00', 401, 75),
];

/// The same for every [PdfReader].
void testReader(PdfReader reader, Uint8List Function(String name) read) {
  test('gives the text, where it is, and the attachments', () async {
    final doc = await reader.open(read('attachments.pdf'));

    expect(
      doc.pages.single.runs.map((run) => run.text),
      table.map((row) => row.$1),
    );
    expect(doc.pages.single.width, 595);
    expect(doc.pages.single.height, 842);
    for (final (i, run) in doc.pages.single.runs.indexed) {
      expect(run.left, closeTo(table[i].$2, 1.5), reason: run.text);
      expect(run.top, closeTo(table[i].$3, 1.5), reason: run.text);
      expect(run.right, greaterThan(run.left), reason: run.text);
      expect(run.bottom, closeTo(run.top + 8, 2), reason: run.text);
    }
    expect(doc.attachments.single.name, 'lines.csv');
    expect(utf8.decode(doc.attachments.single.bytes), csv);
  });

  test('a password is needed, and has to be the right one', () async {
    final bytes = read('password_rc4.pdf');

    for (final password in [null, '', 'secret-2', 'SECRET-1']) {
      await expectLater(
        reader.open(bytes, password: password),
        throwsA(
          isA<WrongPassword>().having((e) => '$e', 'text', 'WrongPassword'),
        ),
        reason: password,
      );
    }
    final doc = await reader.open(bytes, password: 'secret-1');
    expect(doc.pages, hasLength(3));
  });

  test('a password that is not needed does not matter', () async {
    final doc = await reader.open(read('plain.pdf'), password: 'secret-1');

    expect(doc.pages, hasLength(3));
    expect(doc.attachments, isEmpty);
  });

  test('what is not a PDF is damaged', () async {
    for (final bytes in [
      Uint8List(0),
      utf8.encode(csv),
      utf8.encode('%PDF-1.7\nnothing'),
      Uint8List.sublistView(read('password_rc4.pdf'), 0, 300),
    ]) {
      await expectLater(
        reader.open(bytes),
        throwsA(
          isA<Unreadable>().having((e) => '$e', 'text', 'Unreadable(damaged)'),
        ),
      );
    }
  });
}
