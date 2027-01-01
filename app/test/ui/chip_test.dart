import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/palettes.dart';

import '../support/broken_words.dart';

/// With the real letters, so it has a file of its own.
void main() {
  testWidgets('Chip in a large font goes on in the next line', (tester) async {
    await loadNunito(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    Future<double> height(String label) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.warmRoad.light,
          // As wide as a card on a phone of 320.
          home: Center(
            child: SizedBox(
              width: 252,
              child: Wrap(
                children: [Chip(label: label, isSelected: false, onTap: () {})],
              ),
            ),
          ),
        ),
      );

      return tester.getRect(find.text(label)).height;
    }

    final line = await height('Раз в год');

    // The letters stay as large.
    expect(await height('Once every few periods'), line * 2);
    expect(await height('Раз в несколько периодов'), line * 3);
    expect(brokenWords(tester), isEmpty);
  });
}
