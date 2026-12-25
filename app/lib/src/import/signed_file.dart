import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:pointycastle/export.dart';

import 'der.dart';
import 'pdf_reader.dart';

/// What the check of a `.p7s` says. [valid] means only that the file and the
/// signature are the ones made with the key of the certificate inside of the
/// same file (D-13). Who has made it, whether the certificate is genuine,
/// expired or revoked, and when the file was signed, is not checked: anybody
/// can sign a changed file again.
enum SignatureState { none, valid, unverified, invalid }

/// Why the signature is [SignatureState.unverified].
enum UnverifiedReason {
  /// Such as DSTU 4145 of Ukrainian banks.
  unknownAlgorithm,

  /// MD5 and SHA-1: another file with the same signature can be made.
  weakAlgorithm,
  noCertificate,
  notSigned,
}

class SignatureCheck {
  const SignatureCheck(this.state, [this.reason]);

  const SignatureCheck.unverified(UnverifiedReason this.reason)
    : state = SignatureState.unverified;

  static const none = SignatureCheck(SignatureState.none);

  final SignatureState state;

  /// Only of an unverified one.
  final UnverifiedReason? reason;

  /// Of the two the one that the user has to know of.
  SignatureCheck worse(SignatureCheck other) =>
      other.state.index > state.index ? other : this;
}

/// A signed container, CMS (RFC 5652): `.p7s`.
class SignedFile {
  const SignedFile._(this.content, this.signature);

  /// By the first bytes: `0` alone begins both a container and many a table.
  static bool isSigned(Uint8List bytes) {
    final head = hexOf(Uint8List.sublistView(bytes, 0, min(bytes.length, 24)));

    return head.startsWith('30') && head.contains('0609$_signedData');
  }

  /// Null when [bytes] are not a signed container. Throws [Unreadable].
  static SignedFile? read(Uint8List bytes) {
    if (!isSigned(bytes)) return null;

    try {
      final data = Der.parse(bytes)
          .child(1, DerTag.context(0))
          .child(0, DerTag.sequence);
      final info = data.child(2, DerTag.sequence);
      // The signature can also be in a file of its own.
      if (info.children.length < 2) {
        throw const Unreadable(UnreadableReason.noContent);
      }

      final content = info.child(1, DerTag.context(0)).children.single.octets;
      final signers = data.children.last;
      if (signers.tag != DerTag.set) throw const FormatException();

      final certificates = [
        for (final part in data.children.skip(3))
          if (part.tag == DerTag.context(0))
            for (final value in part.children)
              if (value.tag == DerTag.sequence) _Certificate(value),
      ];

      return SignedFile._(
        content,
        signers.children.isEmpty
            ? const SignatureCheck.unverified(UnverifiedReason.notSigned)
            : [
                for (final signer in signers.children)
                  _check(
                    signer,
                    certificates,
                    content,
                    info.children.first.oid,
                  ),
              ].reduce((a, b) => a.worse(b)),
      );
    } on FormatException {
      throw const Unreadable(UnreadableReason.damaged);
    } on StateError {
      throw const Unreadable(UnreadableReason.damaged);
    }
  }

  final Uint8List content;
  final SignatureCheck signature;

  static SignatureCheck _check(
    Der signer,
    List<_Certificate> certificates,
    Uint8List content,
    String contentType,
  ) {
    final parts = signer.children;
    final attributes = parts.elementAtOrNull(3)?.tag == DerTag.context(0)
        ? parts[3]
        : null;
    final next = attributes == null ? 3 : 4;
    final digest =
        _digests[signer.child(2, DerTag.sequence).child(0, DerTag.oid).oid];
    final algorithm = signer
        .child(next, DerTag.sequence)
        .child(0, DerTag.oid)
        .oid;
    if (digest == null) {
      return const SignatureCheck.unverified(UnverifiedReason.unknownAlgorithm);
    }
    if (digest.isWeak) {
      return const SignatureCheck.unverified(UnverifiedReason.weakAlgorithm);
    }

    final certificate = certificates
        .where((certificate) => certificate.isOf(parts[1]))
        .firstOrNull;
    if (certificate == null) {
      return const SignatureCheck.unverified(UnverifiedReason.noCertificate);
    }

    final isTrue = certificate.verify(
      algorithm,
      digest,
      // The attributes are signed as a set of their own.
      attributes == null
          ? content
          : Uint8List.fromList([DerTag.set, ...attributes.whole.skip(1)]),
      parts[next + 1].octets,
    );
    if (isTrue == null) {
      return const SignatureCheck.unverified(UnverifiedReason.unknownAlgorithm);
    }

    return SignatureCheck(
      isTrue &&
              (attributes == null
                  ? contentType == _data && !_isAttributes(content)
                  : _isAbout(attributes, digest, content, contentType))
          ? SignatureState.valid
          : SignatureState.invalid,
    );
  }

  /// Whether the [content] is the signed attributes of another container: then
  /// they were signed, and not a file (RFC 5652, 11).
  static bool _isAttributes(Uint8List content) {
    if (content.firstOrNull != DerTag.set) return false;

    try {
      return Der.parse(content).children.any(
        (attribute) => attribute.children.firstOrNull?.tag == DerTag.oid,
      );
    } on FormatException {
      return false;
    }
  }

