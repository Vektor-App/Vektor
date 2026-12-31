import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'duplicate_support.dart';

void main() {
  for (final (language, scale) in [
    ('ru', 1.0),
    ('ru', 2.0),
    ('uk', 2.0),
    ('en', 2.0),
  ]) {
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
        check: (state) async {
          expect(brokenWords(tester), isEmpty, reason: state);
          expect(
            [
              for (final text in tester.renderObjectList<RenderParagraph>(
                find.byType(RichText),
              ))
                if (text.didExceedMaxLines) text.text.toPlainText(),
            ],
            isEmpty,
            reason: state,
          );
        },
      );
    });
  }
}
