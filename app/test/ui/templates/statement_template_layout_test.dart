import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../history/history_support.dart';
import 'statement_template_support.dart';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('the template for statements fits: $name', (tester, app) async {
      await loadNunito(tester);
      final semantics = tester.ensureSemantics();
      // An overflow fails the test by itself.
      await walkStatementTemplate(
        app,
        (screen) async {
          expect(
            // The texts of a file and of a template are as they are.
            brokenWords(tester).where(
              (word) => !word.contains(
                RegExp(r'[;"{}._]|\d{5}|Объединённые|электротехн'),
              ),
            ),
            isEmpty,
            reason: screen,
          );
          await expectTextsReadable(tester, reason: screen);

          for (final guideline in [
            iOSTapTargetGuideline,
            labeledTapTargetGuideline,
          ]) {
            await expectLater(
              tester,
              meetsGuideline(guideline),
              reason: screen,
            );
          }
        },
        language: language,
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
      semantics.dispose();
    });
  }
}
