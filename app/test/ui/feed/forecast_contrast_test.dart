import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/payout/payout_screen.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';

/// A file of its own, without the real letters: the guideline takes the most
/// frequent dark colour for that of the text, and in thin letters that can be
/// the shade of an edge, which depends on the system.
void main() {
  for (final (language, size, textScale, brightness) in [
    ('ru', const Size(320, 568), 1.0, Brightness.light),
    ('ru', const Size(320, 568), 2.0, Brightness.dark),
    ('en', const Size(390, 844), 2.0, Brightness.light),
    ('ru', const Size(1440, 900), 1.0, Brightness.dark),
  ]) {
    testApp('the forecast can be read: $language, '
        '${size.width.round()}, x$textScale, ${brightness.name}', (
      tester,
      app,
    ) async {
      app.server
        ..addAccount('Card', minor: 98020)
        ..editFeed = (feed) => withForecast(feed, cautious: 2100, zeroFrom: 9);
      await app.show(
        size: size,
        textScale: textScale,
        brightness: brightness,
        locale: Locale(language),
      );
      await app.signIn();
      await app.waitFor(find.byType(PayoutRoad));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.ensureVisible(find.byType(PayoutRoad));
      await tester.pump();
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await app.tap(
        find
            .text(
              language == 'ru' ? 'Из чего складывается' : 'What it is made of',
            )
            .last,
      );
      await app.waitFor(find.byType(PayoutScreen));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
