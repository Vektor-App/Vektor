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

Uint8List _der(int tag, List<List<int>> parts) {
  final content = parts.expand((part) => part).toList();
  final length = content.length.toRadixString(16).padLeft(8, '0');

  return Uint8List.fromList([tag, 0x84, ..._bytes(length), ...content]);
}

/// The [signer] of `rsa.p7s` with [content] of its kind, in a new container.
Uint8List _container(Der file, Uint8List content, List<List<int>> signer) {
  final data = file.child(1, DerTag.context(0)).child(0, DerTag.sequence);
  final [version, digests, info, certificates, _] = data.children;

  return _der(DerTag.sequence, [
    file.children.first.whole,
    _der(DerTag.context(0), [
      _der(DerTag.sequence, [
        version.whole,
        digests.whole,
        _der(DerTag.sequence, [
          info.children.first.whole,
          _der(DerTag.context(0), [
            _der(DerTag.octets, [content]),
          ]),
        ]),
        certificates.whole,
        _der(DerTag.set, [_der(DerTag.sequence, signer)]),
      ]),
    ]),
  ]);
}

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

  test('T-T3 the signed attributes are not a file of their own', () {
    final file = Der.parse(_read('rsa.p7s'));
    final data = file.child(1, DerTag.context(0)).child(0, DerTag.sequence);
    final signer = data.children.last.children.single.children;
    final [version, id, digest, attributes, algorithm, signature] = signer;
    final content = data
        .child(2, DerTag.sequence)
        .child(1, DerTag.context(0))
        .children
        .single
        .octets;

    // Taken apart and put together again, it is valid.
    expect(
      SignedFile.read(
        _container(file, content, signer.map((part) => part.whole).toList()),
      )!.signature.state,
      SignatureState.valid,
    );
    // The signature is of the attributes. Without them they could be shown as
    // the signed file (RFC 5652, 11).
    expect(
      SignedFile.read(
        _container(
          file,
          Uint8List.fromList([DerTag.set, ...attributes.whole.skip(1)]),
          [
            for (final part in [version, id, digest, algorithm, signature])
              part.whole,
          ],
        ),
      )!.signature.state,
      SignatureState.invalid,
    );
  });

  test('a signed table can begin with the byte of a set', () {
    final file = SignedFile.read(_read('digit.p7s'))!;

    expect(latin1.decode(file.content), '1;2026-12-01;-23.60\n');
    expect(file.signature.state, SignatureState.valid);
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

  test('values without number take no memory', () {
    final nothing = _bytes('0500');
    Uint8List list(int count) =>
        _der(DerTag.sequence, List.filled(count, nothing));

    expect(Der.parse(list(100000)).children, hasLength(100000));
    expect(() => Der.parse(list(100001)).children, throwsFormatException);
    // In one file, wherever they are.
    final two = Der.parse(_der(DerTag.sequence, [list(50000), list(50000)]));
    expect(
      () => two.children.map((part) => part.children.length).toList(),
      throwsFormatException,
    );
  });

  test('a file of 20 MB in parts of 1 KB is read', () {
    final part = _der(DerTag.octets, [Uint8List(1000)]);
    final whole = Der.parse(
      _der(DerTag.octets | 0x20, List.filled(20000, part)),
    );

    expect(whole.octets, hasLength(20000000));
  });

  test('a number that is too long is damaged, not a crash', () {
    Der number(int length) => Der.parse(
      _der(DerTag.integer, [Uint8List(length)..fillRange(0, length, 1)]),
    );

    // A key of 8,192 bits and the zero before it.
    expect(number(1025).integer.bitLength, 8193);
    expect(() => number(1026).integer, throwsFormatException);
    expect(() => number(9000000).integer, throwsFormatException);
  });

  test('a table that begins like a container is not one', () {
    for (final text in ['0', '01.12.2026;5', '0\u0080\u0006', '']) {
      expect(SignedFile.read(latin1.encode(text)), isNull);
    }
  });
}
