/// A decimal number that is not negative, as the user typed it: up to 12
/// digits, then up to 6 after the point.
class Decimal {
  Decimal._(this._text, this.unscaled, this.scale);

  factory Decimal.parse(String text) {
    if (!_pattern.hasMatch(text)) throw const FormatException('Not a decimal');

    final [whole, ...rest] = text.split('.');
    final fraction = rest.firstOrNull ?? '';

    return Decimal._(text, BigInt.parse('$whole$fraction'), fraction.length);
  }

  static final _pattern = RegExp(r'^\d{1,12}(\.\d{1,6})?$');

  final String _text;

  /// The number is `unscaled / 10^scale`.
  final BigInt unscaled;
  final int scale;

  @override
  String toString() => _text;
}
