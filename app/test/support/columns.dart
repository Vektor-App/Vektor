import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_app/src/ui/warning_block.dart';

/// The card or the block that the [content] is in.
Finder blockOf(Finder content) => find
    .ancestor(
      of: content,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is AppCard || widget is SunBlock || widget is WarningBlock,
      ),
    )
    .first;

/// In every wide window the blocks of these texts stand one under another, like
/// on a phone.
Future<void> expectTogether(
  WidgetTester tester,
  String above,
  String below,
) async {
  final size = tester.view.physicalSize;

  for (final width in const [800.0, 1200.0, 1600.0, 1920.0]) {
    tester.view.physicalSize = Size(width, 1080);
    await tester.pump();

    final first = tester.getRect(blockOf(find.text(above)));
    final second = tester.getRect(blockOf(find.text(below)));
    final reason = '$below, $width wide';
    expect(second.left, closeTo(first.left, 0.01), reason: reason);
    expect(second.top, closeTo(first.bottom + 8, 0.01), reason: reason);
  }

  tester.view.physicalSize = size;
  await tester.pump();
}

/// The main button, with why it cannot be pressed above it, stands under the
/// [card], which is not in the first column.
void expectButtonUnder(WidgetTester tester, Finder card) {
  final last = tester.getRect(card);
  final button = tester.getRect(find.byType(FilledButton));
  final note = find.byType(ButtonNote);

  expect(last.left, greaterThan(366));
  expect(button.left, closeTo(last.left, 0.01));
  expect(button.width, closeTo(last.width.clamp(0, 480), 0.01));

  final first = note.evaluate().isEmpty ? button : tester.getRect(note);
  expect(first.left, closeTo(last.left, 0.01));
  expect(first.top, closeTo(last.bottom + 16, 0.01));
  expect(button.top, greaterThanOrEqualTo(first.top));
}

/// On a phone there is nothing between the title and the first card, and no gap
/// for it.
void expectFirstCardUnderTitle(WidgetTester tester) => expect(
  tester.getTopLeft(find.byType(AppCard).first).dy,
  closeTo(tester.getBottomLeft(find.byType(BackHeader)).dy + 8, 0.01),
);