  /// The signed attributes name the content: its kind and its digest.
  static bool _isAbout(
    Der attributes,
    _Digest digest,
    Uint8List content,
    String contentType,
  ) {
    Der? only(String oid) {
      final found = attributes.children.where(
        (attribute) => attribute.child(0, DerTag.oid).oid == oid,
      );
      final values = found.singleOrNull?.child(1, DerTag.set).children;

      return values?.singleOrNull;
    }

    final named = only(_messageDigest)?.octets;

    return named != null &&
        hexOf(named) == hexOf(digest.hash.convert(content).bytes) &&
        only(_contentType)?.oid == contentType;
  }
}

class _Certificate {
  _Certificate(this._value)
    : _fields = _value.child(0, DerTag.sequence).children;

  final Der _value;
  final List<Der> _fields;

  /// The version comes first when it is there.
  int get _first => _fields.first.tag == DerTag.context(0) ? 1 : 0;

  /// Whether the signer names this certificate: by the issuer and the number,
  /// or by the id of the key.
  bool isOf(Der id) {
    if (id.tag == DerTag.sequence) {
      return hexOf(id.child(0, DerTag.sequence).whole) ==
              hexOf(_fields[_first + 2].whole) &&
          id.child(1, DerTag.integer).integer == _fields[_first].integer;
    }

    return id.tag == 0x80 && hexOf(id.content) == _keyId;
  }

  String? get _keyId {
    final extensions = _fields
        .where((field) => field.tag == DerTag.context(3))
        .firstOrNull;

    for (final extension in extensions?.children.single.children ?? <Der>[]) {
      if (extension.child(0, DerTag.oid).oid == _subjectKeyId) {
        return hexOf(Der.parse(extension.children.last.octets).octets);
      }
    }

    return null;
  }

  /// Null when the algorithm is not known.
  bool? verify(
    String algorithm,
    _Digest digest,
    Uint8List message,
    Uint8List signature,
  ) {
    final keyInfo = _value
        .child(0, DerTag.sequence)
        .child(_first + 5, DerTag.sequence);
    final kind = keyInfo.child(0, DerTag.sequence);
    final key = keyInfo.child(1, DerTag.bits).bits;

    switch (kind.child(0, DerTag.oid).oid) {
      case _rsa when algorithm == _rsa || algorithm == digest.rsa:
        final numbers = Der.parse(key);
        final modulus = numbers.child(0, DerTag.integer).integer;
        final exponent = numbers.child(1, DerTag.integer).integer;

        final signer = RSASigner(digest.create(), digest.oidInSignature)
          ..init(
            false,
            PublicKeyParameter<RSAPublicKey>(RSAPublicKey(modulus, exponent)),
          );

        return _isTrue(
          () => signer.verifySignature(message, RSASignature(signature)),
        );
      case _ec when algorithm == digest.ecdsa:
        final curve = switch (kind.child(1, DerTag.oid).oid) {
          '2a8648ce3d030107' => ECCurve_secp256r1(),
          '2b81040022' => ECCurve_secp384r1(),
          '2b81040023' => ECCurve_secp521r1(),
          _ => null,
        };
        if (curve == null) return null;

        final numbers = Der.parse(signature);
        final pair = ECSignature(
          numbers.child(0, DerTag.integer).integer,
          numbers.child(1, DerTag.integer).integer,
        );

        return _isTrue(() {
          final signer = ECDSASigner(digest.create())
            ..init(
              false,
              PublicKeyParameter<ECPublicKey>(
                ECPublicKey(curve.curve.decodePoint(key), curve),
              ),
            );

          return signer.verifySignature(message, pair);
        });
      default:
        return null;
    }
  }

  /// The library throws for a key that cannot be one.
  static bool _isTrue(bool Function() verify) {
    try {
      return verify();
    } on ArgumentError {
      return false;
    }
  }
}

class _Digest {
  const _Digest(
    this.hash,
    this.create,
    this.oidInSignature,
    this.rsa,
    this.ecdsa,
  ) : isWeak = false;

  const _Digest.weak()
    : hash = crypto.sha1,
      create = SHA1Digest.new,
      oidInSignature = '',
      rsa = '',
      ecdsa = '',
      isWeak = true;

  final crypto.Hash hash;
  final Digest Function() create;

  /// With its tag and length.
  final String oidInSignature;

  /// The algorithms of signatures that name this digest.
  final String rsa;
  final String ecdsa;
  final bool isWeak;
}

const _digests = {
  '608648016503040201': _Digest(
    crypto.sha256,
    SHA256Digest.new,
    '0609608648016503040201',
    '2a864886f70d01010b',
    '2a8648ce3d040302',
  ),
  '608648016503040202': _Digest(
    crypto.sha384,
    SHA384Digest.new,
    '0609608648016503040202',
    '2a864886f70d01010c',
    '2a8648ce3d040303',
  ),
  '608648016503040203': _Digest(
    crypto.sha512,
    SHA512Digest.new,
    '0609608648016503040203',
    '2a864886f70d01010d',
    '2a8648ce3d040304',
  ),
  // MD5 and SHA-1.
  '2a864886f70d0205': _Digest.weak(),
  '2b0e03021a': _Digest.weak(),
};
const _data = '2a864886f70d010701';
const _signedData = '2a864886f70d010702';
const _contentType = '2a864886f70d010903';
const _messageDigest = '2a864886f70d010904';
const _rsa = '2a864886f70d010101';
const _ec = '2a8648ce3d0201';
const _subjectKeyId = '551d0e';
