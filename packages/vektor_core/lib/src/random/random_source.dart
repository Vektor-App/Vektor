import 'dart:math';

abstract class RandomSource {
  /// [n] random bytes, each 0–255.
  List<int> bytes(int n);

  /// A random UUID v4 in lower case.
  String uuid() {
    final raw = bytes(16);
    raw[6] = raw[6] & 0x0f | 0x40;
    raw[8] = raw[8] & 0x3f | 0x80;
    final hex = [for (final b in raw) b.toRadixString(16).padLeft(2, '0')]
        .join();

    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}

class SecureRandomSource extends RandomSource {
  final _random = Random.secure();

  @override
  List<int> bytes(int n) => List.generate(n, (_) => _random.nextInt(256));
}
