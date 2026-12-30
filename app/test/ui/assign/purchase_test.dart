import 'dart:async';

import 'package:drift/drift.dart'
    show ApplyInterceptor, QueryExecutor, QueryInterceptor;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_app/src/ui/assign/spend_screen.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/savings/pot_screen.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show payloadOf, type;
import '../savings/savings_support.dart';
import 'assign_support.dart';

const _close = 'Archive the savings pot';
const _takeSaved = 'Take from savings';

/// The savings events are read only after [held].
class _LateEvents extends QueryInterceptor {
  final held = Completer<void>();

  @override
  Future<List<Map<String, Object?>>> runSelect(
    QueryExecutor executor,
    String statement,
    List<Object?> args,
  ) async {
    if (statement.contains('savings_events')) await held.future;

    return super.runSelect(executor, statement, args);
  }
}

void main() {
  /// The laptop was bought with the card: up to its purchase.
  Future<void> moveToCard(AppHarness app) async {
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.byType(EntryScreen));
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.waitFor(became('900.00', '0.00'));
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));
  }

  /// An expense that is kept as large.
  String addLarge(AppHarness app, String account, int minor) {
    final id = app.server.addTransaction(
      account,
      minor,
      columns: {'merchant': 'Electronics store'},
    );
    app.server.transactions[id]!['assignment'] = const LargeOther().toJson();

    return id;
  }

  Future<void> openTransaction(
    AppHarness app,
    String account,
    String amount,
  ) async {
    await app.waitFor(find.text(account));
    await app.tap(find.text(account).last);
    final line = find.widgetWithText(TransactionLine, amount);
    await app.waitFor(line);
    await app.tap(line);
    await app.waitFor(find.byType(TransactionScreen));
    await app.settle();
  }

  testApp('a purchase from a pot first asks which account paid', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.waitFor(find.text('Which account did you pay with?'));

    // Nothing is chosen beforehand, and what the card needs is said here.
    expect(find.byIcon(Icons.check_rounded), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(
      find.text('First move the money from Pillow in your bank.'),
      findsOneWidget,
    );

    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('First move the money in your bank'));
    expect(find.text('To account'), findsOneWidget);
    expect(find.text('Expense'), findsOneWidget);

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Which account did you pay with?'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('Continue'));
    expect(find.text('To account'), findsNothing);
    expect(app.server.applied, isEmpty);
  });

  testApp('without another account it does not ask', (tester, app) async {
    final ids = addFilled(app, laptop: 90000);
    app.server
      ..accounts.remove(ids.card)
      ..addAccount('Buffer', type: 'savings');
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('Continue'));

    expect(find.text('Which account did you pay with?'), findsNothing);
  });

  testApp('after the transfer the purchase itself is recorded as large', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 90000);
    await moveToCard(app);
    expect(find.text('The transfer is saved'), findsWidgets);
    expect(
      find.text('Now record the purchase itself on Card.'),
      findsOneWidget,
    );
    expect(find.text('Then choose "Other large" in Review.'), findsOneWidget);
    expect(find.textContaining('The cushion is full again'), findsNothing);
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '900.00',
    );
    // It was a little dearer than what was saved.
    await type(app, {'Amount': '949'});
    await app.submit();
    await app.waitFor(find.text('Archive the savings pot?'));

    expect(payloadOf(app), {
      'accountId': ids.card,
      'amount': euros(-949).toJson(),
      'occurredAt': '2026-12-24T12:00:00.000Z',
      'intent': 'review',
      'assignment': const LargeOther().toJson(),
    });
    expect(app.server.applied, hasLength(3));

    await app.tap(find.text('Keep saving'));
    await app.waitFor(find.text('Accumulated'));
    expect(find.byType(EntryScreen), findsNothing);
    expect(find.text('Which account did you pay with?'), findsNothing);
  });

  testApp('to leave the purchase says that it is not recorded', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The purchase is not recorded'));
    expect(
      find.text(
        'Only the transfer is saved: Card has 900.00 more than in the bank.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text('Skip, it is there already'));

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The purchase is not recorded'));
    await app.tap(find.text('Leave'));
    await app.waitFor(
      find.text('The transfer is saved, the purchase is not recorded'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PotScreen), findsOneWidget);
    expect(find.text('Archive the savings pot?'), findsNothing);
    expect(find.text('The spending is saved'), findsNothing);
    expect(app.server.applied, hasLength(2));
  });

  testApp('a purchase that may be saved is not called lost', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The spending may have been saved already'));
    await app.tap(find.text('Leave'));
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    await tester.pumpAndSettle();

    expect(find.byType(PotScreen), findsOneWidget);
    expect(find.textContaining('is not recorded'), findsNothing);
    expect(find.text('Archive the savings pot?'), findsNothing);
  });

  testApp('to leave the purchase while it is sent does not call it lost', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    final held = Completer<void>();
    app.server.beforeAnswer = (request) async {
      if (request == 'POST /v1/commands') await held.future;
    };
    await app.submit();
    await app.waitFor(find.text('Saving'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The spending may have been saved already'));
    await app.tap(find.text('Leave'));
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    await tester.pumpAndSettle();

    expect(find.textContaining('is not recorded'), findsNothing);
    held.complete();
    await app.settle();
    expect(app.server.applied, hasLength(3));
  });

  testApp('a purchase that is recorded for the review is not called lost', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    await app.tap(find.text('Review later'));
    await app.submit();

    await app.waitFor(find.text('Archive the savings pot?'));
    await app.waitFor(find.text('Laptop is empty now.'));
  });

  testApp('the purchase has the day of its transfer', (tester, app) async {
    addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.text('Continue'));
    await app.tap(find.textContaining(RegExp('^Today, ')));
    await tester.pumpAndSettle();
    await app.tap(find.text('23').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));
    await app.submit();
    await app.waitFor(find.text('Archive the savings pot?'));

    final moments = {
      for (final [_, payload] in sentOf(app))
        (payload! as Map<String, Object?>)['occurredAt'],
    };
    expect(moments.single, startsWith('2026-12-23T'));
  });

  testApp('the purchase paid from the cushion says when it is full again', (
    tester,
    app,
  ) async {
    addFilled(app, cushionSize: 2400);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Take money out'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('To account'));
    await type(app, {'Amount': '50'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Reason'));
    await type(app, {'Reason': 'Dentist'});
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));

    expect(
      find.text(
        'Now record the purchase itself on Card. The cushion is full again: '
        'Jun 15, 2027.',
      ),
      findsOneWidget,
    );
  });

  testApp('a purchase whose answer is lost is not recorded twice', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(
      find.text(
        'It may have been saved already. Try again to find out: it will not be '
        'saved twice.',
      ),
    );
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The spending may have been saved already'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Try again'));
    // The sync has drawn the form again, at another moment.
    app.clock.advance(const Duration(seconds: 5));
    app.server.change();
    await app.settle();
    await app.submit();
    await app.waitFor(find.text('Archive the savings pot?'));

    expect(app.server.applied, hasLength(3));
  });

  testApp('a spending is confirmed also when its goal was closed meanwhile', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.byType(EntryScreen));
    await app.tap(find.text('Continue'));
    await app.waitFor(became('900.00', '0.00'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    final usual = app.server.editFeed!;
    app.server
      ..editFeed = ((feed) {
        final view = usual(feed);

        return withSavings(view, [
          for (final pot in view.savings)
            if (pot.itemId != ids.laptop) pot,
        ]);
      })
      ..change();
    await app.waitUntil(
      () => find.widgetWithText(ChoiceOption, 'Laptop').evaluate().isEmpty,
    );
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));

    expect(app.server.applied, hasLength(2));
  });

  testApp('the day when the cushion is full is said after a lost answer too', (
    tester,
    app,
  ) async {
    addFilled(app, cushionSize: 2400);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Take money out'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('To account'));
    await type(app, {'Amount': '50'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Reason'));
    await type(app, {'Reason': 'Dentist'});
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    app.server.change();
    await app.settle();
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));

    expect(
      find.textContaining('The cushion is full again: Jun 15, 2027.'),
      findsOneWidget,
    );
  });

  testApp('without a connection the purchase can wait for the review', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await moveToCard(app);
    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Review later'));
    await tester.pumpAndSettle();
    expect(app.canSubmit, isTrue);
  });

  testApp('a goal whose deletion is planned is not offered to be closed', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    app.server.addPlanVersion(null, from: '2027-01-15', itemId: ids.laptop);
    addExpense(app, ids.pillow, -30000);
    await openReviewTab(app);
    await app.tap(find.text('From a savings pot or the cushion'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.tap(find.text('Laptop'));
    await app.submit();

    await app.waitFor(find.text('-300.00: from savings, Laptop'));
  });

  testApp('the second side that has to wait is sent again, not lost', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 90000);
    var count = 0;
    app.server.beforeAnswer = (request) async {
      if (request == 'POST /v1/commands' && ++count == 1) {
        app.server.busy = (
          'loginLocked',
          {'until': '2026-12-24T13:00:00.000Z'},
        );
      }
    };
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With another one, for example Card'));
    await app.waitFor(find.text('Continue'));
    await app.tap(find.text('Continue'));
    await app.waitFor(became('900.00', '0.00'));
    await app.submit();
    await app.waitFor(
      find.text(
        'It may have been saved already. Try again to find out: it will not be '
        'saved twice.',
      ),
    );
    expect(app.server.applied, hasLength(1));

    app.server.busy = null;
    await app.submit();
    await app.waitFor(find.text('Skip, it is there already'));
    expect(
      [
        for (final [_, payload] in sentOf(app))
          (payload! as Map<String, Object?>)['accountId'],
      ],
      [ids.pillow, ids.card],
    );
  });

  for (final isWithCard in [false, true]) {
    testApp('a purchase that may be saved cannot be entered again, with the '
        'card: $isWithCard', (tester, app) async {
      addFilled(app, laptop: 90000);
      await openSavings(app);
      await openPot(app, 'Laptop');
      await app.tap(find.text('Record the purchase'));
      await app.tap(
        find.text(
          isWithCard
              ? 'With another one, for example Card'
              : 'With Pillow, where the savings are',
        ),
      );
      await app.waitFor(find.text('Continue'));
      await app.tap(find.text('Continue'));
      await app.waitFor(became('900.00', '0.00'));
      app.server.losesAnswerTo = 'POST /v1/commands';
      await app.submit();
      await app.waitFor(find.text('Try again'));
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('The spending may have been saved already'));
      await app.submit();
      await app.waitUntil(() => find.byType(SpendScreen).evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(find.byType(EntryScreen), findsNothing);
      expect(find.text('Which account did you pay with?'), findsNothing);
      expect(find.byType(PotScreen), findsOneWidget);
      await app.waitFor(find.text('Spent as intended, 900.00'));
      expect(find.text('Record the purchase'), findsNothing);
      expect(app.server.applied, hasLength(1));
    });
  }

  testApp('right after it is opened the spending says nothing about the pot', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.text('Continue'));
    await tester.ensureVisible(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump();

    // A new screen is laid out unseen for its first frame.
    final screen = find.byType(SpendScreen, skipOffstage: false);
    Finder onIt(Finder finder) =>
        find.descendant(of: screen, matching: finder, skipOffstage: false);
    expect(screen, findsOneWidget);
    expect(
      onIt(find.text('Loading your data', skipOffstage: false)),
      findsOneWidget,
    );
    expect(
      onIt(
        find.textContaining('will become a large expense', skipOffstage: false),
      ),
      findsNothing,
    );

    await app.waitFor(became('900.00', '0.00'));
    expect(find.textContaining('will become a large expense'), findsNothing);
  });

  testApp('the pot is closed right after the purchase that emptied it', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 90000);
    await moveToCard(app);
    await app.tap(find.text('Skip, it is there already'));
    await app.waitFor(find.text('Laptop is empty now.'));

    for (final consequence in [
      'Contributions stop and are not subtracted from “can spend” any more.',
      'Its transactions stay in the history of the account. While it is '
          'in the archive, they cannot be cancelled, edited or deleted. After '
          'it is restored, a transfer to it can be cancelled only when there '
          'is enough money in it.',
      'It can be restored later, from the archive in “Savings”.',
    ]) {
      expect(find.text(consequence), findsOneWidget);
    }
    // Nobody has asked for it, so that is not the main button.
    expect(find.widgetWithText(FilledButton, 'Keep saving'), findsOneWidget);

    await app.tap(find.text(_close));
    await app.waitFor(find.text('The savings pot is in the archive'));
    await tester.pumpAndSettle();

    expect(sentOf(app).last, [
      'archiveGoal',
      {'goalId': ids.laptop},
    ]);
    expect(find.byType(PotScreen), findsNothing);
    expect(find.text('Summer trip'), findsOneWidget);
    expect(find.text('Laptop'), findsNothing);

    // It is not in the order any more, or the server would refuse the order.
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(find.text('Order of priorities'));
    await app.waitFor(find.textContaining('Summer trip'));
    expect(find.textContaining('Laptop'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Plan history'));
    await app.waitFor(find.text('Laptop added'));
    Finder undoOf(String name) => find.byWidgetPredicate(
      (widget) => widget is Text && widget.semanticsLabel == 'Undo: $name',
    );
    expect(undoOf('Summer trip'), findsOneWidget);
    expect(undoOf('Laptop'), findsNothing);
  });

  testApp('a purchase that leaves something does not ask to close the pot', (
    tester,
    app,
  ) async {
    addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.text('Continue'));
    await type(app, {'Amount': '880'});
    await app.tap(find.text('Continue'));
    await app.waitFor(became('900.00', '20.00'));
    await app.submit();
    await app.waitFor(find.text('Spent as intended, 880.00'));
    await app.settle();

    expect(find.text('Archive the savings pot?'), findsNothing);
    expect(find.text('Contributions go on for the same goal.'), findsOneWidget);
  });

  testApp('an empty pot is closed on its own screen, its purchase stays', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 30000);
    final spent = app.server.addTransaction(
      ids.pillow,
      -30000,
      columns: {'merchant': 'Shop'},
    );
    app.server
      ..addTransfer(spent, FromGoal(ids.laptop))
      ..take(spent, FromGoal(ids.laptop));
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.waitFor(
      find.text(
        'Contributions go on for the same goal. If you do not need it any '
        'more, archive the savings pot.',
      ),
    );
    await app.tap(find.text(_close));
    await app.waitFor(find.text('Archive the savings pot?'));
    expect(find.text('Laptop is empty now.'), findsNothing);

    // Another device was faster with a transfer.
    app.server.commandRefusal = ('moveToRequired', const {});
    await app.submit();
    await app.waitFor(find.text('Where does the money go?'));
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose where the money goes.'), findsOneWidget);
    app.server.commandRefusal = null;
    await app.tap(find.text('Keep saving'));
    await app.waitFor(find.text(_close));
    await app.tap(find.text(_close));
    await app.waitFor(find.text('Archive the savings pot?'));
    await app.submit();
    await app.waitFor(find.text('The savings pot is in the archive'));
    await tester.pumpAndSettle();
    expect(find.byType(PotScreen), findsNothing);

    await app.tap(find.byIcon(Icons.notes_rounded));
    await openTransaction(app, 'Pillow', '-300.00');
    await app.waitFor(find.text('Taken from there'));
    await app.waitFor(
      find.text('This savings pot is not in the plan any more'),
    );
    expect(find.text('Delete'), findsNothing);
    expect(find.text('It cannot be edited'), findsNothing);
    expect(find.text('Put the money back'), findsNothing);
    expect(find.text('Change where it came from'), findsNothing);
  });

  testApp('a contribution to a closed pot cannot be deleted either', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    // Of a goal that the feed does not have.
    app.server.addTransfer(
      app.server.addTransaction(ids.card, -30000),
      ToSavings([Split(const SavingsTarget.goal(annaDevice), euros(300))]),
    );
    await openSavings(app);
    await app.tap(find.byIcon(Icons.notes_rounded));
    await openTransaction(app, 'Card', '-300.00');
    await app.waitFor(
      find.text('This savings pot is not in the plan any more'),
    );

    expect(find.text('Delete'), findsNothing);
    expect(find.text('It cannot be edited'), findsNothing);
  });

  testApp('a pot that cannot be closed any more is not called closed', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 0);
    app.server.addTransfer(
      app.server.addTransaction(ids.pillow, -100),
      FromGoal(ids.laptop),
    );
    app.server.take(app.server.transactions.keys.last, FromGoal(ids.laptop));
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_close));
    await app.waitFor(find.text('Archive the savings pot?'));
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();

    await app.waitFor(
      find.text(
        'This savings pot is in the archive already, or it was deleted',
      ),
    );
    expect(find.text('The savings pot is in the archive'), findsNothing);
    expect(app.canSubmit, isFalse);
  });

  testApp('a large expense takes its money from the savings later too', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    addLarge(app, ids.card, -30000);
    await openSavings(app, isFeed: true);
    await openTransaction(app, 'Card', '-300.00');
    await app.tap(find.text(_takeSaved));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.text('First move the money in your bank'));
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '300.00',
    );
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.tap(find.text('Summer trip'));
    await app.waitFor(became('750.00', '450.00'));
    await app.submit();
    await app.waitFor(find.byType(TransactionScreen));
    await app.settle();

    expect(payloadOf(app)['accountId'], ids.card);
    // The purchase is there already.
    expect(find.text('Skip, it is there already'), findsNothing);
    // Not a second time.
    await app.waitUntil(() => find.text(_takeSaved).evaluate().isEmpty);
  });

  testApp('there is nothing to take: it is not offered', (tester, app) async {
    final ids = addFilled(app, cushionSize: 3000, laptop: 0);
    app.server.savingsEvents.clear();
    addLarge(app, ids.card, -30000);
    await openSavings(app, isFeed: true);
    await openTransaction(app, 'Card', '-300.00');
    await app.waitFor(find.text('other large'));
    await app.settle();

    expect(find.text(_takeSaved), findsNothing);
  });

  testApp('an everyday expense is not offered to take the savings', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    app.server.addTransaction(ids.card, -3000);
    await openSavings(app, isFeed: true);
    await openTransaction(app, 'Card', '-30.00');
    await app.settle();

    expect(find.text(_takeSaved), findsNothing);
  });

  testApp('the message says when the cushion is full again', (
    tester,
    app,
  ) async {
    addFilled(app, cushionSize: 2400);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Take money out'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.text('Continue'));
    await type(app, {'Amount': '500'});
    await app.tap(find.text('Continue'));
    await app.waitFor(became('2,400.00', '1,900.00'));
    await type(app, {'Reason': 'Gearbox failed'});
    await app.submit();

    await app.waitFor(
      find.text(
        'The spending is saved. The cushion is full again: Jun 15, 2027',
      ),
    );
  });

  testApp(
    'to cancel a purchase with the card leaves its transfer, and says so',
    (tester, app) async {
      final ids = addFilled(app);
      String side(String account, int minor) =>
          app.server.addTransaction(account, minor);
      final debit = side(ids.pillow, -20000);
      final credit = side(ids.card, 20000);
      final transfer = app.server.addTransfer(debit, FromGoal(ids.laptop));
      app.server.transfers[transfer]!['credit_tx'] = credit;
      app.server.transactions[credit]!['transfer_id'] = transfer;
      app.server.take(debit, FromGoal(ids.laptop));
      await openSavings(app);
      await openPot(app, 'Laptop');
      await app.tap(find.text('Put the money back'));

      await app.waitFor(find.text('The transfer to Card stays'));
      expect(
        find.text(
          'The money is still there. If you move it back in your bank, record '
          'that transfer too.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('until the history of the pot is read nothing is said about it', (
    tester,
  ) async {
    loadTimeZones();
    final eur = currencies['EUR']!;
    final clock = FakeClock(DateTime.utc(2026, 12, 24, 12));
    final late = _LateEvents();
    final db = LocalDb(NativeDatabase.memory().interceptWith(late), clock);
    final engine = SyncEngine(
      api: ApiClient(
        Uri.parse('https://vektor.example.org'),
        FakeServer().client,
        token: 'token',
      ),
      store: db,
      clock: clock,
      onWipe: () async {},
      onError: (error, _) => fail('$error'),
    );
    const laptop = '00000000-0000-4000-a000-000000000001';
    const pillow = '00000000-0000-4000-a000-000000000002';
    final server = FakeServer()
      ..addOpening(const SavingsTarget.goal(laptop), 90000);
    final opening = server.savingsEvents.single;
    await db.load();
    await db.applyBatch(
      SyncBatch(
        rev: 1,
        hasMore: false,
        changes: [
          Change(
            entity: 'savings_events',
            id: opening['id']! as String,
            op: ChangeOp.upsert,
            row: opening,
          ),
        ],
      ),
    );

    Future<void> read() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(pumpEventQueue);
        await tester.pump();
      }
    }

    final data = UserData(db, engine, clock, SeededRandomSource(1));
    await tester.pumpWidget(
      VektorApp(
        locale: const Locale('en'),
        themeMode: ThemeMode.light,
        home: SpendScreen(
          data: data,
          timeZone: 'Europe/Berlin',
          spending: (
            id: null,
            name: 'Expense',
            amount: Money(90000, eur),
            accountId: pillow,
            accountName: 'Pillow',
            day: LocalDate(2026, 12, 24),
          ),
          savings: [savingsOf(laptop, pillow, accumulated: 900)],
          command: (id, assignment) => throw UnimplementedError(),
        ),
      ),
    );
    await read();
    expect(find.textContaining('will become a large expense'), findsNothing);
    expect(find.text('Loading your data'), findsOneWidget);

    late.held.complete();
    await read();
    expect(became('900.00', '0.00'), findsOneWidget);
    expect(find.textContaining('will become a large expense'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    var isClosed = false;
    unawaited(db.close().whenComplete(() => isClosed = true));
    while (!isClosed) {
      await tester.runAsync(pumpEventQueue);
      await tester.pump(const Duration(milliseconds: 50));
    }
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('ru'), Brightness.dark),
  ]) {
    testApp('the steps fit a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final isRussian = locale.languageCode == 'ru';
      addFilled(app, laptop: 90000);
      Future<void> check(String state) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
      }

      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 640),
        textScale: 2,
        brightness: brightness,
      );
      await app.tap(find.text('Laptop'));
      await app.tap(
        find.text(isRussian ? 'Записать покупку' : 'Record the purchase'),
      );
      await app.waitFor(
        find.textContaining(isRussian ? 'С другого' : 'With another'),
      );
      await check('the question');
      await app.tap(
        find.textContaining(isRussian ? 'С другого' : 'With another'),
      );
      final next = find.text(isRussian ? 'Продолжить' : 'Continue');
      await app.waitFor(next);
      await check('the transfer');
      await app.tap(next);
      await app.waitFor(find.byType(ChoiceOption));
      await app.submit();
      final skip = find.text(
        isRussian
            ? 'Пропустить, она уже записана'
            : 'Skip, it is there already',
      );
      await app.waitFor(skip);
      await check('the purchase');
      await app.tap(skip);
      await app.waitFor(
        find.text(
          isRussian ? 'Убрать копилку в архив?' : 'Archive the savings pot?',
        ),
      );
      await check('the closing');
    });
  }
}
