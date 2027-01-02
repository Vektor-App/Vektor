import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip_field.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';

/// Above each field of a card, from the lowest of the fields before it. Those
/// side by side have none.
List<({String label, double gap})> fieldGaps(WidgetTester tester) {
  final gaps = <({String label, double gap})>[];

  for (final card in find.byType(AppCard).evaluate()) {
    final fields = find.descendant(
      of: find.byElementPredicate((element) => element == card),
      matching: find.byWidgetPredicate(
        (widget) => widget is LabeledField || widget is ChipField,
      ),
    );
    final bottoms = <double>[];

    for (final element in fields.evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final above = bottoms.where((bottom) => bottom < rect.top + 0.01);

      if (above.isNotEmpty) {
        gaps.add((
          label: switch (element.widget) {
            LabeledField(:final label) || ChipField(:final label) => label,
            _ => '',
          },
          gap: rect.top - above.reduce(max),
        ));
      }

      bottoms.add(rect.bottom);
    }
  }

  return gaps;
}
