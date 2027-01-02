import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/payout/replace_transaction_screen.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/payout.dart';
import '../../support/savings.dart';
import '../entry/entry_support.dart';
import 'history_support.dart';

void main() {
  group('UC-25: an edit of a transfer', () {
    testApp('changes both sides and the pot, and says so before', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final (from, to) = addSaved(app, ids, savedFor(ids));
      await openEdit(app, '-100.00');
      expect(
        find.text(
          'The amount and the day change on both sides of the transfer, the '
          'account only on this one: Card.',
        ),
        findsOneWidget,
      );

      await enter(app, '60');
      expect(became('1,000.00', '1,040.00'), findsOneWidget);
      expect(became('5,000.00', '4,960.00'), findsOneWidget);
      expect(became('100.00', '60.00'), findsOneWidget);
      expect(find.text('Trip'), findsOneWidget);

      await app.submit();
      await app.waitFor(find.byType(TransactionScreen));
      await tester.pumpAndSettle();
      expect(payload(app), {
        'transactionId': from,
        'otherSideId': to,
        'amount': {'minor': -6000, 'currency': 'EUR'},
      });
      expect(find.text('-60.00'), findsOneWidget);
    });

    testApp('keeps the side of the savings on their account', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      await openEdit(app, '+100.00', account: 'Pillow');

      expect(
        find.text(
          'The account stays: the savings of this transaction are on it.',
        ),
        findsOneWidget,
      );
      expect(find.text('Pillow'), findsWidgets);
    });

    testApp('does not offer the account of the other side', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, const OwnTransfer());
      await openEdit(app, '-100.00');
      await app.tap(find.text('Card').last);
      await app.waitFor(find.text('Search'));
      await tester.pumpAndSettle();

      expect(find.text('Cash'), findsOneWidget);
      expect(find.text('Pillow'), findsNothing);
    });

    testApp('cannot have another amount when it is for several pots', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids, 60, 40));
      await openEdit(app, '-100.00');

      expect(
        find.text(
          'The amount is shared out between several savings pots. To correct '
          'it, cancel the assignment first, then share it out again.',
        ),
        findsOneWidget,
      );
      expect(find.byType(AmountField), findsNothing);
      expect(
        find.textContaining('The day changes on both sides'),
        findsOneWidget,
      );
      expect(find.text('When'), findsOneWidget);

      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await app.submit();
      await app.waitFor(find.byType(AmountField));
      expect(
        find.text(
          'The assignment is cancelled. Correct the amount, then share it out '
          'again.',
        ),
        findsOneWidget,
      );
      expect(app.server.savedIn(SavingsTarget.goal(ids.trip)), 0);
    });

    testApp('is not sent when the pot does not have the money any more', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      final spent = app.server.addTransaction(ids.savings, -8000);
      app.server
        ..addTransfer(spent, FromGoal(ids.trip))
        ..take(spent, FromGoal(ids.trip));
      await openEdit(app, '-100.00');

      await enter(app, '70');
      expect(
        find.text(
          'Trip: the money has been spent already. First cancel that spending: '
          'it is in the history of the savings pot.',
        ),
        findsOneWidget,
      );
      expect(app.canSubmit, isFalse);

      await enter(app, '80');
      expect(became('20.00', '0.00'), findsOneWidget);
      expect(app.canSubmit, isTrue);
    });

    testApp('that another device has joined asks to look again', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final from = app.server.addTransaction(ids.card, -10000);
      await openEdit(app, '-100.00');
      await enter(app, '60');
      expect(find.textContaining('changed on another device'), findsNothing);

      final to = app.server.addTransaction(ids.cash, 10000);
      app.server
        ..join(from, to)
        ..change();
      await app.waitFor(
        find.text('The transfer was changed on another device'),
      );
      expect(
        find.text('Check what will change and press the button again.'),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(became('200.00', '160.00'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.byType(TransactionScreen));
      expect(payload(app)['otherSideId'], to);
    });

    testApp('that this device does not know yet is refused with a reason', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      app.server.addTransaction(ids.card, -10000);
      await openEdit(app, '-100.00');
      await enter(app, '60');
      app.server.commandRefusal = (
        'invalidPayload',
        {'field': 'payload.otherSideId'},
      );
      await app.submit();

      await app.waitFor(
        find.text('The transfer was changed on another device'),
      );
    });
  });

  testApp('UC-25: another amount of a spending from a pot is counted again', (
    tester,
    app,
  ) async {
    final ids = await openPlan(app);
    addSaved(app, ids, savedFor(ids, 300), minor: 30000);
    final spent = app.server.addTransaction(ids.savings, -8000);
    app.server
      ..addTransfer(spent, FromGoal(ids.trip))
      ..take(spent, FromGoal(ids.trip));
    await openEdit(app, '-80.00', account: 'Pillow');

    await enter(app, '50');
    expect(became('220.00', '250.00'), findsOneWidget);

    // More than there is.
    await enter(app, '350');
    expect(became('220.00', '0.00'), findsOneWidget);
    expect(
      find.text(
        'The savings pot will go to 0, 50.00 will become a large expense',
      ),
      findsOneWidget,
    );
  });

  testApp('UC-25: a line of a statement has a day, but no time', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(
      card,
      -3000,
      columns: {'source': 'statement', 'occurred_at': null},
    );
    await openEdit(app, '-30.00');

    await app.tap(find.text('Dec 24').last);
    await app.waitFor(find.byType(CalendarDatePicker));
    await tester.pumpAndSettle();
    await app.tap(find.text('22').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsNothing);
    await app.submit();
    await app.waitFor(find.byType(TransactionScreen));
    await tester.pumpAndSettle();

    expect(payload(app), {'transactionId': id, 'date': '2026-12-22'});
    await tester.ensureVisible(find.text('Time changed'));
    await tester.pumpAndSettle();
    expect(became('Dec 24', 'Dec 22'), findsOneWidget);
  });

  testApp('UC-25: of an unknown one for people only the amount changes', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(
      card,
      -3000,
      columns: {
        'kind': 'discrepancy',
        'remaining': -3000,
        'assignment': const PeopleUnexpected().toJson(),
      },
    );
    await openEdit(app, '-30.00');

    expect(
      find.text('The day and the account stay: they are those of the balance.'),
      findsOneWidget,
    );
    expect(find.text('When'), findsNothing);
    await enter(app, '20');
    await app.submit();
    await app.waitFor(find.byType(TransactionScreen));
    expect(payload(app), {
      'transactionId': id,
      'amount': {'minor': -2000, 'currency': 'EUR'},
    });
  });

  group('UC-25: another day of an expense for people', () {
    const people = '00000000-0000-4000-b000-000000000000';

    for (final (name, from, to, left) in [
      ('to the open period from the initial one', 10, 20, ('180.00', '150.00')),
      ('from the open period to the initial one', 20, 10, ('150.00', '180.00')),
    ]) {
      testApp('$name changes the line, not the reserve', (tester, app) async {
        final isOpen = from == 20;
        final ids = await openPlan(
          app,
          reserve: ReserveView(
            accountId: '00000000-0000-4000-b000-000000000009',
            amount: euros(120),
            line: euros(180),
            lineLeft: euros(isOpen ? 150 : 180),
            expenses: [
              if (isOpen)
                CoveredExpense(
                  transactionId: people,
                  byLine: euros(30),
                  byReserve: euros(0),
                ),
            ],
          ),
        );
        final server = app.server;
        server
          ..addClosedPeriod('2026-11-15', '2026-12-15', kind: 'initial')
          ..addOpenPeriod(
            '2026-12-15',
            payoutId: server.addPayout('2026-12-15', 240000),
          );
        final id = server.addTransaction(
          ids.card,
          -3000,
          at: '2026-12-${from}T10:00:00.000Z',
          on: '2026-12-$from',
          columns: {'assignment': const PeopleUnexpected().toJson()},
        );
        expect(id, people);
        await openEdit(app, '-30.00');
        await app.tap(find.textContaining('Dec $from, '));
        await app.waitFor(find.byType(CalendarDatePicker));
        await tester.pumpAndSettle();
        await app.tap(find.text('$to').hitTestable());
        await app.tap(find.text('OK'));
        await app.waitFor(find.byType(TimePickerDialog));
        await tester.pumpAndSettle();
        await app.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.text('People, unexpected: left'), findsOneWidget);
        expect(became(left.$1, left.$2), findsOneWidget);
        expect(find.text('Contingency reserve'), findsNothing);
        expect(
          find.text('Only its fact will change, the plan does not change.'),
          findsOneWidget,
        );
      });
    }
  });

  group('UC-25: the inflow of a payout', () {
    Future<String> openPayout(AppHarness app) async {
      final plan = addPayoutPlan(app.server);
      final server = app.server;
      final inflow = server.addTransaction(
        plan.card,
        250000,
        columns: {'source': 'notification'},
      );
      server.payouts.single['transaction_id'] = inflow;
      server.review(inflow, Payout(server.payouts.single['id']! as String));
      await app.show();
      await app.signIn();
      await openPage(app, '+2,500.00');
      await app.waitFor(find.text('Correct the amount'));

      return inflow;
    }

    testApp('cannot be deleted, and it says what to do', (tester, app) async {
      await openPayout(app);

      expect(
        tester
            .widget<WarningBlock>(
              find.widgetWithText(
                WarningBlock,
                'It cannot be deleted: it is a payout',
              ),
            )
            .tone,
        Tone.info,
      );
      expect(
        find.text(
          'The amount can be corrected, the transaction can be replaced.',
        ),
        findsOneWidget,
      );
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Edit'), findsNothing);

      await app.tap(find.text('Replace the transaction'));
      await app.waitFor(find.byType(ReplaceTransactionScreen));
    });

    testApp('gets another amount with a reason', (tester, app) async {
      final inflow = await openPayout(app);
      await app.tap(find.text('Correct the amount'));
      await app.waitFor(find.byType(EditTransactionScreen));
      await tester.pumpAndSettle();
      expect(find.text('When'), findsNothing);
      expect(
        find.text(
          'The payout gets the same amount, and the plan is counted from it. '
          'The day and the account stay.',
        ),
        findsOneWidget,
      );

      await enter(app, '2400');
      expect(became('2,500.00', '2,400.00'), findsOneWidget);
      expect(find.text('Write the reason.'), findsOneWidget);
      expect(app.canSubmit, isFalse);
      await tester.enterText(find.byType(TextField).last, ' A typo ');
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.byType(TransactionScreen));

      expect(payload(app), {
        'transactionId': inflow,
        'amount': {'minor': 240000, 'currency': 'EUR'},
        'reason': 'A typo',
      });
      expect(app.server.payouts.single['amount'], 240000);
    });
  });

  group('UC-25: a deletion', () {
    testApp('of a transfer takes back what it has set aside', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids, 60, 40));
      await openDelete(app, '-100.00');

      expect(became('60.00', '0.00'), findsOneWidget);
      expect(became('40.00', '0.00'), findsOneWidget);
      expect(became('5,000.00', '4,900.00'), findsOneWidget);
    });

    testApp('is not sent when the pot does not have the money any more', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids));
      final spent = app.server.addTransaction(ids.savings, -8000);
      app.server
        ..addTransfer(spent, FromGoal(ids.trip))
        ..take(spent, FromGoal(ids.trip));
      await openDelete(app, '-100.00');

      expect(
        find.textContaining('Trip: the money has been spent already.'),
        findsOneWidget,
      );
      expect(app.canSubmit, isFalse);
    });

    for (final isClosed in [false, true]) {
      testApp('of the expense of a payment of '
          '${isClosed ? 'a closed' : 'the open'} period says what the payment '
          'becomes', (tester, app) async {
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
        await openDelete(app, '-30.00');

        expect(
          find.text('Rent: the payment will be unpaid again.'),
          isClosed ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('Rent: the payment stays paid, its period is closed.'),
          isClosed ? findsOneWidget : findsNothing,
        );
      });
    }

    testApp('of an expense for an event says what is spent then', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final gift = app.server.addPlanVersion(
        YearlyEvent(
          name: 'Gifts',
          amount: euros(150),
          date: LocalDate(2026, 12, 25),
          repeats: true,
        ),
      );
      for (final minor in [-3000, -5000]) {
        app.server.addTransaction(
          card,
          minor,
          columns: {'assignment': EventSpend(gift).toJson()},
        );
      }
      await openDelete(app, '-30.00');

      expect(find.text('Gifts: spent'), findsOneWidget);
      expect(became('80.00', '50.00'), findsOneWidget);
    });

    testApp('of an expense that was named when its account was in the archive '
        'changes nothing for the event', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final gift = app.server.addPlanVersion(
        YearlyEvent(
          name: 'Gifts',
          amount: euros(150),
          date: LocalDate(2026, 12, 25),
          repeats: true,
        ),
      );
      final event = EventSpend(gift).toJson();
      for (final (minor, at) in [(-3000, '13:00'), (-5000, '11:00')]) {
        final id = app.server.addTransaction(
          card,
          minor,
          columns: {'assignment': event},
        );
        app.server
          ..correct(id, 'assignment', null, event)
          ..transactionHistory.last['at'] = '2026-12-24T$at:00.000Z';
      }
      app.server.change();
      await app.tap(find.widgetWithText(AccountLink, 'Card'));
      await app.waitFor(find.byType(TransactionLine));
      app.server.archiveAccount(card);
      await app.waitFor(find.text('Not part of any calculation'));

      for (final (amount, isCounted) in [('-30.00', false), ('-50.00', true)]) {
        await app.tap(find.widgetWithText(TransactionLine, amount));
        await app.waitFor(find.byType(TransactionScreen));
        await app.waitFor(find.text('Delete'));
        await app.tap(find.text('Delete'));
        await app.waitFor(find.byType(DeleteTransactionScreen));
        await app.waitFor(find.text('Keep'));
        await tester.pumpAndSettle();
        expect(
          find.text('Gifts: spent'),
          isCounted ? findsOneWidget : findsNothing,
        );
        await app.tap(find.text('Keep'));
        await tester.pumpAndSettle();

        await app.tap(find.text('Edit'));
        await app.waitFor(find.byType(EditTransactionScreen));
        await app.waitFor(find.text('Save'));
        await enter(app, '20');
        expect(
          find.text('Gifts: spent'),
          isCounted ? findsOneWidget : findsNothing,
        );
        await app.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await app.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
      }
    });

    testApp('of one for people gives the reserve and the line back', (
      tester,
      app,
    ) async {
      const people = '00000000-0000-4000-b000-000000000000';
      final ids = await openPlan(
        app,
        reserve: ReserveView(
          accountId: '00000000-0000-4000-b000-000000000009',
          amount: euros(120),
          line: euros(180),
          lineLeft: euros(0),
          expenses: [
            CoveredExpense(
              transactionId: people,
              byLine: euros(180),
              byReserve: euros(60),
            ),
          ],
        ),
      );
      final id = app.server.addTransaction(
        ids.card,
        -24000,
        at: beforeBalances,
        columns: {'assignment': const PeopleUnexpected().toJson()},
      );
      expect(id, people);
      await openPage(app, '-240.00');
      expect(
        find.text('from the line 180.00, from the reserve 60.00'),
        findsOneWidget,
      );
      await app.tap(find.text('Delete'));
      await app.waitFor(find.text('What will change'));
      await tester.pumpAndSettle();

      expect(became('120.00', '180.00'), findsOneWidget);
      expect(became('0.00', '180.00'), findsOneWidget);
      expect(find.text('Card stays 1,000.00'), findsOneWidget);
      expect(
        find.text('240.00 will count as everyday spending.'),
        findsOneWidget,
      );
    });

    for (final (name, firstAt, isCounted) in [
      ('older than the first balance', DateTime.utc(2026, 12, 24, 8, 1), false),
      (
        'of the moment of the first balance',
        DateTime.utc(2026, 12, 24, 8),
        false,
      ),
      ('after the first balance', DateTime.utc(2026, 12, 24, 7, 59), true),
      ('with a server that does not say which is the first', null, true),
    ]) {
      testApp('#129 of one $name says ${isCounted ? '' : 'nothing '}of the '
          'everyday spending', (tester, app) async {
        final (:card, cash: _, savings: _) = await openFeed(app);
        if (firstAt != null) app.server.firstAt[card] = firstAt;
        app.server.addTransaction(card, -3000, at: beforeBalances);
        await openDelete(app, '-30.00');

        expect(find.text('Card stays 1,000.00'), findsOneWidget);
        expect(
          find.textContaining('count as everyday'),
          isCounted ? findsOneWidget : findsNothing,
        );
      });
    }

    testApp('#129 follows a first balance that is entered later', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.firstAt[card] = DateTime.utc(2026, 12, 24, 9);
      app.server.addTransaction(card, -3000, at: beforeBalances);
      await openDelete(app, '-30.00');
      expect(find.textContaining('count as everyday'), findsNothing);

      app.server.firstAt[card] = DateTime.utc(2026, 12, 23, 9);
      app.server.change();

      await app.waitFor(find.text('30.00 will count as everyday spending.'));
    });

    testApp('of one for people of a closed period says that only the reserve '
        'changes', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addClosedPeriod(
          '2026-11-15',
          '2026-12-15',
          payoutId: app.server.addPayout('2026-11-15', 240000),
        )
        ..addTransaction(
          card,
          -24000,
          at: '2026-12-10T10:00:00.000Z',
          on: '2026-12-10',
          columns: {'assignment': const PeopleUnexpected().toJson()},
        );
      await openDelete(app, '-240.00');

      expect(
        find.text(
          'The plan of the closed period does not change. The contingency '
          'reserve is corrected now.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('count as everyday'), findsNothing);
    });

    testApp('of one for people of the initial period does not change the '
        'reserve', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addClosedPeriod('2026-11-15', '2026-12-15', kind: 'initial')
        ..addTransaction(
          card,
          -24000,
          at: '2026-12-10T10:00:00.000Z',
          on: '2026-12-10',
          columns: {'assignment': const PeopleUnexpected().toJson()},
        );
      await openDelete(app, '-240.00');

      expect(
        find.text('Only its fact will change, the plan does not change.'),
        findsOneWidget,
      );
    });

    testApp('of a hold is a cancellation by the bank', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final id = app.server.addTransaction(
        card,
        -3000,
        columns: {'status': 'hold'},
      );
      await openDelete(app, '-30.00');

      expect(
        find.text('It will count as cancelled by the bank.'),
        findsOneWidget,
      );
      await app.submit();
      await app.waitFor(find.byType(HistoryScreen));
      expect(app.server.transactions[id]!['status'], 'cancelled');
    });

    testApp('of an older hold gives its money back when the balance is that of '
        'the statement', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(
        card,
        -3000,
        at: beforeBalances,
        columns: {'status': 'hold'},
      );
      app.server.editFeed = (feed) => regular(
        FeedView(
          rev: feed.rev,
          computedFor: feed.computedFor,
          current: CurrentPeriodView(
            balances: [
              for (final balance in feed.current.balances)
                if (balance.accountId == card)
                  BalanceView(
                    accountId: card,
                    available: balance.available,
                    posted: balance.available + euros(30),
                    source: balance.source,
                    asOf: balance.asOf,
                    holds: euros(-30),
                  )
                else
                  balance,
            ],
          ),
          canSpend: feed.canSpend,
        ),
      );
      await openDelete(app, '-30.00');

      expect(became('1,000.00', '1,030.00'), findsOneWidget);
      expect(find.textContaining('everyday spending'), findsNothing);
    });

    testApp('of an unknown one makes it everyday', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(
        card,
        -3000,
        columns: {'kind': 'discrepancy', 'remaining': -3000},
      );
      await openDelete(app, '-30.00');

      expect(
        find.text(
          'It counts as everyday then, and you are not asked about it again.',
        ),
        findsOneWidget,
      );
    });

    for (final (name, account, amount, goes, stays) in [
      (
        'the hold',
        'Card',
        '-100.00',
        'Only this side is deleted, as cancelled by the bank. The other one '
            'stays and waits in "Review".',
        '5,000.00',
      ),
      (
        'the posted side',
        'Pillow',
        '+100.00',
        'Only this side is deleted. The other one, which the bank has not '
            'posted yet, stays. If the amount is large, it waits in "Review".',
        '1,000.00',
      ),
    ]) {
      testApp('of a transfer with a hold takes only $name', (
        tester,
        app,
      ) async {
        final ids = await openPlan(app);
        final (from, to) = addSaved(
          app,
          ids,
          const OwnTransfer(),
          debit: {'status': 'hold'},
        );
        await openDelete(app, amount, account: account);

        expect(find.text('Delete the transaction?'), findsOneWidget);
        expect(find.text(goes), findsOneWidget);
        expect(find.textContaining('Both records'), findsNothing);
        expect(
          find.byWidgetPredicate(
            (widget) => widget is BecameText && widget.was == stays,
          ),
          findsNothing,
        );

        await app.submit();
        await app.waitFor(find.byType(HistoryScreen));
        final (gone, left) = account == 'Card' ? (from, to) : (to, from);
        expect(payload(app), {'transactionId': gone, 'otherSideId': left});
        expect(app.server.transactions[left]!['deleted_at'], isNull);
      });
    }
  });

  group('UC-25: a merged transaction', () {
    Future<List<String>> openMerged(AppHarness app, {int others = 1}) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final first = app.server.addTransaction(card, -4500);
      final ids = [
        first,
        for (var i = 0; i < others; i++)
          app.server.addTransaction(
            card,
            -4500 - i,
            columns: {
              'merged_into': first,
              'source': i == 0 ? 'notification' : 'statement',
            },
          ),
      ];
      await openPage(app, '-45.00');

      return ids;
    }

    Future<void> openIt(AppHarness app, String action, Type screen) async {
      await app.tap(find.text(action));
      await app.waitFor(find.byType(screen));
      await app.tester.pumpAndSettle();
    }

    testApp('says that all its records change', (tester, app) async {
      await openMerged(app);
      await openIt(app, 'Edit', EditTransactionScreen);

      expect(
        find.textContaining('It is made of several records, all of them'),
        findsOneWidget,
      );
    });

    testApp('can be taken apart instead of a deletion', (tester, app) async {
      final [first, later] = await openMerged(app);
      await openIt(app, 'Delete', DeleteTransactionScreen);
      expect(find.text('It is merged from 2 records'), findsOneWidget);

      await app.submit();
      await app.waitFor(find.text('-45.00: two transactions'));
      expect(find.byType(TransactionScreen), findsOneWidget);
      expect(app.server.applied.single['type'], 'unmerge');
      expect(payload(app), {'transactionId': later});
      expect(app.server.transactions[first]!['deleted_at'], isNull);
    });

    testApp('goes with all its records', (tester, app) async {
      final ids = await openMerged(app);
      await openIt(app, 'Delete', DeleteTransactionScreen);

      await app.tap(find.text('Delete').last);
      await app.waitFor(find.byType(HistoryScreen));
      expect(app.server.applied.single['type'], 'deleteTransaction');
      expect(payload(app), {'transactionId': ids.first});
      expect(find.byType(TransactionLine), findsNothing);
    });

    testApp('of three names the record that is taken apart', (
      tester,
      app,
    ) async {
      final [_, _, line] = await openMerged(app, others: 2);
      await openIt(app, 'Delete', DeleteTransactionScreen);

      expect(find.text('It is merged from 3 records'), findsOneWidget);
      expect(find.text('Take apart: notification, -45.00'), findsOneWidget);
      await app.tap(find.text('Take apart: statement, -45.01'));
      await app.waitFor(find.byType(TransactionScreen));
      expect(payload(app), {'transactionId': line});
    });

    testApp('that a closed period is counted with stays merged, but can be '
        'deleted', (tester, app) async {
      await openMerged(app);
      await openIt(app, 'Delete', DeleteTransactionScreen);
      app.server.commandRefusal = ('closedPeriodsNotRewritten', const {});
      await app.submit();
      await app.waitFor(
        find.text(
          'A closed period is counted with it, so it cannot be taken apart.',
        ),
      );

      app.server.commandRefusal = null;
      await app.tap(find.text('Delete').last);
      await app.waitFor(find.byType(HistoryScreen));
      expect(app.server.applied.single['type'], 'deleteTransaction');
    });
  });

  testApp('UC-14: a transfer that goes back to the review waits there', (
    tester,
    app,
  ) async {
    final ids = await openPlan(app);
    final (_, to) = addSaved(app, ids, savedFor(ids));
    app.server.addToReview(to);
    app.server.reviewItems.values.single['status'] = 'reviewed';
    app.server.change();
    await openPage(app, '-100.00');

    await app.tap(find.text('Back to review'));
    await app.waitFor(find.text('Waits for review'));

    expect(find.text('Back to review'), findsNothing);
    expect(find.text('The assignment is cancelled'), findsNothing);
  });

  group('UC-14: "Cancel assignment"', () {
    final button = find.widgetWithText(TextButton, 'Cancel assignment');

    Future<void> openWith(AppHarness app, Assignment assignment) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(
        card,
        -3000,
        columns: {'assignment': assignment.toJson()},
      );
      await openPage(app, '-30.00');
    }

    Future<void> openCancel(AppHarness app) async {
      await app.tap(button);
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await app.waitFor(find.text('Cancel the assignment?'));
      await app.tester.pumpAndSettle();
    }

    testApp('of what was never in the review says what it is then', (
      tester,
      app,
    ) async {
      await openWith(app, const PeopleUnexpected());
      await openCancel(app);
      await app.submit();
      await app.waitFor(find.text('The assignment is cancelled'));

      expect(app.server.applied.single['type'], 'unassign');
      expect(payload(app)['assignment'], const PeopleUnexpected().toJson());
      expect(
        find.textContaining('It counts as an everyday expense now.'),
        findsOneWidget,
      );
      expect(button, findsNothing);
    });

    testApp('S-26c: on an archived account counts when that is back', (
      tester,
      app,
    ) async {
      const later =
          'The account is in the archive: the answer counts when it is '
          'restored';
      final ids = await openPlan(
        app,
        reserve: ReserveView(
          accountId: '00000000-0000-4000-b000-000000000009',
          amount: euros(120),
          line: euros(180),
          lineLeft: euros(150),
          expenses: [
            CoveredExpense(
              transactionId: '00000000-0000-4000-b000-000000000000',
              byLine: euros(30),
              byReserve: euros(0),
            ),
          ],
        ),
      );
      app.server.addTransaction(
        ids.card,
        -3000,
        columns: {'assignment': const PeopleUnexpected().toJson()},
      );
      await openPage(app, '-30.00');
      await openCancel(app);
      expect(became('150.00', '180.00'), findsOneWidget);
      expect(find.text(later), findsNothing);

      app.server.archiveAccount(ids.card);
      await app.waitFor(find.text(later));
      expect(became('150.00', '180.00'), findsNothing);
      await app.submit();
      await app.waitFor(find.text('The assignment is cancelled'));
      expect(find.textContaining('$later. '), findsOneWidget);
      expect(find.textContaining('the reserve any more'), findsNothing);
    });

    /// The expense has paid a payment of this period.
    Future<String> openPaid(AppHarness app) async {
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
      final paid = server.addTransaction(
        card,
        -3000,
        columns: {'assignment': PaymentPaid(rent, day).toJson()},
      );
      server
        ..addMark(
          ItemRef(rent, day),
          'paid',
          periodId: server.addOpenPeriod('2026-12-15'),
        )
        ..editFeed = (feed) => withPayments(feed, [
          PaymentView(
            itemId: rent,
            occurrence: day,
            amount: euros(30),
            mark: PaymentMark.paid,
            transactionId: paid,
          ),
        ]);
      await openPage(app, '-30.00');

      return card;
    }

    testApp('of a payment waits until the account is out of the archive', (
      tester,
      app,
    ) async {
      final card = await openPaid(app);
      final change = find.text('Change what it was');
      expect(button, findsOneWidget);
      expect(change, findsOneWidget);

      app.server.archiveAccount(card);
      await app.waitFor(find.text('Restore the account first'));
      expect(button, findsNothing);
      expect(change, findsNothing);
      expect(find.text('Delete'), findsOneWidget);

      await app.tap(find.text('Restore the account'));
      await app.waitFor(find.text('The account is back. Check its balance'));
      await app.waitUntil(
        () => find.text('Restore the account first').evaluate().isEmpty,
      );
      expect(app.server.applied.single['type'], 'restoreArchived');
      expect(button, findsOneWidget);
      expect(change, findsOneWidget);
    });

    testApp('of a payment says so, also when it is asked already', (
      tester,
      app,
    ) async {
      final card = await openPaid(app);
      await openCancel(app);
      app.server.commandRefusal = ('accountArchived', {'accountId': card});
      await app.submit();
      await app.waitFor(find.text('Restore the account first'));

      app.server
        ..commandRefusal = null
        ..archiveAccount(card);
      await app.waitFor(find.text('Restore the account'));
      expect(
        find.text('Rent: the payment will be unpaid again.'),
        findsNothing,
      );
      expect(app.canSubmit, isFalse);

      await app.tap(find.text('Restore the account'));
      await app.waitFor(find.text('Rent: the payment will be unpaid again.'));
      await app.submit();
      await app.waitFor(find.byType(TransactionScreen));
      expect(app.server.applied.last['type'], 'unassign');
    });

    testApp('is not offered for everyday', (tester, app) async {
      await openWith(app, const Everyday());

      expect(find.text('Edit'), findsOneWidget);
      expect(button, findsNothing);
    });

    testApp('of a transfer to a pot leaves a transfer', (tester, app) async {
      final ids = await openPlan(app);
      addSaved(app, ids, savedFor(ids, 60, 40));
      await openPage(app, '-100.00');
      expect(find.text('Set aside in “Trip”'), findsOneWidget);
      expect(find.text('60.00'), findsOneWidget);

      await openCancel(app);
      expect(became('60.00', '0.00'), findsOneWidget);
      expect(became('40.00', '0.00'), findsOneWidget);
      expect(app.server.applied, isEmpty);
      await app.submit();
      await app.waitFor(find.text('The assignment is cancelled'));
      expect(
        find.text(
          '60.00 is taken out of “Trip”. 40.00 is taken out of “Bike”. '
          'It is just a transfer between your accounts now, nothing is spent.',
        ),
        findsOneWidget,
      );
      expect(button, findsNothing);
      expect(app.server.savedIn(SavingsTarget.goal(ids.trip)), 0);
    });

    for (final (code, text) in [
      ('savingsUsed', 'These savings cannot be changed any more'),
      ('closedPeriodsNotRewritten', 'It has paid a payment of a closed period'),
    ]) {
      testApp('a refusal is explained: $code', (tester, app) async {
        await openWith(app, const PeopleUnexpected());
        app.server.commandRefusal = (code, const {});

        await openCancel(app);
        await app.submit();
        await app.waitFor(find.text(text));
        await app.tap(find.text('Leave as it is'));
        await app.waitFor(find.byType(TransactionScreen));
        expect(tester.widget<TextButton>(button).enabled, isTrue);
      });
    }

    testApp('needs the connection, and the button comes back with it', (
      tester,
      app,
    ) async {
      await openWith(app, const PeopleUnexpected());
      await app.goOffline();
      await app.waitFor(find.text('Server connection needed'));
      expect(tester.widget<TextButton>(button).enabled, isFalse);

      app.server.isOnline = true;
      await app.goOnline();
      await app.waitUntil(
        () => find.text('Server connection needed').evaluate().isEmpty,
      );
      expect(tester.widget<TextButton>(button).enabled, isTrue);
    });
  });

  group('UC-14: the history', () {
    testApp('says when more is set aside than there is, and for what', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final server = app.server;
      final feed = server.editFeed!;
      server.editFeed = (shown) {
        final view = feed(shown);

        return withSavings(
          view,
          [
            savingsOf(ids.trip, ids.savings, accumulated: 5150),
            savingsOf(ids.bike, ids.savings),
          ],
          reserve: ReserveView(
            accountId: ids.savings,
            amount: euros(50),
            lineLeft: euros(0),
          ),
          warnings: [
            SetAsideMoreThanBalance(accountId: ids.savings, amount: euros(200)),
          ],
        );
      };
      server.change();
      await app.tap(find.widgetWithText(AccountLink, 'Pillow'));
      await app.waitFor(find.byType(HistoryScreen));

      await app.waitFor(
        find.text('Set aside more than is in the account: 200.00'),
      );
      expect(
        find.textContaining('5,200.00 is tied to this account.'),
        findsOneWidget,
      );
      await app.waitFor(find.text('Trip'));
      expect(find.text('5,150.00'), findsOneWidget);
      expect(find.text('Contingency reserve'), findsOneWidget);
      expect(find.text('Bike'), findsNothing);
      expect(find.text('Enter a balance'), findsOneWidget);
    });

    testApp('stays when the account is archived, and only the history', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(card, -3000);
      app.server.change();
      await app.tap(find.widgetWithText(AccountLink, 'Card'));
      await app.waitFor(find.byType(TransactionLine));

      await archive(app, card);
      await app.waitFor(find.text('Not part of any calculation'));
      expect(find.byType(TransactionLine), findsOneWidget);
      expect(find.text('Enter a balance'), findsNothing);
      expect(find.text('In the account now'), findsNothing);
      expect(find.text('Add a transaction'), findsNothing);

      await app.tap(find.byType(TransactionLine));
      await app.waitFor(find.textContaining('Card\n'));
    });

    testApp('of a deleted account says that it is gone', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      await app.tap(find.widgetWithText(AccountLink, 'Card'));
      await app.waitFor(find.byType(HistoryScreen));
      app.server
        ..deleteAccount(card)
        ..change();

      await app.waitFor(find.text('This account is not here any more'));
      expect(find.text('It was deleted.'), findsOneWidget);
    });
  });
}
