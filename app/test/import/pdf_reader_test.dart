@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/import/pdfium.dart';
import 'package:vektor_app/src/import/pdfium_reader.dart';
import 'package:vektor_app/testing.dart';

import 'reader_contract.dart';

Uint8List _read(String name) =>
    File('test/fixtures/statements/$name').readAsBytesSync();

/// One page and one attachment, as pdfium could answer for a hostile file.
class _StubPdfium implements Pdfium {
  _StubPdfium({
    this.document = 1,
    this.attachmentSize = 1,
    this.width = 100,
    this.codes = const [],
    this.pages = 1,
  });

  final int document;
  final int attachmentSize;
  final double width;
  final List<int> codes;
  final int pages;

  /// How many characters were asked for.
  int read = 0;

  final blocks = <int, Uint8List>{};
  final opened = <String>{};
  Uint8List? passwordAfter;
  int biggest = 0;
  int _next = 1;
  int _password = 0;

  @override
  int allocate(int length) {
    biggest = length > biggest ? length : biggest;
    blocks[_next] = Uint8List(length);

    return _next++;
  }

  @override
  void free(int address) {
    final block = blocks.remove(address);
    if (address == _password) passwordAfter = block;
  }

  @override
  Uint8List memory(int address, int length) => blocks[address]!;

  @override
  int loadDocument(int data, int length, int password) {
    _password = password;
    if (document != 0) opened.add('document');

    return document;
  }

  @override
  void closeDocument(int document) => opened.remove('document');

  @override
  int lastError() => 4;

  @override
  int pageCount(int document) => pages;

  @override
  int loadPage(int document, int index) {
    opened.add('page');

    return 1;
  }

  @override
  void closePage(int page) => opened.remove('page');

  @override
  (double, double) pageSize(int page) => (width, 100);

  @override
  (int, int) toDevice(int page, int width, int height, double x, double y) =>
      (0, 0);

  @override
  int loadText(int page) {
    opened.add('text');

    return 1;
  }

  @override
  void closeText(int text) => opened.remove('text');

  @override
  int charCount(int text) => codes.length;

  @override
  int charCode(int text, int index) {
    read++;

    return codes[index];
  }

  @override
  bool isGenerated(int text, int index) => false;

  @override
  (double, double, double, double)? charBox(int text, int index) => null;

  @override
  int attachmentCount(int document) => 1;

  @override
  int attachment(int document, int index) => 1;

  @override
  int attachmentName(int attachment, int buffer, int length) => 2;

  @override
  int? attachmentFile(int attachment, int buffer, int length) => attachmentSize;
}

