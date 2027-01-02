import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';
import '../support/broken_words.dart';
import 'key_screens.dart';

/// Not pictures, so it runs everywhere.
void main() {
  /// As it is seen, also when it is made smaller to fit.
  Rect rectOf(RenderBox box) => MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );

  for (final screen in KeyScreen.values) {
    testApp('no Russian text of a button is cut: ${screen.name}', (
      tester,
      app,
    ) async {
      await screen.open(app, width: 390, locale: const Locale('ru'));
      expect(brokenWords(tester), isEmpty);

      final buttons = find.byWidgetPredicate(
        (widget) => widget is ButtonStyleButton,
      );
      expect(buttons, findsWidgets);

      for (final button in buttons.evaluate()) {
        final area = rectOf(button.renderObject! as RenderBox).inflate(0.1);
        final texts = find.descendant(
          of: find.byElementPredicate((element) => element == button),
          matching: find.byType(RichText),
        );

        for (final element in texts.evaluate()) {
          // The number at the icon of a section stands out of the button.
          if (element.findAncestorWidgetOfExactType<Badge>() != null) continue;

          final paragraph = element.renderObject! as RenderParagraph;
          final text = paragraph.text.toPlainText();
          final Rect(:topLeft, :bottomRight) = rectOf(paragraph);

          expect(paragraph.didExceedMaxLines, isFalse, reason: text);
          expect(
            paragraph.getMaxIntrinsicHeight(paragraph.size.width),
            lessThanOrEqualTo(paragraph.size.height + 0.1),
            reason: text,
          );

          if (!paragraph.softWrap) {
            expect(
              paragraph.getMaxIntrinsicWidth(double.infinity),
              lessThanOrEqualTo(paragraph.size.width + 0.1),
              reason: text,
            );
          }

          expect(area.contains(topLeft), isTrue, reason: text);
          expect(area.contains(bottomRight), isTrue, reason: text);
        }
      }
    });
  }
}
