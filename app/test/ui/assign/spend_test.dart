import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/review/decided_card.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show payloadOf, type;
import '../savings/savings_support.dart';
import 'assign_support.dart';

const _toZero =
    'The savings pot will go to 0, 200.00 will become a large expense';

void main() {
  Future<void> openSpendOf(AppHarness app) async {
    await app.tap(find.text('From a savings pot or the cushion'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.tester.pumpAndSettle();
  }

  testApp('S-12b a purchase above its savings pot says so before it is saved', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = addExpense(app, ids.pillow, -50000);
    // The money did not leave its account.
    final vault = app.server.addAccount('Vault', type: 'savings');
    final car = app.server.addPlanVersion(
      Goal(
        name: 'Car',
        accountId: vault,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    );
    final edit = app.server.editFeed!;
    app.server.editFeed = (feed) {
      final all = edit(feed);

      return withSavings(withForecast(feed), [
        ...all.savings,
        savingsOf(car, vault, accumulated: 900),
      ]);
    };
    await openReviewTab(app);
    await openSpendOf(app);
    expect(find.text('Car'), findsNothing);
    expect(find.text('Choose where the money comes from.'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text(_toZero));
    expect(became('300.00', '0.00'), findsOneWidget);
    expect(app.server.applied, isEmpty);

    // Enough is in the other one.
    await app.tap(find.text('Summer trip'));
    await tester.pumpAndSettle();
    expect(find.text(_toZero), findsNothing);
    expect(became('750.00', '250.00'), findsOneWidget);
    await app.tap(find.text('Laptop'));
    await app.submit();
    await app.tap(find.text('Keep saving'));
    await app.waitFor(find.text('-500.00: from savings, Laptop'));

    expect(sentOf(app), [
      [
        'assign',
        {
          'transactionId': id,
          'assignment': FromGoal(ids.laptop).toJson(),
          'expectStatus': 'waiting',
        },
      ],
    ]);
    expect(find.text('Nothing to review'), findsOneWidget);

    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('It waits for review again.'));
    expect(sentOf(app).last, [
      'cancelWithdrawal',
      {'transactionId': id},
    ]);
    expect(app.server.savedIn(SavingsTarget.goal(ids.laptop)), 30000);
  });

  testApp('S-12c the cushion asks for a reason', (tester, app) async {
    final ids = addFilled(app, cushionSize: 2400);
    final id = addExpense(app, ids.pillow, -50000, merchant: 'Car repair');
    await openReviewTab(app);
    await openSpendOf(app);
    await app.tap(find.text('Emergency cushion'));
    await app.waitFor(became('2,400.00', '1,900.00'));
    expect(statusBecame('full', 'recovering'), findsOneWidget);
    expect(
      find.text('After saving you will see when it is full again.'),
      findsOneWidget,
    );
    expect(find.text('Withdraw 500.00'), findsOneWidget);
    const missing = 'Write why you take money from the cushion.';
    expect(find.text(missing), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await type(app, {'Reason': '   '});
    expect(app.canSubmit, isFalse);
    await type(app, {'Reason': 'x' * 1001});
    expect(app.canSubmit, isFalse);

    await type(app, {'Reason': 'Gearbox failed on the road'});
    expect(find.text(missing), findsNothing);
    await app.submit();
    await app.waitFor(find.text('-500.00: from savings, Emergency cushion'));
    expect(
      find.text('Full again: Jun 15, 2027, as counted on that day'),
      findsOneWidget,
    );

    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': const FromCushion('Gearbox failed on the road').toJson(),
      'expectStatus': 'waiting',
    });
  });

  testApp('what was not there on the day of the purchase is not taken', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 0);
    // 300 came for the laptop after it.
    final deposit = app.server.addTransaction(
      ids.pillow,
      30000,
      at: '2026-12-23T10:00:00.000Z',
      on: '2026-12-23',
    );
    app.server.setAsideByRule(deposit, SavingsTarget.goal(ids.laptop));
    addExpense(app, ids.pillow, -25000, day: '2026-12-22');
    await openReviewTab(app);
    await openSpendOf(app);
    await app.tap(find.text('Laptop'));
    await tester.pumpAndSettle();

    expect(became('300.00', '300.00'), findsOneWidget);
    expect(
      find.text(
        'On Dec 22 only 0.00 was there to take, 250.00 will become a large '
        'expense',
      ),
      findsOneWidget,
    );
  });

  testApp('another device was faster: its decision is shown', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = addExpense(app, ids.pillow, -10000);
    await openReviewTab(app);
    await openSpendOf(app);
    await app.tap(find.text('Laptop'));
    app.server
      ..review(id, const LargeOther())
      ..change();
    await app.submit();
    await app.waitFor(find.byType(DecidedCard));

    expect(find.text('-100.00: already reviewed'), findsOneWidget);
    await app.waitFor(find.text('other large'));
  });

  testApp('a full pot is spent on the purchase it was for', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 90000);
    await openSavings(app);
    await openPot(app, 'Laptop');
    expect(
      find.text(
        'Contributions have stopped. The money waits for the purchase.',
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.text('Record the purchase'),
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Record the purchase'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.byType(EntryScreen));
    // The choice is there only with the pots of the account.
    await app.waitFor(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '900.00',
    );
    expect(find.text('Paid with another account?'), findsNothing);
    await type(app, {'Amount': '880'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.waitFor(became('900.00', '20.00'));
    await app.submit();
    await app.waitFor(find.text('The spending is saved'));
    await app.waitFor(find.text('Spent as intended, 880.00'));

    expect(find.byType(EntryScreen), findsNothing);
    expect(sentOf(app), [
      [
        'recordTransaction',
        {
          'accountId': ids.pillow,
          'amount': euros(-880).toJson(),
          'occurredAt': '2026-12-24T12:00:00.000Z',
          'intent': 'everyday',
          'assignment': FromGoal(ids.laptop).toJson(),
        },
      ],
    ]);
    expect(find.text('Spent as intended'), findsOneWidget);
    expect(find.text('-880.00'), findsOneWidget);
    expect(find.text('20.00'), findsOneWidget);
  });

  for (final lost in [0, 1, 2]) {
    testApp('paid with the card: both sides of the transfer are recorded once, '
        'lost answer: $lost', (tester, app) async {
      final ids = addFilled(app, laptop: 90000);
      app.server.addAccount('Buffer', type: 'savings');
      await openSavings(app);
      await openPot(app, 'Laptop');
      await app.tap(find.text('Record the purchase'));
      await app.tap(find.text('With another one, for example Card'));
      await app.waitFor(find.byType(EntryScreen));
      // The choice is there only with the pots of the account.
      await app.waitFor(find.text('Continue'));
      expect(find.text('Card'), findsOneWidget);
      expect(
        find.text('Just a transfer, not from a savings pot'),
        findsOneWidget,
      );
      await app.tap(find.text('Continue'));
      await app.waitFor(find.byType(ChoiceOption));
      await tester.pumpAndSettle();
      expect(
        find.text('After this you can record the purchase itself on Card.'),
        findsOneWidget,
      );

      final ids_ = <String>[];
      var count = 0;
      app.server
        ..onCommand = ids_.add
        ..beforeAnswer = (request) async {
          if (request == 'POST /v1/commands' && ++count == lost) {
            app.server.losesAnswerTo = request;
          }
        };
      await app.submit();

      if (lost > 0) {
        await app.waitFor(
          find.text(
            'It may have been saved already. Try again to find out: it will '
            'not be saved twice.',
          ),
        );
        // What was shown when it was sent stays.
        expect(became('900.00', '0.00'), findsOneWidget);
        await app.submit();
      }

      await app.tap(find.text('Skip, it is there already'));
      await app.tap(find.text('Keep saving'));
      await app.waitFor(find.text('Spent as intended, 900.00'));
      expect(ids_.toSet(), hasLength(2));
      expect(sentOf(app), [
        [
          'recordTransaction',
          {
            'accountId': ids.pillow,
            'amount': euros(-900).toJson(),
            'occurredAt': '2026-12-24T12:00:00.000Z',
            'intent': 'everyday',
            'assignment': FromGoal(ids.laptop).toJson(),
          },
        ],
        [
          'recordTransaction',
          {
            'accountId': ids.card,
            'amount': euros(900).toJson(),
            'occurredAt': '2026-12-24T12:00:00.000Z',
            'intent': 'everyday',
            'assignment': const OwnTransfer().toJson(),
            'otherAccountId': ids.pillow,
          },
        ],
      ]);
    });
  }

  testApp('a purchase with the card is kept as large and then paid back', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    addExpense(app, ids.card, -30000);
    await openReviewTab(app);
    await app.waitFor(
      find.text(
        'Saved up for it? Choose "Keep as large", then take the money from the '
        'savings pot.',
      ),
    );
    expect(find.text('From a savings pot or the cushion'), findsNothing);
    await app.tap(find.text('Keep as large'));
    await app.waitFor(find.text('Take from savings'));
    await app.settle();
    await app.tap(find.text('Take from savings'));
    await app.waitFor(find.byType(EntryScreen));
    // The choice is there only with the pots of the account.
    await app.waitFor(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '300.00',
    );
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(ChoiceOption));
    await tester.pumpAndSettle();
    await app.tap(find.text('Laptop'));
    await tester.pumpAndSettle();
    // It is recorded already.
    expect(find.textContaining('record the purchase itself'), findsNothing);
    await app.submit();
    await app.tap(find.text('Keep saving'));
    await app.waitFor(find.text('-300.00: kept as large'));
    await tester.pumpAndSettle();

    final debit = payloadOf(app, last: 1);
    final credit = payloadOf(app);
    expect(debit['accountId'], ids.pillow);
    expect(debit['assignment'], FromGoal(ids.laptop).toJson());
    expect(credit['accountId'], ids.card);
    // Not a second time.
    expect(find.text('-300.00: kept as large'), findsOneWidget);
    expect(find.text('Take from savings'), findsNothing);
  });

  testApp('the first deposit can be changed after the spending is cancelled', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, laptop: 0);
    final server = app.server;
    final deposit = server.addTransaction(
      ids.pillow,
      30000,
      at: '2026-12-22T10:00:00.000Z',
      on: '2026-12-22',
    );
    server.setAsideByRule(deposit, SavingsTarget.goal(ids.laptop));
    final spent = server.addTransaction(
      ids.pillow,
      -26000,
      columns: {'merchant': 'Shop'},
    );
    server
      ..addTransfer(spent, FromGoal(ids.laptop))
      ..take(spent, FromGoal(ids.laptop));
    await openSavings(app);
    await openPot(app, 'Laptop');
    server.commandRefusal = (
      'savingsUsed',
      {
        'list': [ids.laptop],
      },
    );
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    await type(app, {'Laptop': '200', 'Summer trip': '100'});
    await app.submit();
    await app.waitFor(
      find.text(
        'Laptop: the money has been spent already. First cancel that spending: '
        'it is in the history of the savings pot.',
      ),
    );

    server.commandRefusal = null;
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Put the money back'));
    await app.waitFor(find.text('Put the money back?'));
    await app.waitFor(became('40.00', '300.00'));
    await app.submit();
    await app.waitFor(find.text('The money is back in the savings pot'));
    expect(sentOf(app).single, [
      'cancelWithdrawal',
      {'transactionId': spent},
    ]);
    expect(find.text('+260.00'), findsOneWidget);
    expect(find.text('Put the money back'), findsNothing);

    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    await type(app, {'Laptop': '200', 'Summer trip': '100'});
    await app.submit();
    await app.waitFor(find.text('The transfer is saved'));
  });

  testApp('S-12c S-12d the history of the cushion keeps its numbers', (
    tester,
    app,
  ) async {
    final ids = addFilled(app, cushionSize: 2400);
    final id = addExpense(app, ids.pillow, -50000, merchant: 'Car repair');
    const purpose = FromCushion('Gearbox failed');
    app.server
      ..addTransfer(id, purpose)
      ..take(id, purpose)
      ..review(id, null)
      ..reviewItems.clear();
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.waitFor(find.text('Car repair'));
    expect(became('2,400.00', '1,900.00'), findsOneWidget);
    expect(
      find.text(
        '“Gearbox failed”\nFull again: Jun 15, 2027, as counted on '
        'that day',
      ),
      findsOneWidget,
    );

    await app.tap(find.text('Open'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('from the cushion'));
    await app.waitFor(became('2,400.00', '1,900.00'));
    expect(find.text('Gearbox failed'), findsOneWidget);
    expect(find.text('Jun 15, 2027'), findsOneWidget);
    expect(became('2,400.00', '1,900.00'), findsOneWidget);

    // Another reason.
    await app.tap(find.text('Change where it came from'));
    await app.waitFor(find.byType(ChoiceOption));
    await app.waitFor(find.text('Nothing has changed yet.'));
    // As if it had taken nothing yet.
    expect(became('2,400.00', '1,900.00'), findsOneWidget);
    await type(app, {'Reason': 'Gearbox and brakes'});
    await app.submit();
    await app.waitFor(find.text('Gearbox and brakes'));
    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': const FromCushion('Gearbox and brakes').toJson(),
    });
    await tester.pumpAndSettle();

    await app.tap(find.text('Cancel the withdrawal'));
    await app.waitFor(find.text('Cancel the withdrawal?'));
    await app.waitFor(became('1,900.00', '2,400.00'));
    expect(find.text('Dec 24, 500.00'), findsOneWidget);
    expect(statusBecame('recovering', 'full'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('The withdrawal is cancelled'));
    await tester.pumpAndSettle();
    expect(app.server.savedIn(SavingsTarget.cushion), 240000);
    expect(find.text('Cancel the withdrawal'), findsNothing);
    expect(find.text('From a savings pot or the cushion'), findsOneWidget);

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    // The one with the first reason was cancelled by the change.
    expect(find.text('Car repair'), findsNWidgets(2));
    expect(find.text('The withdrawal is cancelled'), findsNWidgets(3));
    expect(find.text('Cancel the withdrawal'), findsNothing);
  });

  testApp('a spending above the pot has its large part, and is deleted', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = app.server.addTransaction(ids.pillow, -50000);
    app.server
      ..addTransfer(id, FromGoal(ids.laptop))
      ..take(id, FromGoal(ids.laptop))
      ..correct(id, 'assignment', null, FromGoal(ids.laptop).toJson());
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.waitFor(find.text('200.00 more was a large expense'));
    await app.tap(find.text('Open'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('from a savings pot'));
    expect(find.text('Large expense'), findsOneWidget);
    expect(find.text('200.00'), findsOneWidget);
    expect(
      find.text(
        'To correct the amount, the date or the account, delete it and record '
        'it again.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Change where it came from'));
    await app.waitFor(became('300.00', '0.00'));
    expect(find.text(_toZero), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Delete'));
    await app.waitFor(find.text('Delete the transaction?'));
    await app.submit();
    await app.waitFor(find.text('Accumulated'));
    await tester.pumpAndSettle();

    expect(find.text('300.00'), findsOneWidget);
    expect(find.text('The money is back'), findsOneWidget);
  });

  testApp('a withdrawal that another device has cancelled is not an error', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = app.server.addTransaction(ids.pillow, -50000);
    app.server
      ..addTransfer(id, const FromCushion('Gearbox failed'))
      ..take(id, const FromCushion('Gearbox failed'));
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Cancel the withdrawal'));
    await app.waitFor(find.text('Cancel the withdrawal?'));
    // The app does not know it yet.
    app.server.transfers.values.single['assignment'] = null;
    await app.submit();

    await app.waitFor(find.text('The withdrawal is cancelled'));
    expect(app.server.applied, isEmpty);
  });

  testApp('a difference of the balance did not come from a pot', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = app.server.addTransaction(
      ids.pillow,
      -50000,
      columns: {'kind': 'discrepancy', 'remaining': -50000},
    );
    app.server.addToReview(id, kind: 'discrepancy');
    await openReviewTab(app);
    await app.waitFor(find.text('Not accounted for'));
    await app.settle();

    expect(find.text('From a savings pot or the cushion'), findsNothing);
  });

  testApp('without a connection nothing can be taken', (tester, app) async {
    addFilled(app);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Take money out'));
    await app.tap(find.text('With Pillow, where the savings are'));
    await app.waitFor(find.byType(EntryScreen));
    // The choice is there only with the pots of the account.
    await app.waitFor(find.text('Continue'));
    await type(app, {'Amount': '100'});
    await app.goOffline();
    await app.waitFor(
      find.text('Savings can be changed only with a connection.'),
    );
    expect(app.canSubmit, isFalse);

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ButtonStyleButton>(
            find.ancestor(
              of: find.text('Take money out'),
              matching: find.byWidgetPredicate(
                (widget) => widget is ButtonStyleButton,
              ),
            ),
          )
          .enabled,
      isFalse,
    );
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('ru'), Brightness.dark),
  ]) {
    testApp('it fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final isRussian = locale.languageCode == 'ru';
      final ids = addFilled(app, cushionSize: 2400);
      final id = app.server.addTransaction(
        ids.pillow,
        -300000,
        columns: {'merchant': 'Autowerkstatt'},
      );
      const purpose = FromCushion('Gearbox failed on the road');
      app.server
        ..addTransfer(id, purpose)
        ..take(id, purpose);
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
      await app.tap(
        find.text(isRussian ? 'Подушка безопасности' : 'Emergency cushion'),
      );
      await check('the cushion');
      await app.tap(find.text(isRussian ? 'Открыть' : 'Open'));
      await app.waitFor(find.byType(TransactionScreen));
      await check('the transaction');
      await app.tap(
        find.text(
          isRussian ? 'Изменить, откуда деньги' : 'Change where it came from',
        ),
      );
      await app.waitFor(find.byType(ChoiceOption));
      await check('the change');
      await app.tap(find.byTooltip(isRussian ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();
      await app.tap(
        find.text(isRussian ? 'Отменить снятие' : 'Cancel the withdrawal'),
      );
      await check('the cancellation');
    });
  }
}
