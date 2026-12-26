import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../history/history_support.dart';
import 'statement_support.dart';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('the import fits: $name', (tester, app) async {
      await loadNunito(tester);
      await walkStatement(
        app,
        (screen) async => expect(
          // The name and the lines of a file have no spaces to break them at.
          brokenWords(tester)
              .where((word) => !word.contains(RegExp(r'\.csv|;'))),
          isEmpty,
          reason: screen,
        ),
        language: language,
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
    });
  }
}
