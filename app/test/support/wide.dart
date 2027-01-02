import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/card_columns.dart';
import 'package:vektor_app/src/ui/control.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';

const _rounding = 0.01;

/// What is wrong with the seen screen on a wide window (AC-207).
List<String> wideProblems(WidgetTester tester) {
  Rect rectOf(Element element) {
    final box = element.renderObject! as RenderBox;

    return box.localToGlobal(Offset.zero) & box.size;
  }

  final problems = <String>[];

  // A line of a list is a button too, as wide as its card.
  final buttons = find.byElementPredicate(
    (element) =>
        element.widget is ButtonStyleButton &&
        element.findAncestorWidgetOfExactType<Control>() == null,
  );
  final boxes = find.descendant(
    of: find.byType(LabeledField),
    matching: find.byWidgetPredicate(
      (widget) => widget is TextField || widget is InkWell,
    ),
  );
  for (final element in [...buttons.evaluate(), ...boxes.evaluate()]) {
    final width = rectOf(element).width;

    if (width > AtMost.field + _rounding) {
      problems.add('${element.widget.runtimeType} is $width wide');
    }
  }

  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject! as RenderParagraph;
    final width = paragraph.size.width;

    // The letters of a test are wider than those of the app: a title or a large
    // font would not fit here and does there.
    if (paragraph.textScaler.scale(paragraph.text.style?.fontSize ?? 0) <= 16 &&
        width > AtMost.line + _rounding &&
        paragraph.getMaxIntrinsicWidth(double.infinity) > width) {
      problems.add('"${paragraph.text.toPlainText()}" is $width wide');
    }
  }

  final layouts = find.descendant(
    of: find.byType(Scrollable),
    matching: find.byType(CardColumns),
  );
  for (final element in layouts.evaluate()) {
    final CardColumns(:end, :isInCard) = element.widget as CardColumns;
    final all = rectOf(element);
    final content = rectOf(Scrollable.of(element).context as Element);
    if (!isInCard && all.width < content.width - 24 - _rounding) {
      problems.add('the cards take ${all.width} of ${content.width}');
    }

    final cards = [
      for (final child
          in find
              .descendant(
                of: find.byElementPredicate((other) => other == element),
                matching: find.byType(FocusTraversalGroup),
              )
              .evaluate())
        // Each child of this one has a key, its own group has none.
        if (child.widget.key != null &&
            child.findAncestorWidgetOfExactType<CardColumns>() ==
                element.widget &&
            rectOf(child).height > 0)
          rectOf(child),
    ];
    if (cards.isEmpty) continue;

    final right = cards.map((card) => card.right).reduce(max);
    if (end == null && right < all.right - _rounding) {
      problems.add('nothing at the right from $right to ${all.right}');
    }
    if (!isInCard &&
        cards.any((card) => card.left > all.left + _rounding) &&
        cards.first.width < 366) {
      problems.add('a column is ${cards.first.width} wide');
    }
  }

  return problems;
}
