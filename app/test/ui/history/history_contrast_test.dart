import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import 'history_support.dart';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('the history can be read and pressed: $name', (tester, app) async {
      final semantics = tester.ensureSemantics();
      await walkHistory(
        app,
        language: language,
        size: size,
        textScale: textScale,
        brightness: brightness,
        check: (screen) async {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        },
      );
      semantics.dispose();
    });
  }
}
