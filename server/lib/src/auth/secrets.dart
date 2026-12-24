import 'dart:convert';
import 'dart:typed_data';

import 'package:pointycastle/digests/sha256.dart';
import 'package:vektor_core/vektor_core.dart';

// Without 0, O, 1, I and l: the password is copied by hand.
const _alphabet = '23456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz';
const _temporaryPasswordLength = 16;
const _tokenBytes = 32;

/// Skips the bytes above the last whole repetition of the alphabet, so every
/// character is equally likely.
String generateTemporaryPassword(RandomSource random) {
  final limit = 256 - 256 % _alphabet.length;
  final password = StringBuffer();

  while (password.length < _temporaryPasswordLength) {
    final byte = random.bytes(1).single;
    if (byte < limit) password.write(_alphabet[byte % _alphabet.length]);
  }

  return password.toString();
}

String generateToken(RandomSource random) =>
    base64Url.encode(random.bytes(_tokenBytes)).replaceAll('=', '');

/// The only form in which the login of an attempt is counted: what was typed may
/// be a password.
Uint8List hashLogin(String login) => SHA256Digest().process(utf8.encode(login));

/// The only form in which a token is stored.
Uint8List hashToken(String token) => SHA256Digest().process(utf8.encode(token));
