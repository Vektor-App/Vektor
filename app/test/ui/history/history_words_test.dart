import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'history_support.dart';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('no word of the history is broken: $name', (tester, app) async {
      await loadNunito(tester);
      await walkHistory(
        app,
        language: language,
        size: size,
        textScale: textScale,
        brightness: brightness,
        check: (screen) async {
          expect(brokenWords(tester), isEmpty, reason: '$screen');
        },
      );
    });
  }
}
