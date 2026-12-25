import 'dart:typed_data';

/// One value of ASN.1 in DER, or in BER with a length that is left open: big
/// files are signed that way. Only reads the structure. Throws a
/// [FormatException] for what is cut off, nested too deep, or has too many
/// values.
class Der {
  Der._(this.tag, this.content, this.whole, this._depth, this._limit);

  /// The first value in [bytes].
  factory Der.parse(Uint8List bytes) => Der._read(bytes, 0, _Limit());

  factory Der._read(Uint8List bytes, int depth, _Limit limit) {
    if (depth > _maxDepth || bytes.length < 2) throw const FormatException();

    final tag = bytes[0];
    // Numbers above 30 take more bytes. Signatures have none.
    if (tag & 0x1F == 0x1F) throw const FormatException();

    var start = 2;
    var length = bytes[1];
    if (length == 0x80) {
      return Der._readOpen(bytes, depth, limit);
    }
    if (length > 0x80) {
      final count = length & 0x7F;
      if (count > 4 || bytes.length < 2 + count) throw const FormatException();

      length = 0;
      for (; start < 2 + count; start++) {
        length = length * 256 + bytes[start];
      }
    }
    if (length > bytes.length - start) throw const FormatException();

    return Der._(
      tag,
      Uint8List.sublistView(bytes, start, start + length),
      Uint8List.sublistView(bytes, 0, start + length),
      depth,
      limit,
    );
  }

  /// Goes on up to two zeros.
  factory Der._readOpen(Uint8List bytes, int depth, _Limit limit) {
    if (bytes[0] & 0x20 == 0) throw const FormatException();

    var at = 2;
    while (!_isEnd(bytes, at)) {
      at += Der._read(
        Uint8List.sublistView(bytes, at),
        depth + 1,
        limit,
      ).whole.length;
    }

    return Der._(
      bytes[0],
      Uint8List.sublistView(bytes, 2, at),
      Uint8List.sublistView(bytes, 0, at + 2),
      depth,
      limit,
    );
  }

  static const _maxDepth = 32;

  /// 1 KB and the zero before it. The library reads a number of 9 MB by a call
  /// for every part of it.
  static const _maxInteger = 1025;

  final int tag;
  final Uint8List content;

  /// With the tag and the length.
  final Uint8List whole;
  final int _depth;
  final _Limit _limit;

  late final List<Der> children = _readChildren();

  List<Der> _readChildren() {
    if (tag & 0x20 == 0) throw const FormatException();

    final children = <Der>[];
    for (var at = 0; at < content.length;) {
      if (_limit.values-- <= 0) throw const FormatException();

      final child = Der._read(
        Uint8List.sublistView(content, at),
        _depth + 1,
        _limit,
      );
      children.add(child);
      at += child.whole.length;
    }

    return children;
  }

  /// The child at [index], which has to be there and to have the [tag].
  Der child(int index, int tag) {
    final found = children.elementAtOrNull(index);
    if (found == null || found.tag != tag) throw const FormatException();

    return found;
  }

  /// Of a string of bytes, which can be divided into parts.
  Uint8List get octets {
    if (tag == DerTag.octets) return content;
    if (tag != DerTag.octets | 0x20) throw const FormatException();

    final bytes = BytesBuilder(copy: false);
    for (final part in children) {
      bytes.add(part.octets);
    }

    return bytes.takeBytes();
  }

  /// Without the byte that counts the unused bits.
  Uint8List get bits {
    if (tag != DerTag.bits || content.isEmpty) {
      throw const FormatException();
    }

    return Uint8List.sublistView(content, 1);
  }

  /// `1.2.840…` as the bytes of the file in hexadecimal digits.
  String get oid {
    if (tag != DerTag.oid) throw const FormatException();

    return hexOf(content);
  }

  BigInt get integer {
    if (tag != DerTag.integer ||
        content.isEmpty ||
        content.length > _maxInteger) {
      throw const FormatException();
    }

    return BigInt.parse(hexOf(content), radix: 16);
  }

  static bool _isEnd(Uint8List bytes, int at) {
    if (bytes.length < at + 2) throw const FormatException();

    return bytes[at] == 0 && bytes[at + 1] == 0;
  }
}

/// How many more values can be taken out of one file: a file of 20 MB has room
/// for ten million empty ones, and each takes memory.
class _Limit {
  var values = 100000;
}

abstract final class DerTag {
  static const integer = 0x02;
  static const bits = 0x03;
  static const octets = 0x04;
  static const oid = 0x06;
  static const sequence = 0x30;
  static const set = 0x31;

  /// `[number]` of the notation, with values inside.
  static int context(int number) => 0xA0 | number;
}

String hexOf(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
