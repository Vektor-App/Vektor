import 'dart:math';

import 'random_source.dart';

/// Gives the same values for the same seed.
class SeededRandomSource extends RandomSource {
  SeededRandomSource(int seed) : _random = Random(seed);

  final Random _random;

  @override
  List<int> bytes(int n) => List.generate(n, (_) => _random.nextInt(256));
}
