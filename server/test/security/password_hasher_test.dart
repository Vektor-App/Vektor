import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/auth/secrets.dart';

// openssl kdf -keylen 32 -kdfopt pass:'password-пароль'
//   -kdfopt salt:somesaltsomesalt -kdfopt iter:2 -kdfopt memcost:19456
//   -kdfopt lanes:1 -binary ARGON2ID | base64
const _openssl =
    r'$argon2id$v=19$m=19456,t=2,p=1$c29tZXNhbHRzb21lc2FsdA'
    r'$CXYsQkOY0aBapP47UqWDzMwDAetBHywM/jGqulLaJJY';

void main() {
  test('a hash is the same as the one of OpenSSL', () async {
    final hasher = PasswordHasher(_Bytes(utf8.encode('somesaltsomesalt')));

    expect(await hasher.hash('password-пароль'), _openssl);
    expect(await hasher.verify('password-пароль', _openssl), true);
    expect(await hasher.verify('password-парол', _openssl), false);
  });

  test('every hash has its own salt', () async {
    final hasher = PasswordHasher(SecureRandomSource());

    expect(
      await hasher.hash('correct horse'),
      isNot(await hasher.hash('correct horse')),
    );
  });

  test('the hash for an unknown login costs the same and never fits', () async {
    final hasher = PasswordHasher(SecureRandomSource());

    expect(PasswordHasher.dummyHash, startsWith(_openssl.substring(0, 31)));
    expect(PasswordHasher.dummyHash, hasLength(_openssl.length));
    expect(await hasher.verify('', PasswordHasher.dummyHash), false);
  });

  // 57 characters repeat 4 times in 0–227.
  test(
    'a temporary password skips the bytes that would favour a character',
    () {
      final random = _Bytes([
        ...[228, 255, 0, 227, 57],
        ...List.filled(13, 1),
      ]);

      expect(generateTemporaryPassword(random), '2z2${'3' * 13}');
    },
  );
}

/// Gives [_bytes] one after another.
class _Bytes extends RandomSource {
  _Bytes(this._bytes);

  final List<int> _bytes;
  int _next = 0;

  @override
  List<int> bytes(int n) => _bytes.sublist(_next, _next += n);
}
