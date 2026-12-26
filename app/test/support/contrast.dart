import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Of WCAG 2: at least 4.5 for a text.
double contrastOf(Color color, Color background) {
  final [darker, lighter] = [
    color.computeLuminance(),
    background.computeLuminance(),
  ]..sort();

  return (lighter + 0.05) / (darker + 0.05);
}

/// The guideline does not find texts that are read as one: those of [parent] on
/// the [background], also in what is drawn over it in a colour of its own.
void expectReadable(
  WidgetTester tester,
  Finder parent,
  Color background, {
  String? reason,
}) {
  final texts = tester.widgetList<RichText>(
    find.descendant(
      of: parent,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.style?.fontFamily != Icons.add.fontFamily,
      ),
    ),
  );
  expect(texts, isNotEmpty, reason: reason);

  for (final text in texts) {
    expect(
      contrastOf(
        Color.alphaBlend(text.text.style!.color!, background),
        background,
      ),
      greaterThanOrEqualTo(4.5),
      reason: '$reason: ${text.text.toPlainText()}',
    );
  }
}
