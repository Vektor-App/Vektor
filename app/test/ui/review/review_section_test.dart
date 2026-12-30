import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/review/decided_card.dart';
import 'package:vektor_app/src/ui/review/review_card.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import 'review_support.dart';

const _command = 'POST /v1/commands';

void main() {
  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  final anyCard = find.byWidgetPredicate(
    (widget) => widget is ReviewCard || widget is DecidedCard,
  );

  /// The card with [amount], also decided, or what is in it.
  Finder card(String amount, [String? text]) {
    final whole = find.ancestor(
      of: find.textContaining(RegExp('^${RegExp.escape(amount)}(:|\$)')),
      matching: anyCard,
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
              find.descendant(of: anyCard, matching: find.byType(TextButton)),
            )
            .every((button) => button.enabled),
  );

  /// The first text of the control that has the keyboard focus.
  String? focused(WidgetTester tester) {
    final context = FocusManager.instance.primaryFocus!.context!;
    final texts = find.descendant(
      of: find.byElementPredicate((element) => element == context),
      matching: find.byType(Text),
    );

    return texts.evaluate().isEmpty
        ? null
        : tester.widget<Text>(texts.first).data;
  }

  Future<void> tab(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }

  /// The focus is on the card, or on something in it.
  bool isFocusIn(WidgetTester tester, String amount) => tester
      .getRect(card(amount))
      .contains(FocusManager.instance.primaryFocus!.rect.center);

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

    expect(card('-240.00', 'Other large'), findsOneWidget);
    expect(card('-500.00', 'Other large'), findsOneWidget);
    expect(card('+320.00', 'Other large'), findsNothing);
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

  testApp('S-7g a transfer between own accounts is no spending', (
    tester,
    app,
  ) async {
    final (:card, cash: _, :savings) = await openFeed(app);
    final server = app.server;
    const columns = {
      'kind': 'large',
      'transfer_id': '00000000-0000-4000-b009-000000000001',
    };
    server.addTransaction(savings, 50000, columns: columns);
    final debit = server.addTransaction(card, -50000, columns: columns);
    server
      ..addToReview(debit)
      ..change();
    await openReviewTab(app);
    await app.waitFor(find.text('-500.00'));

    expect(
      find.text(
        'It is a transfer between your own accounts: it is neither spending '
        'nor income.',
      ),
      findsOneWidget,
    );
    expect(find.text('Mark as everyday'), findsNothing);
    expect(find.text('Other large'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);

    await app.tap(find.text('Keep as a transfer'));
    await app.waitFor(find.text('-500.00: a transfer between your accounts'));

    expect(server.applied.single['type'], 'assign');
    expect(payload(app), {
      'transactionId': debit,
      'assignment': {'type': 'ownTransfer'},
      'expectStatus': 'waiting',
    });
    expect(find.text('Undo'), findsNothing);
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
      ('large', '-240.00', 'Other large', 'assign', '-240.00: other large'),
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
        'Other large',
        'assign',
        '-500.00: other large',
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
        expect(card(amount, action), findsNothing);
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
        ('-240.00', '-240.00: other large'),
        ('-500.00', '-500.00: other large'),
      ]) {
        await app.tap(card(amount, 'Other large'));
        await app.waitFor(find.text(done));
        await waitForChoices(app);
        expect(find.text(done).hitTestable(), findsOneWidget);
      }

      await app.tap(card('+320.00', 'Other income'));
      await app.waitFor(find.text('Nothing to review'));
      await waitForChoices(app);
      expect(find.text('Nothing to review').hitTestable(), findsOneWidget);
    });

    testApp('runs one at a time, until its card is the line', (
      tester,
      app,
    ) async {
      final answer = Completer<void>();
      final sync = Completer<void>();
      await openReview(app);
      await app.tap(card('-240.00', 'Other large'));
      await app.waitFor(card('-240.00', 'Undo'));
      await waitForChoices(app);
      app.server
        ..syncHeld = sync.future
        ..before = (request) =>
            request == _command ? answer.future : Future.value();
      Iterable<TextButton> buttons() => tester.widgetList<TextButton>(
        find.descendant(of: anyCard, matching: find.byType(TextButton)),
      );
      Future<void> tapOthers() async {
        expect(card('-500.00', 'Saving'), findsOneWidget);
        expect(buttons().where((button) => button.enabled), isEmpty);

        for (final (amount, action) in [
          ('-500.00', 'Other large'),
          ('+320.00', 'Mark as everyday'),
          ('-240.00', 'Undo'),
        ]) {
          await app.act(
            () => tester.tap(card(amount, action), warnIfMissed: false),
          );
        }
      }

      await app.tap(card('-500.00', 'Mark as everyday'));
      await tapOthers();
      answer.complete();
      await app.waitUntil(() => app.server.applied.length > 1);
      await app.settle();
      // The change is not here yet.
      await tapOthers();
      sync.complete();

      for (
        var i = 0;
        i < 200 && card('-500.00', 'Undo').evaluate().isEmpty;
        i++
      ) {
        expect(buttons().where((button) => button.enabled), isEmpty);
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }

      expect(card('-500.00', 'Undo'), findsOneWidget);
      await waitForChoices(app);
      expect(app.server.applied, hasLength(2));
    });

    testApp('S-15b that another device has made first is not an error', (
      tester,
      app,
    ) async {
      final waiting = await openReview(app);
      // The app does not know it yet.
      app.server.review(waiting.expense, const Everyday());

      await app.tap(card('-240.00', 'Other large'));
      await app.settle();
      expect(app.server.applied, isEmpty);
      expect(find.byType(WarningBlock), findsNothing);

      app.server.change();
      await app.waitFor(find.text('-240.00: already reviewed'));
      // What it is now.
      expect(find.text('everyday'), findsOneWidget);
      expect(
        tester.widget<WarningBlock>(find.byType(WarningBlock)).tone,
        Tone.info,
      );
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

    for (final (again, done) in [
      ('Other large', '-240.00: other large'),
      // The first one stays, and it can be undone.
      ('Mark as everyday', '-240.00: already reviewed'),
    ]) {
      testApp('whose answer was lost is repeated with "$again"', (
        tester,
        app,
      ) async {
        final sync = Completer<void>();
        await openReview(app);
        app.server
          ..losesAnswerTo = _command
          ..syncHeld = sync.future;
        await app.tap(card('-240.00', 'Other large'));
        await app.waitFor(find.text('Server unavailable'));

        await app.tap(card('-240.00', again));
        await app.settle();
        sync.complete();

        await app.waitFor(find.text(done));
        await waitForChoices(app);
        expect(app.server.applied, hasLength(1));
        await app.tap(card('-240.00', 'Undo'));
        await app.waitFor(card('-240.00', 'Other large'));
        expect(app.server.applied, hasLength(2));
      });
    }

    testApp('whose answer was lost is shown when it comes back', (
      tester,
      app,
    ) async {
      final sync = Completer<void>();
      await openReview(app);
      app.server
        ..losesAnswerTo = _command
        ..syncHeld = sync.future;

      await app.tap(card('-240.00', 'Other large'));
      await app.waitFor(find.text('Server unavailable'));
      expect(card('-240.00', 'Server unavailable'), findsOneWidget);
      expect(find.text('Server unavailable').hitTestable(), findsOneWidget);
      sync.complete();

      await app.waitFor(find.text('-240.00: other large'));
      expect(find.text('Server unavailable'), findsNothing);
      expect(app.server.applied, hasLength(1));
    });

    for (final size in const [
      Size(390, 844),
      Size(390, 480),
      Size(1440, 900),
    ]) {
      testApp('goes on with the keyboard from where it was: ${size.width} × '
          '${size.height}', (tester, app) async {
        await openReview(app);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        // The first card, a difference.
        for (var i = 0; i < 20 && focused(tester) != 'Mark as everyday'; i++) {
          await tab(tester);
        }
        await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));
        await app.waitFor(find.text('-500.00: marked as everyday'));
        await waitForChoices(app);
        expect(isFocusIn(tester, '-500.00'), isTrue);
        await tab(tester);
        expect(focused(tester), 'Undo');
        await tab(tester);

        expect(focused(tester), 'Payout');
        expect(isFocusIn(tester, '+320.00'), isTrue);
      });
    }
  });

  group('"Undo"', () {
    for (final (amount, action, assignment) in [
      ('-240.00', 'Other large', 'largeOther'),
      ('-500.00', 'Mark as everyday', 'everyday'),
      ('+320.00', 'Other income', 'otherIncome'),
    ]) {
      testApp('puts back what was decided with "$action"', (tester, app) async {
        final semantics = tester.ensureSemantics();
        await openReview(app);
        final height = tester.getSize(card(amount)).height;
        await app.tap(card(amount, action));
        await app.waitFor(card(amount, 'Undo'));
        await waitForChoices(app);
        // Only the line is left.
        expect(tester.getSize(card(amount)).height, lessThan(height / 2));
        expect(find.bySemanticsLabel('Undo, $amount'), findsOneWidget);

        await app.tap(card(amount, 'Undo'));
        await app.waitFor(card(amount, action));

        expect(app.server.applied.last['type'], 'unassign');
        expect(payload(app)['assignment'], {'type': assignment});
        expect(find.text('3 things to review'), findsOneWidget);
        final again = card(amount, 'It waits for review again.');
        expect(again.hitTestable(), findsOneWidget);
        expect(read(tester, again).flagsCollection.isLiveRegion, isTrue);
        await waitForChoices(app);
        await app.tap(card(amount, action));
        await app.waitFor(card(amount, 'Undo'));
        semantics.dispose();
      });
    }

    testApp('is there for every decision, also after the last one', (
      tester,
      app,
    ) async {
      const note = 'They are in your balances already. Say what they were.';
      await openReview(app);

      for (final amount in ['-500.00', '+320.00', '-240.00']) {
        await app.tap(card(amount, 'Mark as everyday'));
        await app.waitFor(card(amount, 'Undo'));
        await waitForChoices(app);
      }

      expect(find.text('Nothing to review').hitTestable(), findsOneWidget);
      expect(find.text(note), findsNothing);
      expect(find.text('Undo').hitTestable(), findsNWidgets(3));
      await app.tap(card('-500.00', 'Undo'));
      await app.waitFor(find.text('1 thing to review'));
      expect(find.text('Nothing to review'), findsNothing);
      expect(find.text(note), findsOneWidget);
    });

    testApp('waits for the connection', (tester, app) async {
      await openReview(app);
      await app.tap(card('-240.00', 'Other large'));
      await app.waitFor(card('-240.00', 'Undo'));
      await waitForChoices(app);

      await app.goOffline();
      await app.waitFor(find.text('Server connection needed'));

      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Undo'))
            .enabled,
        isFalse,
      );
      expect(
        find.text(
          'You can look. You can choose and undo when the connection is back.',
        ),
        findsOneWidget,
      );
    });

    testApp('that failed after the last decision says so on the screen', (
      tester,
      app,
    ) async {
      await openReview(app);
      tester.view.physicalSize = const Size(320, 480);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      await tester.pumpAndSettle();

      for (final amount in ['-500.00', '+320.00', '-240.00']) {
        await app.tap(card(amount, 'Mark as everyday'));
        await app.waitFor(card(amount, 'Undo'));
        await waitForChoices(app);
      }

      app.server
        ..losesAnswerTo = _command
        ..syncHeld = Completer<void>().future;
      await app.tap(card('-240.00', 'Undo'));
      await app.waitFor(card('-240.00', 'Server unavailable'));
      await waitForChoices(app);
      await app.settle();

      expect(find.text('Server unavailable').hitTestable(), findsOneWidget);
    });

    testApp('whose answer was lost can be repeated', (tester, app) async {
      final sync = Completer<void>();
      await openReview(app);
      await app.tap(card('-240.00', 'Other large'));
      await app.waitFor(card('-240.00', 'Undo'));
      await waitForChoices(app);
      app.server
        ..losesAnswerTo = _command
        ..syncHeld = sync.future;

      await app.tap(card('-240.00', 'Undo'));
      await app.waitFor(card('-240.00', 'Server unavailable'));
      await app.tap(card('-240.00', 'Undo'));
      sync.complete();

      await app.waitFor(card('-240.00', 'Other large'));
      expect(find.text('Server unavailable'), findsNothing);
      expect(find.text('3 things to review'), findsOneWidget);
    });

    testApp('does not undo what another device has decided since', (
      tester,
      app,
    ) async {
      final waiting = await openReview(app);
      await app.tap(card('-240.00', 'Other large'));
      await app.waitFor(card('-240.00', 'Undo'));
      await waitForChoices(app);
      app.server.review(waiting.expense, const Everyday());

      await app.tap(card('-240.00', 'Undo'));
      await app.settle();
      app.server.change();

      await app.waitFor(find.text('-240.00: already reviewed'));
      expect(find.byType(RefusalBlock), findsNothing);
      expect(app.server.applied, hasLength(1));
      expect(
        app.server.transactions[waiting.expense]!['assignment'],
        const Everyday().toJson(),
      );
    });
  });

  testApp('after an app update the queue is not called empty', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    addWaiting(app, card);
    app.server
      ..editFeed = _withThree
      ..change();
    await app.waitFor(find.text('3 things to review'));
    await app.goOffline();
    final db = app.session.db;
    await app.act(() async {
      await db.delete(db.reviewItems).go();
      await db
          .update(db.syncState)
          .write(const SyncStateCompanion(rev: Value(0)));
      await db.load();
    });
    await app.waitUntil(
      () => find.byType(Badge).evaluate().every((e) => !_isShown(e)),
    );

    // The feed counts what cannot be shown yet.
    expect(find.text('3 things to review'), findsNothing);
    await openReviewTab(app);
    expect(find.text('The transactions are not loaded yet'), findsOneWidget);
    expect(find.text('Nothing to review'), findsNothing);
  });

  testApp('a card says why it is there and what a choice changes', (
    tester,
    app,
  ) async {
    final waiting = await openReview(app);
    const forNow =
        'It is in your everyday spending now, until you say that it was '
        'something else.';
    const refund =
        'It lowers your everyday spending now, like a refund. "Other income" '
        'stops that.';
    const threshold = 'At or above your threshold of 200.00.';

    expect(card('-240.00', threshold), findsOneWidget);
    expect(card('-240.00', forNow), findsOneWidget);
    expect(card('+320.00', threshold), findsOneWidget);
    expect(card('+320.00', refund), findsOneWidget);
    expect(card('-500.00', threshold), findsNothing);
    expect(card('-500.00', forNow), findsOneWidget);
    expect(
      card(
        '-500.00',
        'Forgot an expense since the balance before this one? Add it to this '
            'account with the time you paid, not "now": the difference gets '
            'smaller.',
      ),
      findsOneWidget,
    );

    // Corrected to a small one, or left for later by the user.
    app.server
      ..transactions[waiting.expense]!['amount'] = -19999
      ..transactions[waiting.inflow]!['amount'] = 20000
      ..change();
    await app.waitFor(find.text('-199.99'));
    expect(card('-199.99', threshold), findsNothing);
    expect(
      card(
        '-199.99',
        'It is below your threshold of 200.00, but it still waits for you.',
      ),
      findsOneWidget,
    );
    expect(card('-199.99', forNow), findsOneWidget);
    expect(card('+200.00', threshold), findsOneWidget);
  });

  testApp('on a savings account a choice changes no everyday spending', (
    tester,
    app,
  ) async {
    final (card: _, cash: _, :savings) = await openFeed(app);
    app.server
      ..addToReview(
        app.server.addTransaction(savings, -30000, columns: {'kind': 'large'}),
      )
      ..change();
    await openReviewTab(app);
    await app.waitFor(find.text('-300.00'));

    expect(
      find.text(
        'It is a savings account: your everyday spending does not change.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('spending now'), findsNothing);
  });

  testApp(
    'on an archived account a card says nothing about everyday spending',
    (tester, app) async {
      final (
        :card,
        :missing,
        inflow: _,
        expense: _,
        expenseItem: _,
        missingItem: _,
      ) = await openReview(
        app,
      );
      expect(app.server.transactions[missing]!['account_id'], card);
      expect(find.textContaining('spending now'), findsNWidgets(3));
      expect(find.textContaining('to this account'), findsOneWidget);

      await archive(app, card);
      await app.waitUntil(
        () => find.textContaining('everyday spending').evaluate().isEmpty,
      );

      expect(find.textContaining('Card · '), findsNWidgets(3));
      expect(find.textContaining('an account that is gone'), findsNothing);
      expect(find.textContaining('to this account'), findsNothing);
      expect(
        find.text('The balance is lower than the app counted.'),
        findsOneWidget,
      );
    },
  );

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

  testApp('a record from this device can be deleted from its edit', (
    tester,
    app,
  ) async {
    await openReview(app);
    await app.tap(card('-240.00', 'Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.tap(find.text('Delete'));

    await app.waitFor(find.text('2 things to review'));
    await tester.pumpAndSettle();
    expect(find.byType(EditTransactionScreen), findsNothing);
    expect(find.byType(DeleteTransactionScreen), findsNothing);
    expect(find.text('-240.00'), findsNothing);
    expect(find.text('The transaction is deleted'), findsOneWidget);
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
        'You can look. You can choose and undo when the connection is back.',
      ),
      findsOneWidget,
    );
    expect(find.text('Data as of today 13:00'), findsOneWidget);
    for (final amount in ['-500.00', '+320.00', '-240.00']) {
      expect(find.text(amount), findsOneWidget);
    }
    for (final action in ['Mark as everyday', 'Other large', 'Edit']) {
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

  testApp('Tab goes through every card before the menu', (tester, app) async {
    await openReview(app);
    tester.view.physicalSize = const Size(390, 480);
    await tester.pumpAndSettle();
    final seen = <String?>[];

    for (var i = 0; i < 30 && !seen.contains('Feed'); i++) {
      await tab(tester);
      seen.add(focused(tester));
    }

    expect(seen.sublist(seen.indexOf('People / unexpected')), [
      'People / unexpected',
      'Other large',
      'Mark as everyday',
      'Something else',
      'Payout',
      'Other income',
      'Mark as everyday',
      'Something else',
      'Edit',
      'People / unexpected',
      'Other large',
      'Mark as everyday',
      'Something else',
      'Edit',
      'Feed',
    ]);
  });

  testApp('the button of the feed leads to the queue', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server.editFeed = _withThree;
    addWaiting(app, card);
    app.server.change();
    await app.waitFor(find.text('3 things to review'));

    await app.tap(find.text('3 things to review'));

    await app.waitFor(find.text('Other large'));
  });

  testApp('the buttons of the cards are told apart by ear', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await openReview(app);

    for (final label in [
      'Mark as everyday, -500.00',
      'Other large, -500.00',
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

/// Three things wait.
FeedView _withThree(FeedView feed) {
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
}

bool _isShown(Element element) => (element.widget as Badge).isLabelVisible;
