import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:pointycastle/key_derivators/api.dart';
import 'package:pointycastle/key_derivators/argon2.dart';
import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import '../slots.dart';

const _memoryKiB = 19 * 1024;
const _iterations = 2;
const _lanes = 1;
const _saltBytes = 16;
const _hashBytes = 32;

final _format = RegExp(
  r'^\$argon2id\$v=19\$m=(\d+),t=(\d+),p=(\d+)\$([^$]+)\$([^$]+)$',
);

/// Hashes passwords with argon2id into the standard
/// `$argon2id$v=19$m=…,t=…,p=…$salt$hash`.
class PasswordHasher {
  PasswordHasher(this._random, {Duration slotWait = hashSlotWait})
    : _slots = Slots(maxConcurrentHashes, wait: slotWait);

  /// Matches no password. Checked for an unknown login, so the answer takes as
  /// long as for a known one.
  static const dummyHash =
      r'$argon2id$v=19$m=19456,t=2,p=1$AAAAAAAAAAAAAAAAAAAAAA'
      r'$AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';

  final RandomSource _random;
  final Slots _slots;

  /// Throws `loginBusy` if no slot is free in time, like [verify].
  Future<String> hash(String password) async {
    final salt = Uint8List.fromList(_random.bytes(_saltBytes));
    final hash = await _derive(
      password,
      salt,
      memory: _memoryKiB,
      iterations: _iterations,
      lanes: _lanes,
      length: _hashBytes,
    );

    return '\$argon2id\$v=19\$m=$_memoryKiB,t=$_iterations,p=$_lanes'
        '\$${_encode(salt)}\$${_encode(hash)}';
  }

  Future<bool> verify(String password, String stored) async {
    final match = _format.firstMatch(stored);
    if (match == null) throw const FormatException('Not an argon2id hash');

    final expected = _decode(match[5]!);
    final actual = await _derive(
      password,
      _decode(match[4]!),
      memory: int.parse(match[1]!),
      iterations: int.parse(match[2]!),
      lanes: int.parse(match[3]!),
      length: expected.length,
    );

    return _equalInConstantTime(actual, expected);
  }

  Future<Uint8List> _derive(
    String password,
    Uint8List salt, {
    required int memory,
    required int iterations,
    required int lanes,
    required int length,
  }) => _slots.run(
    () => Isolate.run(() {
      final generator = Argon2BytesGenerator()
        ..init(
          Argon2Parameters(
            Argon2Parameters.ARGON2_id,
            salt,
            desiredKeyLength: length,
            memory: memory,
            iterations: iterations,
            lanes: lanes,
          ),
        );

      return generator.process(utf8.encode(password));
    }),
  );
}

bool _equalInConstantTime(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;

  var difference = 0;

  for (var i = 0; i < a.length; i++) {
    difference |= a[i] ^ b[i];
  }

  return difference == 0;
}

String _encode(Uint8List bytes) => base64.encode(bytes).replaceAll('=', '');

Uint8List _decode(String text) => base64.decode(base64.normalize(text));
