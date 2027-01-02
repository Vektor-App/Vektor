import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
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

/// Every text on the screen that is not disabled, in the colour of its style on
/// what is drawn most behind it. [textContrastGuideline] takes the colour of the
/// letters from the picture: on Linux it finds only their pale edges when the
/// text is short.
Future<void> expectTextsReadable(WidgetTester tester, {String? reason}) async {
  final view = tester.binding.renderViews.single;
  final (width, data) = (await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      Offset.zero & view.size,
    );
    final bytes = await image.toByteData();
    final width = image.width;
    image.dispose();

    return (width, bytes!);
  }))!;

  final texts = find
      .byWidgetPredicate(
        (widget) =>
            widget is RichText &&
            widget.text.style?.fontFamily != Icons.add.fontFamily,
      )
      .hitTestable()
      .evaluate();
  expect(texts, isNotEmpty, reason: reason);

  for (final element in texts) {
    final render = element.renderObject! as RenderParagraph;

    if (_isDisabled(render)) continue;

    var box = (render.localToGlobal(Offset.zero) & render.size).intersect(
      Offset.zero & view.size,
    );
    // Where it is cut there is another background.
    if (Scrollable.maybeOf(element)?.context.findRenderObject()
        case final RenderBox scrolled) {
      box = box.intersect(scrolled.localToGlobal(Offset.zero) & scrolled.size);
    }
    final counts = <int, int>{};

    for (var y = box.top.ceil(); y < box.bottom.floor(); y++) {
      for (var x = box.left.ceil(); x < box.right.floor(); x++) {
        final rgba = data.getUint32((y * width + x) * 4);
        counts[rgba] = (counts[rgba] ?? 0) + 1;
      }
    }

    final most = counts.entries.reduce((a, b) => a.value < b.value ? b : a).key;
    final background = Color(0xFF000000 | most >> 8);

    render.text.visitChildren((span) {
      if (span.style?.color case final color?) {
        expect(
          contrastOf(Color.alphaBlend(color, background), background),
          greaterThanOrEqualTo(4.5),
          reason: '$reason: ${span.toPlainText()}',
        );
      }

      return true;
    });
  }
}

/// [textContrastGuideline], and for Ukrainian [expectTextsReadable]: a tab that
/// is scaled down for its long name has blurred edges, which the guideline takes
/// as the colour of the letters. For the real letters: those of the test font
/// fill their place, so that nothing of the background is left in it.
Future<void> expectContrast(
  WidgetTester tester,
  String language, {
  String? reason,
}) async => language == 'uk'
    ? expectTextsReadable(tester, reason: reason)
    : expectLater(
        tester,
        meetsGuideline(textContrastGuideline),
        reason: reason,
      );

bool _isDisabled(RenderObject render) {
  RenderObject? object = render;

  while (object != null && object.debugSemantics == null) {
    object = object.parent;
  }

  return object?.debugSemantics?.flagsCollection.isEnabled == Tristate.isFalse;
}
