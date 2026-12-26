import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/history/record_summary.dart';

import '../../support/app_harness.dart';
import '../../support/contrast.dart';
import 'duplicate_support.dart';

/// Without the real letters, see `forecast_contrast_test.dart`: another test of
/// this file must not load them.
void main() {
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

          final records = find.byType(RecordSummary);
          // Every pair is answered.
          if (records.evaluate().isEmpty) return;

          expectReadable(
            tester,
            records,
            Theme.of(tester.element(records.first)).colorScheme.surface,
            reason: state,
          );
        },
      );
      semantics.dispose();
    });
  }
}
