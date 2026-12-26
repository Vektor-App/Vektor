import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../history/history_support.dart';
import 'statement_support.dart';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('the import can be read and pressed: $name', (tester, app) async {
      final semantics = tester.ensureSemantics();
      await walkStatement(
        app,
        (screen) async {
          await expectLater(
            tester,
            meetsGuideline(textContrastGuideline),
            reason: screen,
          );
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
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
