import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/feed/can_spend.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_app/src/ui/feed/forecast_chart.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../entry/entry_support.dart';

/// Presses "Discard" at the record [index] and in the question.
Future<void> discard(AppHarness app, {int index = 0}) async {
  await app.tap(find.text('Discard').at(index));
  await app.waitFor(find.text('Discard the record?'));
  await app.tap(find.text('Discard').last);
}

/// Another device was faster with the item of the review queue.
Future<void> reviewElsewhere(AppHarness app, String account) async {
  app.server.commandRefusal = ('alreadyReviewed', const {});
  final data = app.session.data;
  await app.act(
    () => data.record(
      RecordTransaction(
        data.newCommandId(),
        accountId: account,
        amount: Money(-3000, currencies['EUR']!),
        occurredAt: data.now(),
        intent: EntryIntent.everyday,
        replacesReviewItemId: account,
      ),
    ),
  );
  await app.waitFor(find.text('Already reviewed on another device'));
  app.server.commandRefusal = null;
}

void main() {
  /// Saves [amount]; the server refuses it with [code].
  Future<void> refuse(
    WidgetTester tester,
    AppHarness app,
    String amount, {
    String code = 'notFound',
    String shown = 'Not sent: the account',
    Future<void> Function(AppHarness app) open = openEntry,
  }) async {
    app.server.commandRefusal = (code, const {});
    await open(app);
    await type(tester, amount);
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining(shown));
    await tester.pumpAndSettle();
    app.server.commandRefusal = null;
  }

  testApp('AC-143: a reviewed record is shown without numbers and accounts', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    await reviewElsewhere(app, card);
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.text('Already reviewed on another device'), findsOneWidget);

    for (final row in app.server.accounts.values) {
      row['status'] = 'archived';
    }
    app.server.change();
    await app.waitFor(find.text('Add an account'));
    expect(find.text('Already reviewed on another device'), findsOneWidget);
  });

  testApp('AC-143: a refused record is shown until it is discarded', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');

    const reason = 'Not sent: the account was deleted or archived';
    const record =
        '-30.00, today 13:00, Card\nEnter the record again with another account.';
    expect(find.text(reason), findsOneWidget);
    expect(find.text(record), findsOneWidget);
    // Seen first, also on a small screen in a large font.
    expect(
      tester.getRect(find.text(reason)).bottom,
      lessThan(tester.getRect(find.byType(CanSpendBlock)).top),
    );
    expect(find.text('1,200.00 until payout'), findsOneWidget);

    // Another record is sent, and the refused one stays.
    await openEntry(app);
    await type(tester, '20');
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('1,180.00 until payout'));
    expect(find.text(reason), findsOneWidget);
    expect(app.server.applied, hasLength(1));

    // The account is gone here too.
    app.server.accounts.values.first['status'] = 'archived';
    app.server.change();
    await app.waitFor(
      find.text(
        '-30.00, today 13:00\nEnter the record again with another account.',
      ),
    );

    // It is the only copy, so it is asked first.
    await app.tap(find.text('Discard'));
    await app.waitFor(find.text('Discard the record?'));
    expect(find.text('-30.00, today 13:00'), findsOneWidget);
    await app.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(app.session.db.countUnsent), 1);
    expect(find.text(reason), findsOneWidget);

    await discard(app);
    await app.waitUntil(() => find.text(reason).evaluate().isEmpty);
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
  });

  testApp('AC-143: only the record that is discarded goes', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');
    await refuse(
      tester,
      app,
      '20',
      code: 'futureDate',
      shown: 'Not sent: 2 records',
    );
    await app.tap(find.text('Show the records'));
    expect(find.text('Discard'), findsNWidgets(2));

    await discard(app, index: 1);
    await app.waitUntil(() => find.text('Discard').evaluate().length == 1);
    await tester.pumpAndSettle();

    expect(find.textContaining('-30.00, today 13:00'), findsOneWidget);
    expect(find.textContaining('-20.00, today 13:00'), findsNothing);
    expect(find.textContaining('Not sent: 2'), findsNothing);
  });

  testApp('AC-143: each refused record has its reason', (tester, app) async {
    await openFeed(app);
    await refuse(
      tester,
      app,
      '1',
      code: 'futureDate',
      shown: 'Not sent: its time',
    );
    await refuse(
      tester,
      app,
      '965.8',
      code: 'invalidPayload',
      shown: 'Not sent: 2 records',
      open: openBalance,
    );
    await app.tap(find.text('Show the records'));
    await tester.pumpAndSettle();

    expect(find.text('Not sent: its time has not come yet'), findsOneWidget);
    expect(
      find.text('Not sent: the server has not accepted it'),
      findsOneWidget,
    );
    expect(
      find.text(
        '-1.00, today 13:00, Card\n'
        'Check the clock of this device and enter the record again.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Balance 965.80, today 13:00, Card\nEnter the record again.'),
      findsOneWidget,
    );
    expect(find.byType(WarningBlock), findsNWidgets(3));
  });

  testApp('AC-143: a balance of a deleted account is not entered again', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '900', open: openBalance);

    expect(find.text('Balance 900.00, today 13:00, Card'), findsOneWidget);
  });

  testApp('AC-143: a record that another device was faster with goes at once', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    await reviewElsewhere(app, card);

    expect(
      find.text(
        '-30.00, today 13:00, Card\nYou do not need to enter it again.',
      ),
      findsOneWidget,
    );
    final block = tester.widget<WarningBlock>(find.byType(WarningBlock));
    expect(block.tone, Tone.info);
    expect(find.textContaining('Not sent'), findsNothing);
    // Nothing has to be done, so the main number comes first.
    expect(
      tester.getRect(find.byType(WarningBlock)).top,
      greaterThan(tester.getRect(find.byType(CanSpendBlock)).bottom),
    );

    await app.tap(find.text('Discard'));
    await app.waitUntil(() => find.text('Discard').evaluate().isEmpty);
    expect(find.text('Discard the record?'), findsNothing);
    expect(find.byType(CanSpendBlock), findsOneWidget);
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
  });

  testApp('AC-143: several refused records are one block that opens', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    final (:card, cash: _, savings: _) = await openFeed(app);
    await refuse(tester, app, '1');
    await refuse(tester, app, '2', shown: 'Not sent: 2 records');
    await refuse(tester, app, '3', shown: 'Not sent: 3 records');
    await reviewElsewhere(app, card);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();

    // The one that was reviewed is not counted, and the number is seen.
    expect(find.text('Not sent: 3 records'), findsOneWidget);
    expect(find.textContaining('the account was deleted'), findsNothing);
    final number = tester.getRect(find.byType(MainNumber));
    expect(number.bottom, lessThan(tester.getRect(find.text('More')).top));

    final show = find.widgetWithText(TextButton, 'Show the records');
    expect(
      tester.getSemantics(show),
      isSemantics(
        label: 'Show the records',
        isButton: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    // By the keyboard alone.
    bool hasFocus(Finder label) =>
        Focus.of(tester.element(label)).hasPrimaryFocus;
    for (var i = 0; i < 20 && !hasFocus(find.text('Show the records')); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(find.textContaining('the account was deleted'), findsNWidgets(3));
    final hide = find.widgetWithText(TextButton, 'Hide the records');
    expect(
      tester.getSemantics(hide),
      isSemantics(
        label: 'Hide the records',
        hasExpandedState: true,
        isExpanded: true,
      ),
    );
    // The focus goes on to the first of them.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(hasFocus(find.text('Discard').first), isTrue);

    await app.tap(hide);
    await tester.pumpAndSettle();
    expect(find.textContaining('the account was deleted'), findsNothing);
    semantics.dispose();
  });

  testApp('AC-143: a refused record is shown without numbers and accounts', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.textContaining('Not sent: '), findsOneWidget);

    for (final row in app.server.accounts.values) {
      row['status'] = 'archived';
    }
    app.server.change();
    await app.waitFor(find.text('Add an account'));
    expect(find.textContaining('Not sent: '), findsOneWidget);
  });

  testApp(
    'AC-143: what was not sent, the number, what was sent and reviewed, in '
    'one column and in several',
    (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..editFeed = withForecast
        ..change();
      await app.waitFor(find.byType(PayoutRoad));
      await refuse(tester, app, '30');
      await reviewElsewhere(app, card);
      app.session.data.addSent(
        const FlushReport(sent: 40, failed: 0, wasLongOffline: true),
      );
      await app.waitFor(find.text('40 records sent'));

      final blocks = [
        find.textContaining('Not sent: the account'),
        find.byType(CanSpendBlock),
        find.text('40 records sent'),
        find.text('Already reviewed on another device'),
        find.byType(ForecastChart),
        find.byType(PayoutRoad),
      ];

      /// Each is under the one before it, or in a column after it. Gives how
      /// many columns there are.
      int expectOrder() {
        var columns = 1;
        for (var i = 1; i < blocks.length; i++) {
          final before = tester.getRect(blocks[i - 1]);
          final block = tester.getRect(blocks[i]);
          final isNext = block.left >= before.right;
          if (isNext) columns++;
          expect(
            isNext || block.top >= before.bottom,
            isTrue,
            reason: '${blocks[i]}',
          );
        }

        return columns;
      }

      expect(expectOrder(), 1);

      tester.view.physicalSize = const Size(1440, 900);
      await tester.pumpAndSettle();
      expect(expectOrder(), greaterThan(1));
    },
  );

  for (final language in ['ru', 'uk']) {
    testApp('several refused records in a large font, $language', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      await openFeed(app);
      await refuse(tester, app, '1');
      await refuse(tester, app, '2', shown: 'Not sent: 2 records');
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 2400),
        textScale: 2,
      );
      await app.waitFor(find.text(texts.feedRefusedCount(2)));
      await app.tap(find.text(texts.feedRefusedCount(2)));
      await tester.pumpAndSettle();

      expect(find.text(texts.feedDiscard), findsNWidgets(2));
      expect(brokenWords(tester), isEmpty);
      await expectContrast(tester, language);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });
  }

  for (final language in ['ru', 'uk']) {
    testApp('a refused record on a small phone in a large font, $language', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      await openFeed(app);
      await refuse(tester, app, '30');
      final semantics = tester.ensureSemantics();
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 2400),
        textScale: 2,
        brightness: Brightness.dark,
      );
      await app.waitFor(find.text(texts.feedRefused(texts.feedRefusedAccount)));
      final today = texts.todayAt(DateTime(2026, 12, 24, 13));
      final record = '-30,00, $today, Card';

      expect(
        find.text('$record\n${texts.feedRefusedAccountText}'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(texts.feedDiscardOf('-30,00')),
        findsOneWidget,
      );
      // The colours of a button change over some frames.
      await tester.pumpAndSettle();
      await expectContrast(tester, language);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));

      await app.tap(find.text(texts.feedDiscard));
      await app.waitFor(find.text(record));
      expect(brokenWords(tester), isEmpty);
      await expectContrast(tester, language);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      semantics.dispose();
    });
  }
}
