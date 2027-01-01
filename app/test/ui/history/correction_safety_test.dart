import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/assign/cancel_withdrawal_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_builder.dart';
import 'package:vektor_app/src/ui/feed/feed_notes.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/savings/pot_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../entry/entry_support.dart';
import 'history_support.dart';

const _command = 'POST /v1/commands';
const _people = PeopleUnexpected();

/// What another device or a correction of it says about the closed period.
const _reserveNow =
    'The plan of the closed period does not change. The contingency reserve is '
    'corrected now.';

void main() {
  /// 80 of the 100 in the trip are spent.
  Future<PlanIds> openSpent(AppHarness app) async {
    final ids = await openPlan(app);
    addSaved(app, ids, savedFor(ids));
    final spent = app.server.addTransaction(ids.savings, -8000);
    app.server
      ..addTransfer(spent, FromGoal(ids.trip))
      ..take(spent, FromGoal(ids.trip));

    return ids;
  }

  /// Both sides of a transfer out of the trip.
  void takeFromTrip(AppHarness app, PlanIds ids, String debit, String credit) {
    final server = app.server;
    final transfer = server.addTransfer(debit, FromGoal(ids.trip));
    server.transfers[transfer]!['credit_tx'] = credit;
    server.transactions[credit]!['transfer_id'] = transfer;
    server.take(debit, FromGoal(ids.trip));
  }

  Future<void> chooseCash(AppHarness app) async {
    await app.tap(
      find.descendant(
        of: find.byType(AccountField),
        matching: find.text('Card'),
      ),
    );
    await app.tap(find.text('Cash').last);
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.tester.pumpAndSettle();
  }

  group('UC-25: a transfer with a hold whose money is set aside', () {
    testApp('is deleted only after the assignment is cancelled', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids), debit: {'status': 'hold'});
      await openDelete(app, '-100.00');

      expect(app.canSubmit, isFalse);
      expect(find.text('First cancel the assignment.'), findsOneWidget);
      expect(
        find.text(
          'First cancel the assignment. Then only this side is deleted, the '
          'other one stays.',
        ),
        findsOneWidget,
      );
      expect(find.byType(BecameText), findsNothing);

      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await tester.pumpAndSettle();
      expect(became('100.00', '0.00'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await app.waitUntil(() => app.canSubmit);
      await tester.pumpAndSettle();
      expect(became('1,000.00', '1,100.00'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.byType(HistoryScreen));
      expect(app.server.applied.last['type'], 'deleteTransaction');
    });

    testApp('gives the money back first when it is spent', (tester, app) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      final server = app.server;
      final spent = server.addTransaction(
        ids.savings,
        -3000,
        columns: {'status': 'hold'},
      );
      final back = server.addTransaction(ids.card, 3000);
      takeFromTrip(app, ids, spent, back);
      await openDelete(app, '-30.00', account: 'Pillow');

      expect(app.canSubmit, isFalse);
      expect(
        find.text('First put the money back into the savings.'),
        findsOneWidget,
      );
      await app.tap(find.text('Put the money back'));
      await app.waitFor(find.byType(CancelWithdrawalScreen));
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await app.waitUntil(() => app.canSubmit);
    });

    testApp('that this device does not know yet is refused with a way out', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, const OwnTransfer(), debit: {'status': 'hold'});
      await openDelete(app, '-100.00');
      app.server.commandRefusal = (
        'invalidPayload',
        {'field': 'payload.transactionId'},
      );
      await app.submit();

      await app.waitFor(find.text('This transfer has changed your savings'));
      expect(
        find.textContaining('First cancel the assignment.'),
        findsOneWidget,
      );
    });
  });

  group('UC-25: only what is corrected here changes', () {
    testApp('not the amount that another device has corrected', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final (from, to) = addSaved(app, ids, savedFor(ids));
      await openEdit(app, '-100.00');

      final server = app.server;
      server.transactions[from]!['amount'] = -6000;
      server.transactions[to]!['amount'] = 6000;
      server.transfers.values.single['assignment'] = savedFor(ids, 60).toJson();
      server.change();
      await app.settle();
      await chooseCash(app);

      expect(became('1,000.00', '1,060.00'), findsOneWidget);
      expect(became('60.00', '100.00'), findsNothing);
      await app.submit();
      await app.waitFor(find.byType(TransactionScreen));
      expect(payload(app), {
        'transactionId': from,
        'otherSideId': to,
        'accountId': ids.cash,
      });
    });

    testApp('not the day that another device has corrected', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final server = app.server;
      server
        ..addClosedPeriod(
          '2026-11-15',
          '2026-12-15',
          payoutId: server.addPayout('2026-11-15', 240000),
        )
        ..addOpenPeriod('2026-12-15');
      final id = server.addTransaction(
        card,
        -3000,
        columns: {'assignment': _people.toJson()},
      );
      await openEdit(app, '-30.00');

      server.transactions[id]!
        ..['occurred_on'] = '2026-12-10'
        ..['occurred_at'] = '2026-12-10T10:00:00.000Z';
      server.change();
      await app.settle();
      await chooseCash(app);

      // It is in the closed period, and stays there with its amount.
      await app.waitFor(find.text('Period closed'));
      expect(find.text(_reserveNow), findsNothing);
      await enter(app, '20');
      expect(find.text(_reserveNow), findsOneWidget);
    });
  });

  group('UC-25: a deletion', () {
    testApp('offers nothing before it knows what changes', (tester, app) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      await openPage(app, '-100.00');
      await tester.ensureVisible(find.text('Delete'));
      await tester.pump();
      await tester.tap(find.text('Delete'));
      await tester.pump();

      // A new screen is laid out unseen for its first frame.
      Finder onIt(String text) => find.descendant(
        of: find.byType(DeleteTransactionScreen, skipOffstage: false),
        matching: find.text(text, skipOffstage: false),
        skipOffstage: false,
      );
      expect(onIt('Loading your data'), findsOneWidget);
      expect(onIt('Keep'), findsNothing);
      await app.waitFor(find.text('Keep'));
    });

    testApp('whose answer was lost says that it is done', (tester, app) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      await openDelete(app, '-100.00');
      app.server.losesAnswerTo = _command;
      await app.submit();

      await app.waitFor(find.text('The transaction is deleted'));
      expect(find.textContaining('spent already'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);

      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.byType(HistoryScreen));
      await app.waitUntil(
        () => find.byType(TransactionScreen).evaluate().isEmpty,
      );
    });

    testApp('whose answer comes after its data shows what was sent', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final (from, _) = addSaved(app, ids, savedFor(ids));
      await openDelete(app, '-100.00');
      final answer = Completer<void>();
      app.server.beforeAnswer = (request) async {
        if (request == _command) await answer.future;
      };
      await app.submit();
      await app.waitUntil(
        () => app.server.transactions[from]!['deleted_at'] != null,
      );
      await app.settle();

      expect(find.textContaining('spent already'), findsNothing);
      expect(became('100.00', '0.00'), findsOneWidget);
      answer.complete();
      await app.waitFor(find.byType(HistoryScreen));
    });

    testApp('of one that another device has deleted says so', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final (from, to) = addSaved(app, ids, savedFor(ids));
      await openDelete(app, '-100.00');

      for (final side in [from, to]) {
        app.server.transactions[side]!['deleted_at'] =
            '2026-12-24T12:00:00.000Z';
      }
      app.server.change();

      await app.waitFor(find.text('This transaction is not here any more'));
      expect(find.textContaining('spent already'), findsNothing);
    });

    testApp('of a transfer between everyday accounts is no spending', (
      tester,
      app,
    ) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      final server = app.server;
      final from = server.addTransaction(card, -10000, at: beforeBalances);
      final to = server.addTransaction(cash, 10000, at: beforeBalances);
      server.join(from, to);
      await openDelete(app, '-100.00');

      expect(find.text('Card stays 1,000.00'), findsOneWidget);
      expect(find.text('Cash stays 200.00'), findsOneWidget);
      expect(find.textContaining('everyday spending'), findsNothing);
    });

    testApp('first says why the balance stays, then what it counts as', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(card, -3000, at: beforeBalances);
      await openDelete(app, '-30.00');

      final tops = [
        for (final text in [
          'Card stays 1,000.00',
          'The balance of Card is from',
          '30.00 will count as everyday spending.',
        ])
          tester.getTopLeft(find.textContaining(text)).dy,
      ];
      expect(tops, [...tops]..sort());
    });

    testApp('shows no new balances when it is not possible, but the way to the '
        'pot', (tester, app) async {
      await openSpent(app);
      await openDelete(app, '-100.00');

      expect(app.canSubmit, isFalse);
      expect(
        find.text('First cancel the spending of this money.'),
        findsOneWidget,
      );
      expect(find.byType(BecameText), findsNothing);
      await app.tap(find.text('Open “Trip”'));
      await app.waitFor(find.byType(PotScreen));
    });

    testApp('from the page of the transaction says that it is done', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(card, -3000);
      await openDelete(app, '-30.00');
      await app.submit();

      await app.waitFor(find.text('The transaction is deleted'));
      expect(find.byType(HistoryScreen), findsOneWidget);
    });

    testApp('without a connection leaves the buttons in their places', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(card, -3000);
      await openDelete(app, '-30.00');
      await app.goOffline();
      await app.waitFor(find.byType(OfflineMark));
      await tester.pumpAndSettle();
      final button = find.byType(FilledButton);
      final was = tester.getRect(button);

      await app.submit();
      await app.waitFor(find.text('Server connection needed'));
      await tester.pumpAndSettle();

      expect(was.contains(tester.getCenter(button)), isTrue);
      expect(
        tester.getTopLeft(find.text('Keep')).dy,
        greaterThan(tester.getRect(button).bottom),
      );
    });

    testApp('of a merged one is red, and says what it does to all of it', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final first = app.server.addTransaction(card, -4500);
      app.server.addTransaction(
        card,
        -4500,
        columns: {'merged_into': first, 'source': 'notification'},
      );
      await openDelete(app, '-45.00');

      expect(
        tester
            .widget<SecondaryButton>(
              find.widgetWithText(SecondaryButton, 'Delete'),
            )
            .isDestructive,
        isTrue,
      );
      expect(find.text('If you delete it'), findsOneWidget);
      expect(find.text('The records cannot be brought back.'), findsOneWidget);
    });
  });

  testApp('UC-25: the day of a spending is that of the side that has spent', (
    tester,
    app,
  ) async {
    final ids = await openPlan(app);
    final server = app.server;
    // 50 were there on Dec 20, 100 more came later.
    server.addOpening(
      SavingsTarget.goal(ids.trip),
      5000,
      at: '2026-12-01T10:00:00.000Z',
    );
    addSaved(app, ids, savedFor(ids));
    final spent = server.addTransaction(
      ids.savings,
      -8000,
      at: '2026-12-20T10:00:00.000Z',
      on: '2026-12-20',
    );
    takeFromTrip(app, ids, spent, server.addTransaction(ids.card, 8000));
    server.savingsEvents.last['amount'] = -5000;
    await openEdit(app, '+80.00');

    await enter(app, '90');

    expect(became('1,000.00', '1,010.00'), findsOneWidget);
    expect(became('100.00', '60.00'), findsNothing);
  });

  testApp('UC-25: an account of the archive keeps its name', (
    tester,
    app,
  ) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    final from = app.server.addTransaction(card, -3000);
    app.server.join(from, app.server.addTransaction(cash, 3000));
    await openPage(app, '-30.00');
    await archive(app, cash);

    for (final (action, screen) in [
      ('Edit', EditTransactionScreen),
      ('Delete', DeleteTransactionScreen),
    ]) {
      await app.tap(find.text(action));
      await app.waitFor(find.byType(screen));
      await tester.pumpAndSettle();

      expect(find.text('Transfer to Cash'), findsOneWidget);
      if (screen == DeleteTransactionScreen) {
        expect(find.textContaining('Cash\n'), findsOneWidget);
      }
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.byType(TransactionScreen));
    }
  });

  testApp('UC-25: without a connection a correction says so before', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server.addTransaction(card, -3000);
    await openPage(app, '-30.00');
    await app.goOffline();

    for (final (action, screen) in [
      ('Edit', EditTransactionScreen),
      ('Delete', DeleteTransactionScreen),
    ]) {
      await app.tap(find.text(action));
      await app.waitFor(find.byType(screen));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(screen),
          matching: find.byType(OfflineMark),
        ),
        findsOneWidget,
      );
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.byType(TransactionScreen));
    }
  });

  testApp('UC-25: a payout whose period was closed says it at the button', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final server = app.server;
    final payoutId = server.addPayout('2026-12-15', 250000);
    server.addOpenPeriod('2026-12-15', payoutId: payoutId);
    server.review(server.addTransaction(card, 250000), Payout(payoutId));
    await openPage(app, '+2,500.00');
    await app.tap(find.text('Correct the amount'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await enter(app, '2400');
    await tester.enterText(find.byType(TextField).last, 'A typo');
    await tester.pumpAndSettle();

    server.commandRefusal = ('closedPeriodsNotRewritten', const {});
    await app.submit();
    await app.waitFor(find.text('Closed periods are not rewritten'));

    expect(find.text('The period of this payout is closed.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
  });

  for (final isTransfer in [false, true]) {
    testApp('UC-25: a hold says why it stays, its other side: $isTransfer', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      if (isTransfer) {
        addSaved(app, ids, const OwnTransfer(), debit: {'status': 'hold'});
      } else {
        app.server.addTransaction(
          ids.card,
          -10000,
          columns: {'status': 'hold'},
        );
      }
      await openPage(app, '-100.00');

      expect(
        find.textContaining('The bank has not posted it yet, so'),
        isTransfer ? findsNothing : findsOneWidget,
      );
      expect(
        find.textContaining('The bank has not posted it or its other side'),
        isTransfer ? findsOneWidget : findsNothing,
      );
    });
  }

  group('UC-14: "Cancel assignment"', () {
    for (final isClosed in [false, true]) {
      testApp('names the payment, its period is closed: $isClosed', (
        tester,
        app,
      ) async {
        final (:card, cash: _, savings: _) = await openFeed(app);
        final server = app.server;
        final rent = server.addPlanVersion(
          MandatoryPayment(
            name: 'Rent',
            amount: euros(30),
            frequency: const EveryPeriod(20),
            accountId: card,
          ),
        );
        final day = LocalDate(2026, 12, 20);
        final period = isClosed
            ? server.addClosedPeriod('2026-11-24', '2026-12-24')
            : server.addOpenPeriod('2026-12-15');
        server
          ..addMark(ItemRef(rent, day), 'paid', periodId: period)
          ..addTransaction(
            card,
            -3000,
            columns: {'assignment': PaymentPaid(rent, day).toJson()},
          );
        await openPage(app, '-30.00');
        await app.waitFor(find.text('mandatory payment: Rent'));

        await app.tap(find.text('Cancel assignment'));
        await app.waitFor(find.byType(CancelAssignmentScreen));
        await tester.pumpAndSettle();
        if (isClosed) {
          expect(app.canSubmit, isFalse);
          expect(
            find.text('It has paid a payment of a closed period'),
            findsWidgets,
          );

          return;
        }

        expect(
          find.text('Rent: the payment will be unpaid again.'),
          findsOneWidget,
        );
        await app.submit();
        await app.waitFor(find.textContaining('“Rent” is unpaid again.'));
      });
    }

    testApp('names the event', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final gifts = app.server.addPlanVersion(
        YearlyEvent(
          name: 'Gifts',
          amount: euros(150),
          date: LocalDate(2026, 12, 25),
          repeats: true,
        ),
      );
      app.server.addTransaction(
        card,
        -3000,
        columns: {'assignment': EventSpend(gifts).toJson()},
      );
      await openPage(app, '-30.00');
      await app.waitFor(find.text('yearly event: Gifts'));

      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await tester.pumpAndSettle();
      expect(became('30.00', '0.00'), findsOneWidget);
      await app.submit();
      await app.waitFor(
        find.textContaining('It does not count as spent for “Gifts” any more.'),
      );
    });

    testApp('is not sent when the pot does not have the money any more', (
      tester,
      app,
    ) async {
      await openSpent(app);
      await openPage(app, '-100.00');
      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await tester.pumpAndSettle();

      expect(app.canSubmit, isFalse);
      expect(find.text('Open “Trip”'), findsOneWidget);
      expect(find.byType(BecameText), findsNothing);
    });

    testApp(
      'of an expense for people of a closed period corrects the reserve',
      (tester, app) async {
        final (:card, cash: _, savings: _) = await openFeed(app);
        app.server
          ..addClosedPeriod(
            '2026-11-15',
            '2026-12-15',
            payoutId: app.server.addPayout('2026-11-15', 240000),
          )
          ..addTransaction(
            card,
            -3000,
            at: '2026-12-10T10:00:00.000Z',
            on: '2026-12-10',
            columns: {'assignment': _people.toJson()},
          );
        await openPage(app, '-30.00');
        await app.tap(find.text('Cancel assignment'));
        await app.waitFor(find.byType(CancelAssignmentScreen));

        await app.waitFor(find.text(_reserveNow));
      },
    );

    testApp('whose answer was lost says that it is done', (tester, app) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      await openPage(app, '-100.00');
      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await tester.pumpAndSettle();
      app.server.losesAnswerTo = _command;
      await app.submit();

      await app.waitFor(find.text('The assignment is cancelled'));
      expect(find.text('100.00 is taken out of “Trip”.'), findsOneWidget);
      expect(find.text('It is something else now'), findsNothing);

      await app.tap(find.byTooltip('Back'));
      await app.waitFor(
        find.textContaining('It is just a transfer between your accounts now'),
      );
    });

    testApp('of what another device has changed says so', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final id = app.server.addTransaction(
        card,
        -3000,
        columns: {'assignment': _people.toJson()},
      );
      await openPage(app, '-30.00');
      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));

      app.server
        ..review(id, const LargeOther())
        ..change();
      await app.waitFor(find.text('It is something else now'));
      expect(find.byType(FilledButton), findsNothing);
    });
  });
}
