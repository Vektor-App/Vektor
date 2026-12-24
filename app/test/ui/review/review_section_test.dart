import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import 'review_support.dart';

const _command = 'POST /v1/commands';

void main() {
  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  /// The card with [amount], or what is in it.
  Finder card(String amount, [String? text]) {
    final whole = find.ancestor(
      of: find.text(amount),
      matching: find.byType(AppCard),
    );

    return text == null
        ? whole
        : find.descendant(of: whole, matching: find.text(text));
  }

  /// The last decision is made: the next one can be.
  Future<void> waitForChoices(AppHarness app) => app.waitUntil(
    () =>
        find.text('Saving').evaluate().isEmpty &&
        app.tester
            .widgetList<TextButton>(
              find.descendant(
                of: find.byType(AppCard),
                matching: find.byType(TextButton),
              ),
            )
            .every((button) => button.enabled),
  );

  /// What a screen reader is told about [finder].
  SemanticsData read(WidgetTester tester, Finder finder) =>
      tester.getSemantics(finder).getSemanticsData();

  testApp('S-15a there is nothing to review', (tester, app) async {
    await openFeed(app);
    await openReviewTab(app);

    await app.waitFor(find.text('Nothing to review'));
    expect(
      find.text('Large and unclear transactions will appear here.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byType(Badge).evaluate().where(_isShown), isEmpty);
  });

  testApp('what waits, the last one first', (tester, app) async {
    await openReview(app);

    final tops = [
      for (final amount in ['-500.00', '+320.00', '-240.00'])
        tester.getTopLeft(find.text(amount)).dy,
    ];
    expect(tops, [...tops]..sort());

    for (final (amount, name, note) in [
      ('-500.00', 'Not accounted for', 'Card · Today, 11:00'),
      ('+320.00', 'Income', 'Card · Dec 23, 11:05'),
      ('-240.00', 'Expense', 'Card · Dec 22, 17:40'),
    ]) {
      expect(card(amount, name), findsOneWidget, reason: amount);
      expect(card(amount, note), findsOneWidget, reason: amount);
      expect(card(amount, 'Mark as everyday'), findsOneWidget, reason: amount);
    }

    expect(card('-240.00', 'Keep as large'), findsOneWidget);
    expect(card('-500.00', 'Keep as large'), findsOneWidget);
    expect(card('+320.00', 'Keep as large'), findsNothing);
    expect(card('+320.00', 'Other income'), findsOneWidget);
  });

  testApp('a difference says where it is from and has no edit', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final server = app.server;

    for (final (minor, amount, text) in [
      (-50000, '-500.00', 'The balance is lower than the app counted.'),
      (70000, '+700.00', 'The balance is higher than the app counted.'),
    ]) {
      final id = server.addTransaction(
        card,
        minor,
        columns: {'kind': 'discrepancy', 'remaining': minor},
      );
      server
        ..addToReview(id, kind: 'discrepancy')
        ..change();
      await openReviewTab(app);
      await app.waitFor(find.text(amount));

      expect(find.text(text), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      server.review(id, const Everyday());
    }
  });

  group('a decision', () {
    for (final (name, amount, action, type, done) in [
      (
        'everyday',
        '-240.00',
        'Mark as everyday',
        'markEveryday',
        '-240.00: marked as everyday',
      ),
      ('large', '-240.00', 'Keep as large', 'assign', '-240.00: kept as large'),
      (
        'other income',
        '+320.00',
        'Other income',
        'assign',
        '+320.00: other income',
      ),
      (
        'large, of a difference',
        '-500.00',
        'Keep as large',
        'assign',
        '-500.00: kept as large',
      ),
    ]) {
      testApp('"$name" is sent and takes the card away', (tester, app) async {
        final semantics = tester.ensureSemantics();
        final waiting = await openReview(app);

        await app.tap(card(amount, action));
        await app.waitFor(find.text(done));

        expect(app.server.applied.single['type'], type);
        expect(payload(app), switch (name) {
          'everyday' => {'reviewItemId': waiting.expenseItem},
          'other income' => {
            'transactionId': waiting.inflow,
            'assignment': {'type': 'otherIncome'},
            'expectStatus': 'waiting',
          },
          'large' => {
            'transactionId': waiting.expense,
            'assignment': {'type': 'largeOther'},
            'expectStatus': 'waiting',
          },
          _ => {
            'transactionId': waiting.missing,
            'assignment': {'type': 'largeOther'},
            'expectStatus': 'waiting',
          },
        });
        expect(find.text(amount), findsNothing);
        expect(find.text('2 things to review'), findsOneWidget);
        expect(
          read(tester, find.text(done)).flagsCollection.isLiveRegion,
          isTrue,
        );
        semantics.dispose();
      });
    }

    testApp('is seen on a small phone, also of the last item', (
      tester,
      app,
    ) async {
      await openReview(app);
      tester.view.physicalSize = const Size(320, 480);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();

      for (final (amount, done) in [
        ('-240.00', '-240.00: kept as large'),
        ('-500.00', '-500.00: kept as large'),
      ]) {
        await app.tap(card(amount, 'Keep as large'));
        await app.waitFor(find.text(done));
        await waitForChoices(app);
        expect(find.text(done).hitTestable(), findsOneWidget);
      }

      await app.tap(card('+320.00', 'Other income'));
      await app.waitFor(find.text('Nothing to review'));
      expect(find.text('+320.00: other income').hitTestable(), findsOneWidget);
    });

    testApp('runs one at a time', (tester, app) async {
      final answer = Completer<void>();
      await openReview(app);
      app.server.before = (request) =>
          request == _command ? answer.future : Future.value();

      await app.tap(card('-240.00', 'Mark as everyday'));
      expect(card('-240.00', 'Saving'), findsOneWidget);

      for (final button in tester.widgetList<TextButton>(
        find.descendant(
          of: find.byType(AppCard),
          matching: find.byType(TextButton),
        ),
      )) {
        expect(button.enabled, isFalse);
      }

      answer.complete();
      await app.waitFor(find.text('-240.00: marked as everyday'));
      expect(app.server.applied, hasLength(1));
    });

    testApp('S-15b that another device has made first is not an error', (
      tester,
      app,
    ) async {
      final waiting = await openReview(app);
      // The app does not know it yet.
      app.server.review(waiting.expense, const Everyday());

      await app.tap(card('-240.00', 'Keep as large'));
      await app.settle();
      expect(app.server.applied, isEmpty);
      expect(find.byType(WarningBlock), findsNothing);

      app.server.change();
      await app.waitFor(
        find.text('-240.00: already reviewed on another device'),
      );
      // What it is now.
      expect(find.text('everyday'), findsOneWidget);
    });

    testApp('of what another device has deleted is not an error', (
      tester,
      app,
    ) async {
      await openReview(app);
      app.server.commandRefusal = ('notFound', const {});

      await app.tap(card('-240.00', 'Mark as everyday'));
      await app.settle();

      expect(find.byType(WarningBlock), findsNothing);
    });

    testApp('whose answer was lost can be repeated', (tester, app) async {
      final sync = Completer<void>();
      await openReview(app);
      app.server
        ..losesAnswerTo = _command
        ..syncHeld = sync.future;

      await app.tap(card('-240.00', 'Keep as large'));
      await app.waitFor(find.text('Server unavailable'));
      expect(card('-240.00', 'Server unavailable'), findsOneWidget);
      expect(find.text('Server unavailable').hitTestable(), findsOneWidget);
      sync.complete();

      await app.waitFor(find.text('-240.00: kept as large'));
      expect(find.text('Server unavailable'), findsNothing);
      expect(app.server.applied, hasLength(1));
    });

    testApp('goes on with the keyboard from where it was', (tester, app) async {
      await openReview(app);
      String? focused() {
        final context = FocusManager.instance.primaryFocus!.context!;
        final texts = find.descendant(
          of: find.byElementPredicate((element) => element == context),
          matching: find.byType(Text),
        );

        return texts.evaluate().isEmpty
            ? null
            : tester.widget<Text>(texts.first).data;
      }

      Future<void> tab() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      // The first card, a difference.
      for (var i = 0; i < 20 && focused() != 'Mark as everyday'; i++) {
        await tab();
      }
      await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));
      await app.waitFor(find.text('-500.00: marked as everyday'));
      await waitForChoices(app);
      await tab();

      expect(focused(), 'Mark as everyday');
      expect(
        tester
            .getRect(card('+320.00'))
            .contains(
              tester.getCenter(
                find.byElementPredicate(
                  (element) =>
                      element == FocusManager.instance.primaryFocus!.context,
                ),
              ),
            ),
        isTrue,
      );
    });
  });

  testApp('a record from this device is corrected and still waits', (
    tester,
    app,
  ) async {
    await openReview(app);

    expect(find.text('Edit'), findsNWidgets(2));
    await app.tap(card('-240.00', 'Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.waitFor(find.byType(TextField));
    await tester.enterText(find.byType(TextField), '260');
    await tester.pump();
    await app.tap(find.text('Save'));

    await app.waitFor(card('-260.00', 'Mark as everyday'));
    expect(find.byType(EditTransactionScreen), findsNothing);
    expect(find.text('3 things to review'), findsOneWidget);
  });

  testApp('without a connection the queue can only be read', (
    tester,
    app,
  ) async {
    await openReview(app);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(
      find.text(
        'You can look, choices are available when the connection is back.',
      ),
      findsOneWidget,
    );
    expect(find.text('Data as of today 13:00'), findsOneWidget);
    for (final amount in ['-500.00', '+320.00', '-240.00']) {
      expect(find.text(amount), findsOneWidget);
    }
    for (final action in ['Mark as everyday', 'Keep as large', 'Edit']) {
      expect(find.text(action), findsNothing);
    }

    await app.goOnline();
    await app.waitFor(find.text('Mark as everyday'));
    expect(find.text('Server connection needed'), findsNothing);
  });

  testApp('what is not sent yet is not called "nothing"', (tester, app) async {
    await openFeed(app);
    await app.goOffline();
    await openEntry(app);
    await tester.enterText(find.byType(TextField), '240');
    await tester.pump();
    await app.tap(find.text('Review later'));
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('You can spend'));

    await openReviewTab(app);
    await app.waitFor(find.text('Not everything is sent yet'));
    expect(find.text('Nothing to review'), findsNothing);

    await app.goOnline();
    await app.waitFor(find.text('1 thing to review'));
    expect(find.text('Not everything is sent yet'), findsNothing);
  });

  group('the number at the section', () {
    Badge badge(WidgetTester tester) => tester
        .widgetList<Badge>(find.byType(Badge))
        .singleWhere((badge) => badge.isLabelVisible);

    testApp('is that of the list and is read aloud', (tester, app) async {
      final semantics = tester.ensureSemantics();
      final waiting = await openReview(app);
      // Not one of the queue: the user has said "everyday".
      app.server
        ..addTransaction(waiting.card, -90000)
        ..change();

      for (final size in const [Size(390, 844), Size(1440, 900)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byWidget(badge(tester)),
            matching: find.text('3'),
          ),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel('Review, 3 things to review'),
          findsOneWidget,
        );
      }

      await app.tap(card('-240.00', 'Mark as everyday'));
      await app.waitFor(find.text('2 things to review'));
      expect(
        find.descendant(
          of: find.byWidget(badge(tester)),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testApp('is there on every section', (tester, app) async {
      await openReview(app);
      await app.tap(find.text('More').last);

      expect(
        find.descendant(
          of: find.byWidget(badge(tester)),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
    });
  });

  testApp('the button of the feed leads to the queue', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server.editFeed = (feed) {
      final next = regular(feed);

      return FeedView(
        rev: next.rev,
        computedFor: next.computedFor,
        canSpend: next.canSpend,
        current: CurrentPeriodView(
          kind: next.current.kind,
          start: next.current.start,
          balances: next.current.balances,
          reviewCount: 3,
        ),
      );
    };
    addWaiting(app, card);
    app.server.change();
    await app.waitFor(find.text('3 things to review'));

    await app.tap(find.text('3 things to review'));

    await app.waitFor(find.text('Keep as large'));
  });

  testApp('the buttons of the cards are told apart by ear', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await openReview(app);

    for (final label in [
      'Mark as everyday, -500.00',
      'Keep as large, -500.00',
      'Other income, +320.00',
      'Edit, -240.00',
    ]) {
      expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
    }

    final title = read(tester, find.text('Expense'));
    expect(title.flagsCollection.isHeader, isTrue);
    expect(title.label, contains('Card · Dec 22, 17:40'));
    expect(title.label, contains('-240.00'));
    semantics.dispose();
  });

  testApp('the history remembers what the purpose was', (tester, app) async {
    final waiting = await openReview(app);
    app.server
      ..correct(waiting.expense, 'assignment', null, {'type': 'largeOther'})
      ..correct(
        waiting.expense,
        'assignment',
        {'type': 'largeOther'},
        {'type': 'everyday'},
      )
      ..correct(waiting.inflow, 'assignment', null, {'type': 'otherIncome'})
      ..review(waiting.inflow, const OtherIncome())
      ..change();
    await app.tap(find.byIcon(Icons.notes_rounded));
    await app.waitFor(find.text('Card'));
    await app.tap(find.text('Card').last);
    await app.waitFor(find.byType(HistoryScreen));

    await app.tap(find.text('-240.00'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('Purpose changed'));
    expect(find.text('Purpose changed'), findsNWidgets(2));
    expect(find.textContaining('to review'), findsWidgets);
    expect(find.textContaining('other large'), findsWidgets);
    expect(find.textContaining('everyday'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await app.tap(find.text('+320.00'));
    await app.waitFor(find.text('Purpose changed'));
    // What it is, and what it became.
    expect(find.textContaining('other income'), findsNWidgets(2));
  });
}

bool _isShown(Element element) => (element.widget as Badge).isLabelVisible;
