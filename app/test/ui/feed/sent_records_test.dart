import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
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
    // Each has its own time: on a busy machine all of them take long.
    for (var i = 1; i <= count; i++) {
      await app.waitUntil(() => app.server.applied.length >= i);
    }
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

  testApp('the sent records are gone with a new one', (tester, app) async {
    await record(tester, app, 1, const Duration(days: 31));
    await app.waitFor(find.text('1 record sent'));

    await app.goOffline();
    await openEntry(app);
    await type(tester, '5');
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('Provisional'));

    expect(find.text('1 record sent'), findsNothing);
  });

  for (final isBackFirst in [false, true]) {
    testApp('what was sent before the app was left is not counted: the app is '
        'back ${isBackFirst ? 'before' : 'after'} the answer', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      await app.goOffline();
      final data = app.session.data;
      await app.act(() async {
        for (var i = 0; i < 2; i++) {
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
      app.clock.advance(const Duration(days: 31));
      final answer = Completer<void>();
      final synced = Completer<void>();
      app.server
        ..syncHeld = synced.future
        ..beforeAnswer = (request) async {
          if (request == 'POST /v1/commands') await answer.future;
        }
        ..isOnline = true;
      await app.waitUntil(() => app.server.applied.length == 1);

      await app.act(() async {
        app.auth.pause();
        if (isBackFirst) app.auth.resume();
        await pumpEventQueue();
        answer.complete();
      });
      if (!isBackFirst) {
        // Joins the stop: everything of the old visit is over after it.
        await app.act(data.engine.stop);
        expect(data.sentAfterLongOffline.value, 0);
        await app.act(() async => app.auth.resume());
      }

      // The other one is of the new visit.
      await app.waitUntil(() => app.server.applied.length == 2);
      await app.act(data.engine.flush);
      expect(data.sentAfterLongOffline.value, 1);
      app.server.syncHeld = null;
      synced.complete();
    });
  }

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

  for (final language in ['ru', 'uk']) {
    testApp('the sent records on a small phone in a large font, $language', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      await record(tester, app, 40, const Duration(days: 31));
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 2400),
        textScale: 2,
        brightness: Brightness.dark,
      );

      await app.waitFor(find.text(texts.feedSent(40)));
      expect(brokenWords(tester), isEmpty);
      // The colours of a button change over some frames.
      await tester.pumpAndSettle();
      await expectContrast(tester, language);
    });
  }
}
