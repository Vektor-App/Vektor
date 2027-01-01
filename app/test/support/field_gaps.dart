import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip_field.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';

/// Between the fields that follow each other in a card. Those side by side have
/// none.
List<({String label, double gap})> fieldGaps(WidgetTester tester) {
  final gaps = <({String label, double gap})>[];

  for (final card in find.byType(AppCard).evaluate()) {
    final fields = find.descendant(
      of: find.byElementPredicate((element) => element == card),
      matching: find.byWidgetPredicate(
        (widget) => widget is LabeledField || widget is ChipField,
      ),
    );
    double? bottom;

    for (final element in fields.evaluate()) {
      final box = element.renderObject! as RenderBox;
      final rect = box.localToGlobal(Offset.zero) & box.size;

      if (bottom != null && rect.top >= bottom - precisionErrorTolerance) {
        gaps.add((
          label: switch (element.widget) {
            LabeledField(:final label) || ChipField(:final label) => label,
            _ => '',
          },
          gap: rect.top - bottom,
        ));
      }

      bottom = rect.bottom;
    }
  }

  return gaps;
}
