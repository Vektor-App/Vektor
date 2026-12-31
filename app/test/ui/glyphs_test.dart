import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vektor_app/src/local/currency_names.dart';

/// The characters of the font at [path], from its table of format 4.
bool Function(int) _hasGlyph(String path) {
  final data = ByteData.sublistView(File(path).readAsBytesSync());
  String tag(int at) =>
      String.fromCharCodes([for (var i = 0; i < 4; i++) data.getUint8(at + i)]);

  final record = [for (var i = 0; i < data.getUint16(4); i++) 12 + 16 * i]
      .firstWhere((at) => tag(at) == 'cmap');
  final cmap = data.getUint32(record + 8);
  final table = [
    for (var i = 0; i < data.getUint16(cmap + 2); i++)
      cmap + data.getUint32(cmap + 8 + 8 * i),
  ].firstWhere((at) => data.getUint16(at) == 4);
  final size = data.getUint16(table + 6);

  return (code) {
    for (var at = table + 14; at < table + 14 + size; at += 2) {
      if (data.getUint16(at) < code) continue;

      return data.getUint16(at + size + 2) <= code;
    }

    return false;
  };
}

void main() {
  final hasGlyph = _hasGlyph('assets/fonts/Nunito.ttf');

  test('the font has letters and no arrow', () {
    expect('aЯ–…'.runes.every(hasGlyph), isTrue);
    expect(hasGlyph('→'.runes.single), isFalse);
  });

  // The web has no other font to take a character from.
  for (final language in ['en', 'ru', 'uk']) {
    test('the font has every character of the texts: $language', () {
      final texts = jsonDecode(
        File('lib/l10n/app_$language.arb').readAsStringSync(),
      ) as Map<String, Object?>;

      expect({
        for (final MapEntry(:key, :value) in texts.entries)
          if (!key.startsWith('@') &&
              value is String &&
              !value.runes.every((code) => code < 32 || hasGlyph(code)))
            key: value,
      }, isEmpty);
    });
  }

  test('the font has every character of the names of the currencies', () {
    expect({
      for (final (:en, :ru, :uk) in currencyNames.values)
        for (final name in [en, ru, uk])
          if (!name.runes.every(hasGlyph)) name,
    }, isEmpty);
  });
}
