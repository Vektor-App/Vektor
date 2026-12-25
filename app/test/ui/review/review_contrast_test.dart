import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/review/review_card.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';

import '../../support/app_harness.dart';
import '../../support/contrast.dart';
import 'review_support.dart';

/// Without the real letters, see `forecast_contrast_test.dart`.
void main() {
  for (final brightness in Brightness.values) {
    testApp('the queue can be read and touched: ${brightness.name}', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      Future<void> check(String state) async {
        for (final guideline in [
          textContrastGuideline,
          labeledTapTargetGuideline,
          iOSTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: state);
        }

        // The guideline does not find texts that are read as one.
        final scheme = Theme.of(tester.element(find.byType(Badge).first))
            .colorScheme;

        for (final (parent, background) in [
          (find.byType(ReviewSummary), scheme.surface),
          (find.byType(Badge), scheme.primary),
          (
            find.byWidgetPredicate(
              (widget) => widget is WarningBlock && widget.tone == Tone.ok,
            ),
            Tone.ok.colors(tester.element(find.byType(Badge).first)).background,
          ),
        ]) {
          final texts = find.descendant(
            of: parent,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is RichText &&
                  widget.text.style?.fontFamily != Icons.add.fontFamily,
            ),
          );

          for (final text in tester.widgetList<RichText>(texts)) {
            expect(
              contrastOf(text.text.style!.color!, background),
              greaterThanOrEqualTo(4.5),
              reason: '$state: ${text.text.toPlainText()}',
            );
          }
        }
      }

      await walkReview(
        app,
        brightness: brightness,
        size: const Size(390, 1600),
        check: check,
      );
      semantics.dispose();
    });
  }

  testApp('the texts fit on every width', (tester, app) async {
    await walkReview(
      app,
      size: const Size(320, 480),
      textScale: 2,
      check: (state) async {
        // An overflow fails the test by itself.
        for (final size in const [
          Size(320, 480),
          Size(900, 400),
          Size(1440, 900),
          Size(320, 2400),
        ]) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
        }
      },
    );
  });
}
