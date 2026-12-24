import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart';

void main() {
  /// Makes [count] records without a connection, which is back after [offline].
  Future<void> record(
    WidgetTester tester,
    AppHarness app,
    int count,
    Duration offline,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    await app.goOffline();
    final data = app.session.data;
    await app.act(() async {
      for (var i = 0; i < count; i++) {
        await data.record(
          RecordTransaction(
            data.newCommandId(),
            accountId: card,
            amount: Money(-100, currencies['EUR']!),
            occurredAt: data.now(),
            intent: EntryIntent.everyday,
          ),
        );
      }
    });
    app.clock.advance(offline);
    app.server.isOnline = true;
    await app.waitUntil(() => app.server.applied.length == count);
    await app.waitUntil(
      () => find.textContaining('Provisional').evaluate().isEmpty,
    );
  }

  testApp('AC-135: after 31 days without a connection it says how many records '
      'were sent, until the app is left', (tester, app) async {
    await record(tester, app, 40, const Duration(days: 31));

    await app.waitFor(find.text('40 records sent'));
    app.server.change();
    await tester.pumpAndSettle();
    expect(find.text('40 records sent'), findsOneWidget);

    await app.act(() async => app.auth.pause());
    await app.act(() async => app.auth.resume());
    await tester.pumpAndSettle();
    expect(find.text('40 records sent'), findsNothing);
  });

  for (final days in [30, 2]) {
    testApp('AC-167, AC-135: after $days days it says nothing', (
      tester,
      app,
    ) async {
      await record(tester, app, 1, Duration(days: days));
      await app.act(() async {});
      await tester.pumpAndSettle();

      expect(find.textContaining('sent'), findsNothing);
    });
  }

  testApp('the sent records are also there without accounts and numbers', (
    tester,
    app,
  ) async {
    await record(tester, app, 1, const Duration(days: 31));
    await app.waitFor(find.text('1 record sent'));

    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.text('1 record sent'), findsOneWidget);

    for (final row in app.server.accounts.values) {
      row['status'] = 'archived';
    }
    app.server.change();
    await app.waitFor(find.text('Add an account'));
    expect(find.text('1 record sent'), findsOneWidget);
  });

  testApp('the sent records in Russian, on a small phone, in a large font', (
    tester,
    app,
  ) async {
    await record(tester, app, 40, const Duration(days: 31));
    await loadNunito(tester);
    await app.show(
      locale: const Locale('ru'),
      size: const Size(320, 2400),
      textScale: 2,
      brightness: Brightness.dark,
    );

    await app.waitFor(find.text('Отправлено 40 записей'));
    expect(brokenWords(tester), isEmpty);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  });
}
