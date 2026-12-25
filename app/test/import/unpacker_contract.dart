import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/container_unpacker.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/import/signed_file.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';

import 'reader_contract.dart';

Matcher throwsUnreadable(UnreadableReason reason) => throwsA(
  isA<Unreadable>()
      .having((e) => e.reason, 'reason', reason)
      // Nothing of the file is in it.
      .having((e) => '$e', 'text', 'Unreadable(${reason.name})'),
);

/// The same for every [ParseRunner].
void testUnpacker(
  ParseRunner Function() create,
  FutureOr<Uint8List> Function(String name) read,
) {
  Future<Unpacked> unpack(Uint8List bytes, [String? password]) =>
      ContainerUnpacker(create()).unpack(bytes, password: password);

  void expectTable(UnpackedFile file, {int pages = 1}) {
    expect((file as PdfFile).pages, hasLength(pages));
    expect(
      file.pages.first.runs.map((run) => run.text),
      table.map((r) => r.$1),
    );
  }

  test('S-17a a PDF gives its text', () async {
    final unpacked = await unpack(await read('plain.pdf'));

    expect(unpacked.files.single.name, isNull);
    expectTable(unpacked.files.single, pages: 3);
    final [first, second, turned] = (unpacked.files.single as PdfFile).pages;
    expect(first.runs[1].left, closeTo(150, 1.5));
    expect(first.runs[1].top, closeTo(55, 1.5));
    expect(second.runs.single.text, 'Остаток');
    expect((turned.width, turned.height), (842, 595));
    expect(unpacked.signature.state, SignatureState.none);
  });

  test('S-17a a table is given as it is', () async {
    for (final text in [csv, '', '0;1;2', '0\u0082%PD']) {
      final unpacked = await unpack(utf8.encode(text));

      expect(utf8.decode((unpacked.files.single as PlainFile).bytes), text);
      expect(unpacked.signature.state, SignatureState.none);
    }
  });

  test('S-17b a wrong password is told from a broken file, the right one opens '
      'also what is attached', () async {
    final bytes = await read('password_aes256.pdf');

    for (final password in [null, '', 'пароль-2']) {
      await expectLater(
        unpack(bytes, password),
        throwsA(
          isA<WrongPassword>().having((e) => '$e', 'text', 'WrongPassword'),
        ),
        reason: password,
      );
    }

    final [outer, statement, lines] = (await unpack(bytes, 'пароль-1')).files;
    expect((outer as PdfFile).pages.single.runs, isEmpty);
    expect(statement.name, 'statement.pdf');
    expectTable(statement);
    expect(lines.name, 'lines.csv');
    expect(utf8.decode((lines as PlainFile).bytes), csv);

    final old = await unpack(await read('password_rc4.pdf'), 'secret-1');
    expectTable(old.files.single, pages: 3);
  });

  test('S-17c a signed file is unpacked, whatever the signature is', () async {
    for (final (name, state, reason) in [
      ('rsa.p7s', SignatureState.valid, null),
      ('rsa_stream.p7s', SignatureState.valid, null),
      ('rsa_no_attributes.p7s', SignatureState.valid, null),
      ('ec_key_id.p7s', SignatureState.valid, null),
      ('two_signers.p7s', SignatureState.valid, null),
      (
        'no_certificate.p7s',
        SignatureState.unverified,
        UnverifiedReason.noCertificate,
      ),
      ('sha1.p7s', SignatureState.unverified, UnverifiedReason.weakAlgorithm),
      (
        'ed25519.p7s',
        SignatureState.unverified,
        UnverifiedReason.unknownAlgorithm,
      ),
    ]) {
      final unpacked = await unpack(await read(name));

      expect(unpacked.signature.state, state, reason: name);
      expect(unpacked.signature.reason, reason, reason: name);
      expectTable(unpacked.files.single, pages: 3);
    }
    await expectLater(
      unpack(await read('detached.p7s')),
      throwsUnreadable(UnreadableReason.noContent),
    );
  });

  test('S-17c a changed file has an invalid signature', () async {
    for (final name in [
      'rsa.p7s',
      'rsa_stream.p7s',
      'rsa_no_attributes.p7s',
      'ec_key_id.p7s',
      'two_signers.p7s',
    ]) {
      // In a comment of the PDF: the file itself still opens.
      final changed = Uint8List.fromList(await read(name));
      final comment = latin1.decode(changed).indexOf('%âãÏÓ') + 1;
      changed[comment] ^= 1;

      final unpacked = await unpack(changed);
      expect(unpacked.signature.state, SignatureState.invalid, reason: name);
      expectTable(unpacked.files.single, pages: 3);

      // The last byte of the signature itself.
      if (name == 'rsa_stream.p7s') continue;

      final signature = Uint8List.fromList(await read(name));
      signature[signature.length - 1] ^= 1;
      expect(
        (await unpack(signature)).signature.state,
        SignatureState.invalid,
        reason: name,
      );
    }
  });

  test('a signature of an attachment is not that of the statement', () async {
    final unpacked = await unpack(await read('signed_attachment.pdf'));

    expect(unpacked.signature.state, SignatureState.none);
    expectTable(unpacked.files.first);
    expect((unpacked.files.last as PlainFile).name, 'other.p7s');
  });

  test(
    'S-17k a file that takes too long is given up, the next one opens',
    () async {
      await expectLater(
        ContainerUnpacker(
          create(),
          timeout: const Duration(milliseconds: 200),
        ).unpack(await read('slow.pdf')),
        throwsUnreadable(UnreadableReason.timeout),
      );
      expectTable((await unpack(await read('attachments.pdf'))).files.first);
    },
  );

  test('S-17l test_decompression_cap', () async {
    await expectLater(
      unpack(await read('bomb.pdf')),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    await expectLater(
      unpack(await read('many.pdf')),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    // Two million and one characters.
    await expectLater(
      unpack(await read('long.pdf')),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    // Files one in another.
    await expectLater(
      unpack(await read('nested.pdf')),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    await expectLater(
      unpack(Uint8List(20000001)),
      throwsUnreadable(UnreadableReason.tooLarge),
    );
    expect((await unpack(Uint8List(20000000))).files, hasLength(1));
  });

  test('a cut file is damaged, not a crash, and the next one opens', () async {
    for (final name in ['rsa.p7s', 'rsa_stream.p7s', 'ec_key_id.p7s']) {
      final whole = await read(name);

      for (final length in [24, 60, whole.length ~/ 2, whole.length - 1]) {
        await expectLater(
          unpack(Uint8List.sublistView(whole, 0, length)),
          throwsUnreadable(UnreadableReason.damaged),
          reason: '$name $length',
        );
      }
    }
    await expectLater(
      unpack(utf8.encode('%PDF-1.7\nsecret')),
      throwsUnreadable(UnreadableReason.damaged),
    );
    expectTable((await unpack(await read('attachments.pdf'))).files.first);
  });
}
