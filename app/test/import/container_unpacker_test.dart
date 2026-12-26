@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/container_unpacker.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/import/unpack_task.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/testing.dart';

import 'unpacker_contract.dart';

Uint8List _read(String name) =>
    File('test/fixtures/statements/$name').readAsBytesSync();

class _FailingRunner implements ParseRunner {
  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) => throw const ParseFailed();
}

void main() {
  testUnpacker(IsolateParseRunner.new, _read);

  test('while pdfium cannot be stopped, the next PDF does not hang', () async {
    Future<Unpacked> unpack(String name, Duration timeout) => ContainerUnpacker(
      const IsolateParseRunner(),
      timeout: timeout,
    ).unpack(_read(name));

    const moment = Duration(milliseconds: 200);
    await expectLater(
      unpack('slow.pdf', moment),
      throwsUnreadable(UnreadableReason.timeout),
    );
    // Its own time is over while it waits.
    final watch = Stopwatch()..start();
    await expectLater(
      unpack('plain.pdf', moment),
      throwsUnreadable(UnreadableReason.timeout),
    );
    expect(watch.elapsed, lessThan(const Duration(seconds: 1)));

    // A table does not need pdfium.
    final table = await const ContainerUnpacker(IsolateParseRunner())
        .unpack(utf8.encode('a;b'));
    expect(table.files, hasLength(1));

    const usual = ContainerUnpacker.unpackTimeout;
    expect((await unpack('plain.pdf', usual)).files, hasLength(1));
  });

  test('a reader that does not start does not blame the file', () {
    expect(
      ContainerUnpacker(_FailingRunner()).unpack(_read('plain.pdf')),
      throwsUnreadable(UnreadableReason.failed),
    );
  });

  test('test_decompression_cap: of all the files together', () async {
    final outer = utf8.encode('%PDF-outer');
    final inner = utf8.encode('%PDF-inner');
    Future<Unpacked> unpack({int size = 1, String text = ''}) {
      PdfDoc doc(List<PdfAttachment> attachments) => PdfDoc(
        pages: [
          PdfPage(width: 1, height: 1, runs: [PdfTextRun(text, 0, 0, 1, 1)]),
        ],
        attachments: attachments,
      );

      return unpackStatement(
        outer,
        FakePdfReader([
          (
            bytes: outer,
            password: null,
            doc: doc([
              PdfAttachment('a', Uint8List(size)),
              PdfAttachment('inner.pdf', inner),
            ]),
          ),
          (
            bytes: inner,
            password: null,
            doc: doc([PdfAttachment('b', Uint8List(size))]),
          ),
        ]),
      );
    }

    expect((await unpack(size: 1000, text: 'text')).files, hasLength(4));
    await expectLater(
      unpack(size: 60 * 1024 * 1024),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    // The text of both files.
    expect((await unpack(text: 'a' * 1000000)).files, hasLength(4));
    await expectLater(
      unpack(text: 'a' * 1000001),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
  });
}
