import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/history/record_summary.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../entry/entry_support.dart';

void main() {
  // A new one each time: a used one cannot describe what has gone.
  Finder apart() => find.text('Take apart');

  /// An expense entered by hand as 36.00, which the bank has posted as 38.40.
  ({String first, String later}) addJoined(
    AppHarness app,
    String card, {
    Assignment? purpose,
  }) {
    final server = app.server;
    final first = server.addTransaction(
      card,
      -3840,
      at: '2026-12-22T16:40:00.000Z',
      on: '2026-12-22',
      columns: {'own_amount': -3600},
    );
    final later = server.addTransaction(
      card,
      -3840,
      at: '2026-12-23T10:05:00.000Z',
      on: '2026-12-23',
      columns: {
        'source': 'notification',
        'merchant': 'Bakery',
        'merged_into': first,
      },
    );
    final item = server.addDuplicate(later, first, purpose: purpose);
    server.reviewItems[item]!['status'] = 'reviewed';

    return (first: first, later: later);
  }

  /// The page of the one that counts.
  Future<void> openPage(AppHarness app, String card) async {
    await app.tap(find.text(card));
    await app.waitFor(find.widgetWithText(TransactionLine, 'Bakery'));
    await app.tap(find.widgetWithText(TransactionLine, 'Bakery'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.settle();
  }

  Future<({String first, String later})> openJoined(
    AppHarness app, {
    Assignment? purpose,
  }) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final joined = addJoined(app, card, purpose: purpose);
    app.server.change();
    await openPage(app, 'Card');
    await app.waitFor(apart());

    return joined;
  }

  testApp('shows what it was made of, and takes it apart', (tester, app) async {
    final (first: _, :later) = await openJoined(
      app,
      purpose: const LargeOther(),
    );

    expect(find.text('by hand and notification'), findsOneWidget);
    expect(find.text('What it is made of'), findsOneWidget);
    expect(find.text('Card · Dec 22, 17:40'), findsOneWidget);
    expect(find.text('-36.00'), findsOneWidget);
    expect(find.text('Card · Dec 23, 11:05'), findsOneWidget);
    expect(find.text('notification, other large'), findsOneWidget);
    final warning = find.text(
      'It counts once. If you take it apart, both count, each for what it was '
      'before. If that is not possible any more, the second one waits in the '
      'review. They cannot be merged again.',
    );
    expect(
      tester.getRect(warning).bottom,
      lessThan(tester.getRect(apart()).top),
    );
    expect(
      tester.getRect(warning).top,
      greaterThan(tester.getRect(find.text('-38.40').last).bottom),
    );

    await app.tap(apart());
    await app.waitFor(find.text('-38.40: two transactions'));

    expect(app.server.applied.last['type'], 'unmerge');
    expect(app.server.applied.last['payload'], {'transactionId': later});
    expect(
      find.text(
        'Both count. '
        'The second one: Bakery (Dec 23, 11:05).',
      ),
      findsOneWidget,
    );
    expect(apart(), findsNothing);

    await app.tap(find.text('Open the second one'));
    await app.waitFor(find.text('Bakery'));
    expect(find.text('-38.40'), findsOneWidget);
  });

  testApp('the other one can wait in the review then', (tester, app) async {
    final (first: _, :later) = await openJoined(app);
    app.server.addToReview(later);

    await app.tap(apart());
    await app.waitFor(find.text('-38.40: two transactions'));

    await app.waitFor(
      find.text(
        'The second one waits for your answer in the review: Bakery '
        '(Dec 23, 11:05).',
      ),
    );
    expect(find.text('Open the second one'), findsOneWidget);
  });

  testApp('the other one can be a possible duplicate again', (
    tester,
    app,
  ) async {
    final (first: _, :later) = await openJoined(app);
    final other = app.server.addTransaction(
      app.server.transactions[later]!['account_id']! as String,
      -3840,
    );
    app.server.addDuplicate(later, other);

    await app.tap(apart());
    await app.waitFor(find.text('-38.40: two transactions'));

    expect(
      find.textContaining('waits for your answer in the review: Bakery'),
      findsOneWidget,
    );
    // It has no page until then.
    expect(find.text('Open the second one'), findsNothing);
  });

  testApp('its meaning can be changed while it is joined', (tester, app) async {
    await openJoined(app);

    expect(find.text('Change what it was'), findsOneWidget);
  });

  testApp('a lost answer is no error when it is here after all', (
    tester,
    app,
  ) async {
    await openJoined(app);
    final sync = Completer<void>();
    app.server
      ..losesAnswerTo = 'POST /v1/commands'
      ..syncHeld = sync.future;

    await app.tap(apart());
    await app.waitFor(find.text('Server unavailable'));

    sync.complete();
    app.server.syncHeld = null;
    app.server.change();
    await app.waitFor(find.text('-38.40: two transactions'));
    expect(find.byType(RefusalBlock), findsNothing);
  });

  testApp('the refusal of a lost answer goes also when others are left', (
    tester,
    app,
  ) async {
    final (:first, later: _) = await openJoined(app);
    app.server
      ..addTransaction(
        app.server.transactions[first]!['account_id']! as String,
        -3840,
        columns: {'merged_into': first, 'source': 'statement'},
      )
      ..change();
    await app.waitUntil(() => apart().evaluate().length == 2);
    // Said once, above the first button.
    expect(find.textContaining('cannot be merged again'), findsOneWidget);
    final sync = Completer<void>();
    app.server
      ..losesAnswerTo = 'POST /v1/commands'
      ..syncHeld = sync.future;
    await app.tap(apart().first);
    await app.waitFor(find.text('Server unavailable'));

    sync.complete();
    app.server.syncHeld = null;
    app.server.change();
    await app.waitUntil(() => apart().evaluate().length == 1);
    await app.settle();

    expect(find.text('Server unavailable'), findsNothing);
  });

  testApp('taken apart on another device, it is no error', (tester, app) async {
    final (first: _, :later) = await openJoined(app);
    app.server.transactions[later]!['merged_into'] = null;

    await app.tap(apart());
    await app.settle();
    expect(find.byType(RefusalBlock), findsNothing);
    // Nothing waits for its change.
    expect(apart(), findsOneWidget);
    app.server.change();
    await app.waitFor(find.text('-38.40: two transactions'));
  });

  testApp('without a connection it cannot be taken apart', (tester, app) async {
    await openJoined(app);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Take apart'))
          .enabled,
      isFalse,
    );
  });

  for (final (code, text) in [
    ('splitMismatch', 'It has already moved money'),
    ('closedPeriodsNotRewritten', 'A closed period is counted with it'),
  ]) {
    testApp('a refusal is explained: $code', (tester, app) async {
      await openJoined(app);
      app.server.commandRefusal = (code, const {});

      await app.tap(apart());
      await app.waitFor(find.textContaining(text));

      expect(apart(), findsOneWidget);
    });
  }

  testApp('the answer is in view and the keyboard goes on from it', (
    tester,
    app,
  ) async {
    await openJoined(app);
    tester.view.physicalSize = const Size(390, 420);
    await tester.pumpAndSettle();

    await app.tap(apart());
    await app.waitFor(find.text('-38.40: two transactions'));
    await app.settle();
    await tester.pumpAndSettle();

    final done = tester.getRect(find.text('-38.40: two transactions'));
    expect(done.top, greaterThanOrEqualTo(0));
    expect(done.bottom, lessThan(420));
    final focused = FocusManager.instance.primaryFocus!.rect;
    expect(focused.contains(done.center), isTrue);
    expect(focused.height, lessThan(300));
  });

  for (final (language, brightness) in [
    ('ru', Brightness.light),
    ('ru', Brightness.dark),
    ('uk', Brightness.light),
  ]) {
    testApp('it can be read and touched: $language, ${brightness.name}', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      await loadNunito(tester);
      addJoined(app, app.server.addAccount('Карта', minor: 100000));
      app.server.editFeed = regular;
      await app.show(
        locale: Locale(language),
        size: const Size(320, 3000),
        textScale: 2,
        brightness: brightness,
      );
      await app.signIn();
      await openPage(app, 'Карта');
      await app.waitFor(
        find.text(lookupAppLocalizations(Locale(language)).duplicateSeparate),
      );

      expect(brokenWords(tester), isEmpty);
      for (final guideline in [
        textContrastGuideline,
        labeledTapTargetGuideline,
        iOSTapTargetGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline));
      }
      final records = find.byType(RecordSummary);
      expectReadable(
        tester,
        records,
        Theme.of(tester.element(records.first)).colorScheme.surface,
      );
      semantics.dispose();
    });
  }
}
