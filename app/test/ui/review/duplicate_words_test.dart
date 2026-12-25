import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'duplicate_support.dart';

void main() {
  for (final (language, scale) in [('ru', 1.0), ('ru', 2.0), ('en', 2.0)]) {
    testApp('no word of a pair is broken: $language, $scale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await walkPair(
        app,
        language: language,
        size: const Size(320, 3000),
        textScale: scale,
        check: (state) async =>
            expect(brokenWords(tester), isEmpty, reason: state),
      );
    });
  }

  for (final brightness in Brightness.values) {
    testApp('a pair can be read and touched: ${brightness.name}', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      await walkPair(
        app,
        brightness: brightness,
        size: const Size(390, 2400),
        check: (state) async {
          for (final guideline in [
            textContrastGuideline,
            labeledTapTargetGuideline,
            iOSTapTargetGuideline,
          ]) {
            await expectLater(tester, meetsGuideline(guideline), reason: state);
          }
        },
      );
      semantics.dispose();
    });
  }
}
