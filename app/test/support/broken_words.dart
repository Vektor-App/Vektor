import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The real letters: those of the test font are wider.
Future<void> loadNunito(WidgetTester tester) => tester.runAsync<void>(
  () => (FontLoader(
    'Nunito',
  )..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load(),
);

/// The words and amounts on the screen that do not stand in one line, or are cut
/// off at the sides.
Set<String> brokenWords(WidgetTester tester) {
  final broken = <String>{};

  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    final text = paragraph.text.toPlainText();

    // A name such as Europe/Berlin may go on in the next line, and so may one
    // with a zero-width space.
    for (final word in RegExp('[^ \\n/\u200B]+').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      if ({for (final box in boxes) box.top}.length > 1) broken.add(word[0]!);
    }
  }

  for (final box in find.byType(FittedBox).evaluate()) {
    final text = find.descendant(
      of: find.byElementPredicate((element) => element == box),
      matching: find.byType(Text),
    );
    final Rect(:left, :right) = tester.getRect(text);
    final area = tester.getRect(
      find.byElementPredicate((element) => element == box),
    );
    if (left < area.left - 0.1 || right > area.right + 0.1) {
      broken.add(tester.widget<Text>(text).data!);
    }
  }

  return broken;
}