Future<void> main() async {
  final pdfium = await loadPdfium();
  final reader = PdfiumReader(pdfium, maxOutput: 1000000, maxCharacters: 1000);

  group('PdfiumReader', () {
    testReader(reader, _read);

    test('the letters of a font with its own table, a turned page', () async {
      final doc = await reader.open(_read('plain.pdf'));
      final [_, second, turned] = doc.pages;

      expect(second.runs.single.text, 'Остаток');
      expect((turned.width, turned.height), (842, 595));
      expect(turned.runs.map((run) => run.text), table.map((row) => row.$1));
      // The table goes down the page as it is shown.
      expect(turned.runs[1].top, closeTo(150, 1.5));
      expect(turned.runs[1].left, closeTo(842 - 64, 1.5));
    });

    test('the attachments and the text have a limit each', () async {
      final bytes = _read('attachments.pdf');
      PdfiumReader limited(int output, int characters) =>
          PdfiumReader(pdfium, maxOutput: output, maxCharacters: characters);

      // More than the letters: pdfium also counts the spaces that it adds.
      expect((await limited(csv.length, 100).open(bytes)).pages, hasLength(1));
      for (final reader in [
        limited(csv.length - 1, 100),
        limited(csv.length, table.fold(-1, (sum, row) => sum + row.$1.length)),
      ]) {
        await expectLater(
          reader.open(bytes),
          throwsA(
            isA<Unreadable>().having(
              (e) => e.reason,
              'reason',
              UnreadableReason.tooLarge,
            ),
          ),
        );
      }
    });
  });

  test(
    'the characters of all the pages are counted before they are read',
    () async {
      final stub = _StubPdfium(codes: List.filled(3, 0x41), pages: 2);
      Future<PdfDoc> open(int limit) => PdfiumReader(
        stub,
        maxOutput: 100,
        maxCharacters: limit,
      ).open(utf8.encode('%PDF-'));

      expect((await open(6)).pages, hasLength(2));
      stub.read = 0;
      await expectLater(open(5), throwsA(isA<Unreadable>()));
      expect(stub.read, 3);
      expect(stub.opened, isEmpty);
    },
  );

  test(
    'test_pdf_password_is_wiped: nothing stays in the memory of pdfium',
    () async {
      for (final (document, password) in [(1, 'secret'), (0, 'secret')]) {
        final stub = _StubPdfium(document: document);
        final opened = PdfiumReader(
          stub,
          maxOutput: 100,
          maxCharacters: 100,
        ).open(utf8.encode('%PDF-'), password: password);

        if (document == 0) {
          await expectLater(opened, throwsA(isA<WrongPassword>()));
        } else {
          await opened;
        }
        expect(stub.passwordAfter, everyElement(0));
        expect(stub.passwordAfter, hasLength(password.length + 1));
        expect(stub.blocks, isEmpty);
        expect(stub.opened, isEmpty);
      }
    },
  );

  test('a file that is too big is closed, and is not copied first', () async {
    final stub = _StubPdfium(attachmentSize: 1 << 40);

    await expectLater(
      PdfiumReader(
        stub,
        maxOutput: 100,
        maxCharacters: 100,
      ).open(utf8.encode('%PDF-')),
      throwsA(isA<Unreadable>()),
    );
    expect(stub.biggest, lessThan(100));
    expect(stub.blocks, isEmpty);
    expect(stub.opened, isEmpty);
  });

  test('a page without an end is damaged', () async {
    for (final size in [15000.0, double.infinity, double.nan]) {
      final stub = _StubPdfium(width: size);

      await expectLater(
        PdfiumReader(
          stub,
          maxOutput: 100,
          maxCharacters: 100,
        ).open(utf8.encode('%PDF-')),
        throwsA(
          isA<Unreadable>().having(
            (e) => e.reason,
            'reason',
            UnreadableReason.damaged,
          ),
        ),
      );
      expect(stub.opened, isEmpty);
    }
  });

  test('what is not a character is left out', () async {
    final doc = await PdfiumReader(
      _StubPdfium(codes: [0x41, 0, 0xFFFFFFFF, 0x1F600, 10, 0x42]),
      maxOutput: 100,
      maxCharacters: 100,
    ).open(utf8.encode('%PDF-'));

    expect(doc.pages.single.runs.map((run) => run.text), ['A😀', 'B']);
  });

  group('FakePdfReader', () {
    PdfDoc doc(int pages, [List<PdfAttachment> attachments = const []]) =>
        PdfDoc(
          pages: List.filled(
            pages,
            PdfPage(
              width: 595,
              height: 842,
              runs: [
                for (final (text, left, top) in table)
                  PdfTextRun(text, left + 0.0, top + 0.0, left + 50, top + 8),
              ],
            ),
          ),
          attachments: attachments,
        );

    testReader(
      FakePdfReader([
        (bytes: _read('plain.pdf'), password: null, doc: doc(3)),
        (bytes: _read('password_rc4.pdf'), password: 'secret-1', doc: doc(3)),
        (
          bytes: _read('attachments.pdf'),
          password: null,
          doc: doc(1, [PdfAttachment('lines.csv', utf8.encode(csv))]),
        ),
      ]),
      _read,
    );
  });
}
