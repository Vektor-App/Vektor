import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final language in ['ru', 'uk']) {
    final texts = (jsonDecode(
      File('lib/l10n/app_$language.arb').readAsStringSync(),
    ) as Map<String, dynamic>).cast<String, Object>();

    // `24 дек.` and `5 нояб. 2025 г.` have a full stop of their own.
    test('no sentence ends with a date, $language', () {
      final atTheEnd = RegExp(r'\{(date|day|from|to|\w*[mM]oment)\}\.');

      expect([
        for (final MapEntry(:key, :value) in texts.entries)
          if (value is String && atTheEnd.hasMatch(value)) key,
      ], isEmpty);
    });
  }
}
