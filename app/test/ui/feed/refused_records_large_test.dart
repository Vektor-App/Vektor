import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/feed/can_spend.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../entry/entry_support.dart';

void main() {
  for (final language in ['ru', 'uk']) {
    testApp('AC-143: in a large font several refused records are one line, and '
        'the number of a delayed payout is seen, $language', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      await openFeed(app);
      app.server
        ..editFeed = ((feed) => withForecast(feed, delayed: true))
        ..change();
      await app.waitFor(find.text('Payout delayed'));
      app.server.commandRefusal = ('notFound', const {});
      for (final amount in ['1', '2']) {
        await openEntry(app);
        await type(tester, amount);
        await app.tap(find.text('Save'));
        await app.waitFor(find.textContaining('Not sent'));
        await tester.pumpAndSettle();
      }
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 640),
        textScale: 2,
      );
      final refused = texts.feedRefusedCount(2);
      final title = find.text(refused);
      await app.waitFor(title);
      // From the top: it was scrolled to press the button.
      await tester.dragFrom(const Offset(160, 300), const Offset(0, 1000));
      await tester.pumpAndSettle();

      // Far below the edge it is not even built.
      expect(find.byType(MainNumber).hitTestable(), findsOneWidget);
      expect(
        tester.getRect(find.byType(MainNumber)).bottom,
        lessThan(tester.getRect(find.text(texts.more)).top),
      );
      final semantics = tester.ensureSemantics();
      final line = find.ancestor(of: title, matching: find.byType(TextButton));
      void expectState({required bool isOpen}) => expect(
        tester.getSemantics(line),
        isSemantics(
          label: refused,
          isButton: true,
          hasExpandedState: true,
          isExpanded: isOpen,
        ),
      );
      expectState(isOpen: false);
      expect(brokenWords(tester), isEmpty);

      await app.tap(title);
      await tester.pumpAndSettle();
      expectState(isOpen: true);
      expect(find.text(texts.feedDiscard), findsNWidgets(2));

      await app.tap(title);
      await tester.pumpAndSettle();
      expect(find.text(texts.feedDiscard), findsNothing);
      semantics.dispose();
    });
  }
}
