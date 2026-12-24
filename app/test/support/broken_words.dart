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

/// The words and amounts on the screen that do not stand in one line.
Set<String> brokenWords(WidgetTester tester) {
  final broken = <String>{};

  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    final text = paragraph.text.toPlainText();

    // A name such as Europe/Berlin may go on in the next line.
    for (final word in RegExp(r'[^ \n/]+').allMatches(text)) {
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
      );
      if ({for (final box in boxes) box.top}.length > 1) broken.add(word[0]!);
    }
  }

  return broken;
}
