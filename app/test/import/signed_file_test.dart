@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/import/der.dart';
import 'package:vektor_app/src/import/pdf_reader.dart';
import 'package:vektor_app/src/import/signed_file.dart';

Uint8List _read(String name) =>
    File('test/fixtures/statements/$name').readAsBytesSync();

Uint8List _bytes(String hex) => Uint8List.fromList([
  for (var i = 0; i < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
]);

final _throwsDamaged = throwsA(
  isA<Unreadable>().having((e) => e.reason, 'reason', UnreadableReason.damaged),
);

/// `1.2.840.113549.1.7.2` with its tag and length.
const _signedData = '06092a864886f70d010702';

void main() {
  test('T-T3 a valid signature means that the content is the signed one', () {
    // An elliptic curve takes much longer.
    for (final (name, step) in [('rsa.p7s', 3), ('ec_key_id.p7s', 61)]) {
      final original = _read(name);
      final content = hexOf(SignedFile.read(original)!.content);
      var refused = 0;

      for (var i = 0; i < original.length; i += step) {
        final changed = Uint8List.fromList(original)..[i] ^= 0x01;

        try {
          final file = SignedFile.read(changed);
          if (file == null || file.signature.state != SignatureState.valid) {
            refused++;
          } else {
            expect(hexOf(file.content), content, reason: '$name $i');
          }
        } on Unreadable {
          refused++;
        }
      }

      expect(refused, greaterThan(original.length ~/ step ~/ 2), reason: name);
    }
  });

  test('T-T3 the signature is also about the kind of the content', () {
    for (final name in ['rsa.p7s', 'rsa_no_attributes.p7s']) {
      final bytes = Uint8List.fromList(_read(name));
      final kind = latin1.decode(bytes).indexOf('*\x86H\x86÷\r\x01\x07\x01');
      bytes[kind + 8] = 5;

      expect(
        SignedFile.read(bytes)!.signature.state,
        SignatureState.invalid,
        reason: name,
      );
    }
  });

  test('a key that cannot be one is not an error', () {
    final bytes = Uint8List.fromList(_read('ec_key_id.p7s'));
    // The bits of the point: no unused ones, not compressed.
    final point = hexOf(bytes).indexOf('03620004') ~/ 2;
    bytes[point + 3] = 5;

    expect(SignedFile.read(bytes)!.signature.state, SignatureState.invalid);
  });

  test('hostile lengths and depths are damaged', () {
    for (final hex in [
      // Longer than any number, below zero as one of 64 bits.
      '30888000000000000000$_signedData',
      '3084ffffffff$_signedData',
      '3080${_signedData}a080',
      '3080${_signedData}a080${'3080' * 100000}',
    ]) {
      expect(() => SignedFile.read(_bytes(hex)), _throwsDamaged);
    }
  });

  test('a table that begins like a container is not one', () {
    for (final text in ['0', '01.12.2026;5', '0\u0080\u0006', '']) {
      expect(SignedFile.read(latin1.encode(text)), isNull);
    }
  });
}
