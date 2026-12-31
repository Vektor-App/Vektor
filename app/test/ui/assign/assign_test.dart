import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/assign/own_transfer_screen.dart';
import 'package:vektor_app/src/ui/assign/which_screen.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/entry/closed_period.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/payout/confirm_payout_screen.dart';
import 'package:vektor_app/src/ui/review/decided_card.dart';
import 'package:vektor_app/src/ui/savings/split_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../plan/plan_support.dart' show loseAnswer, payloadOf, type;
import '../savings/savings_support.dart';
import 'assign_screen_support.dart';
import 'assign_support.dart';

typedef Json = Map<String, Object?>;

void main() {
  const saved = 'Saved';

  testApp('S-15 a large expense is for people: the line is used', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    final id = addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await app.tap(find.text('People / unexpected'));
    await app.waitFor(find.text('-240.00: for people / unexpected'));

    expect(sentOf(app), [
      [
        'assign',
        {
          'transactionId': id,
          'assignment': const PeopleUnexpected().toJson(),
          'expectStatus': 'waiting',
        },
      ],
    ]);
    expect(find.text('Nothing to review'), findsOneWidget);

    await app.settle();
    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('It waits for review again.'));
    expect(sentOf(app).last, [
      'unassign',
      {'transactionId': id, 'assignment': const PeopleUnexpected().toJson()},
    ]);
  });

  testApp('the event is chosen, the nearest one goes first', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    final id = addExpense(app, ids.card, -18000);
    await openReviewTab(app);
    await app.tap(find.text('Yearly event'));
    await app.waitFor(find.byType(WhichScreen));
    await tester.pumpAndSettle();

    expect(optionsOf(tester), ['Birthday gift', 'Car insurance']);
    expect(find.text('150.00, Dec 28'), findsOneWidget);
    expect(find.text('Choose what it was.'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Birthday gift'));
    await app.waitFor(find.text('Expected 150.00, spent 180.00'));
    await app.submit();
    await app.waitFor(find.text('-180.00: Birthday gift'));
    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': EventSpend(ids.gift).toJson(),
      'expectStatus': 'waiting',
    });
  });

  testApp('the events of one day are in the order of the alphabet', (
    tester,
    app,
  ) async {
    const names = ['Весілля', 'Іменини', 'Ялинка'];
    final ids = addPlan(app);
    for (final name in names.reversed) {
      app.server.addPlanVersion(
        YearlyEvent(
          name: name,
          amount: euros(1),
          date: LocalDate(2026, 12, 25),
          repeats: true,
        ),
        from: '2025-12-01',
      );
    }
    addExpense(app, ids.card, -18000);
    await openReviewTab(app);
    await app.tap(find.text('Yearly event'));
    await app.waitFor(find.byType(WhichScreen));
    await tester.pumpAndSettle();

    expect(optionsOf(tester).take(3), names);
  });

  testApp('what was spent on the event before is counted', (tester, app) async {
    final ids = addPlan(app);
    for (final (minor, day) in [
      (-2000, '2026-12-20'),
      // Of the event a year before.
      (-7000, '2026-01-05'),
    ]) {
      final id = app.server.addTransaction(
        ids.card,
        minor,
        at: '${day}T10:00:00.000Z',
        on: day,
      );
      app.server.transactions[id]!['assignment'] = EventSpend(ids.gift)
          .toJson();
    }
    addExpense(app, ids.card, -18000);
    await openReviewTab(app);
    await app.tap(find.text('Yearly event'));
    await app.tap(find.text('Birthday gift'));

    await app.waitFor(find.text('Expected 150.00, spent 200.00'));
  });

  testApp('the payment that it looks like is chosen beforehand', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    final id = addExpense(app, ids.card, -11800);
    app.server.editFeed = (feed) => assignFeed(
      feed,
      ids,
      suggestions: [
        PaymentMatch(
          transactionId: id,
          itemId: ids.boiler,
          occurrence: LocalDate(2026, 12, 23),
        ),
      ],
    );
    await openReviewTab(app);
    await app.tap(find.text('Mandatory payment'));
    await app.waitFor(find.byType(WhichScreen));
    await app.waitFor(find.text('The payment becomes paid'));
    // The gym has been paid with something else.
    expect(optionsOf(tester), ['Boiler', 'Internet']);
    expect(find.text('120.00, Dec 23'), findsOneWidget);

    await app.submit();
    await app.waitFor(find.text('-118.00: Boiler'));
    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': PaymentPaid(ids.boiler, LocalDate(2026, 12, 23)).toJson(),
      'expectStatus': 'waiting',
    });
  });

  group('a payment that is marked already', () {
    const how =
        'To choose such a payment, mark it as unpaid in the Plan section first.';

    testApp('is named under the list, and the only one left is not chosen', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      addExpense(app, ids.card, -3000);
      app.server.editFeed = (feed) => assignFeed(
        feed,
        ids,
        marks: {ids.boiler: (PaymentMark.skipped, null)},
      );
      await openReviewTab(app);
      await app.tap(find.text('Mandatory payment'));
      await app.waitFor(find.byType(WhichScreen));
      await tester.pumpAndSettle();

      expect(optionsOf(tester), ['Internet']);
      expect(find.text('Not in the list'), findsOneWidget);
      expect(
        find.text(
          'Gym: paid with another transaction.\n'
          'Boiler: skipped in this period.\n$how',
        ),
        findsOneWidget,
      );
      expect(find.text('Choose what it was.'), findsOneWidget);
      expect(app.canSubmit, isFalse);

      await app.tap(find.text('Internet'));
      expect(app.canSubmit, isTrue);
    });

    testApp('every one of them: the answer stays and says so', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      addExpense(app, ids.card, -3000);
      app.server.editFeed = (feed) => assignFeed(
        feed,
        ids,
        marks: {
          ids.boiler: (PaymentMark.paid, ids.gift),
          ids.internet: (PaymentMark.outside, null),
        },
      );
      await openReviewTab(app);
      await app.waitFor(find.text('Mandatory payment'));
      await openElse(app);
      expect(find.text('Every payment is marked already'), findsOneWidget);

      await app.tap(find.text('Mandatory payment'));
      await app.waitFor(find.byType(WhichScreen));
      await tester.pumpAndSettle();
      expect(optionsOf(tester), isEmpty);
      expect(
        find.text(
          'Gym: paid with another transaction.\n'
          'Boiler: paid with another transaction.\n'
          'Internet: paid with other money.\n$how',
        ),
        findsOneWidget,
      );
      expect(find.text('There is nothing to choose.'), findsOneWidget);
      expect(app.canSubmit, isFalse);
    });

    testApp('all are there: the only one is chosen', (tester, app) async {
      final ids = addPlan(app);
      addExpense(app, ids.card, -3000);
      app.server.editFeed = (feed) {
        final all = assignFeed(feed, ids);

        return FeedView(
          rev: all.rev,
          computedFor: all.computedFor,
          current: CurrentPeriodView(
            kind: all.current.kind,
            start: all.current.start,
            balances: all.current.balances,
            payments: [
              for (final payment in all.current.payments)
                if (payment.itemId == ids.boiler) payment,
            ],
          ),
          canSpend: all.canSpend,
        );
      };
      await openReviewTab(app);
      await app.tap(find.text('Mandatory payment'));
      await app.waitFor(find.byType(WhichScreen));
      await app.waitFor(find.text('The payment becomes paid'));

      expect(find.text('Not in the list'), findsNothing);
      expect(app.canSubmit, isTrue);
    });
  });

  testApp('the reserve that a decision has used is named', (tester, app) async {
    final ids = addPlan(app);
    final id = addExpense(app, ids.card, -20000);
    await openReviewTab(app);
    app.server.editFeed = (feed) => assignFeed(
      feed,
      ids,
      lineLeft: 0,
      expenses: [
        CoveredExpense(
          transactionId: id,
          byLine: euros(180),
          byReserve: euros(20),
        ),
      ],
    );
    await app.tap(find.text('People / unexpected'));

    await app.waitFor(find.text('-200.00: for people / unexpected'));
    expect(find.text('20.00 from the reserve'), findsOneWidget);
  });

  testApp('for people says what covers it before it is saved', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await openElse(app);
    expect(find.text('180.00 left in this period'), findsOneWidget);
    expect(find.text('Birthday gift, Car insurance'), findsOneWidget);
    expect(find.text('Boiler, Internet'), findsOneWidget);
    expect(find.text('Payout'), findsNothing);
    expect(find.text('Other income'), findsNothing);
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('People / unexpected'));
    await app.waitFor(
      find.text('180.00 from the line, 60.00 from the reserve'),
    );
    expect(find.text('The reserve becomes 40.00.'), findsOneWidget);
    expect(app.server.applied, isEmpty);

    await app.submit();
    await app.waitFor(find.text('-240.00: for people / unexpected'));
    expect(find.text(saved), findsNothing);
  });

  testApp('an answer on an archived account counts when it is back', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    addExpense(app, ids.card, -24000);
    app.server
      ..addAccount('Second')
      ..archiveAccount(ids.card);
    await openReviewTab(app);
    expect(find.textContaining('Card · '), findsOneWidget);
    await openElse(app);
    await app.tap(find.text('People / unexpected'));

    expect(app.canSubmit, isTrue);
    expect(find.textContaining('Card, '), findsOneWidget);
    expect(find.textContaining('account that is gone'), findsNothing);
    expect(find.textContaining('from the line'), findsNothing);
    expect(find.textContaining('left in this period'), findsNothing);
    expect(find.text('Mandatory payment'), findsNothing);
    expect(
      find.text(
        'The account is in the archive: the answer counts when it is restored',
      ),
      findsOneWidget,
    );
  });

  testApp('everyday is there too', (tester, app) async {
    final ids = addPlan(app);
    addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('Mark as everyday'));
    await app.waitFor(find.text('-240.00: marked as everyday'));

    expect(app.server.applied.single['type'], 'markEveryday');
  });

  testApp('the other side of a transfer is only an account', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    final cash = app.server.addAccount('Cash');
    final id = addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('Between own accounts'));
    await app.waitFor(find.byType(OwnTransferScreen));
    expect(find.text('Came to the account'), findsOneWidget);
    expect(
      find.text(
        'If the other side arrives later, both are merged into one transfer.',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('-240.00: a transfer between your accounts'));

    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': const OwnTransfer().toJson(),
      'otherAccountId': cash,
      'expectStatus': 'waiting',
    });

    await app.settle();
    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('It waits for review again.'));
  });

  testApp('money that came to a savings account goes into its pots', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = addExpense(app, ids.pillow, 24000, merchant: null);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('Between own accounts'));
    await app.waitFor(find.byType(OwnTransferScreen));
    expect(find.text('Left the account'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.byType(SplitScreen));
    await type(app, {'Summer trip': '240'});
    await app.submit();
    await app.waitFor(find.byType(DecidedCard));

    final payload = payloadOf(app);
    final assignment = Assignment.fromJson(payload['assignment']);
    expect(payload['transactionId'], id);
    expect(payload['otherAccountId'], ids.card);
    expect(
      (assignment as ToSavings).splits.fold(
        euros(0),
        (sum, split) => sum + split.amount,
      ),
      euros(240),
    );
  });

  group('S-7k money that came to a savings account without its other side', () {
    const outside = 'Money from outside';
    Json saved(SavingsIds ids, MoneyOrigin from) => ToSavings([
      Split(SavingsTarget.goal(ids.trip), euros(240)),
    ], from: from).toJson();

    /// All of it is for the trip.
    Future<void> fill(AppHarness app) async {
      await app.waitFor(find.text('Where is the money from?'));
      expect(find.byType(OwnTransferScreen), findsNothing);
      expect(find.text('To Pillow'), findsOneWidget);
      expect(find.textContaining('ransfer to'), findsNothing);
      await type(app, {
        'Laptop': '',
        'Summer trip': '240',
        'Emergency cushion': '',
      });
      expect(find.text('Say where the money is from.'), findsOneWidget);
      expect(app.canSubmit, isFalse);
    }

    testApp('a gift goes from the review into a pot', (tester, app) async {
      final ids = addFilled(app);
      final id = addExpense(app, ids.pillow, 24000, merchant: null);
      await openReviewTab(app);
      await app.tap(find.text('To a savings pot or the cushion'));
      await fill(app);
      await app.tap(find.text(outside));
      expect(
        find.text(
          'It does not replace the contribution from the payout: that one '
          'stays until the goal is reached.',
        ),
        findsOneWidget,
      );
      await app.submit();
      await app.waitFor(find.text('+240.00: set aside, Summer trip'));
      expect(find.text('Money from outside'), findsOneWidget);

      expect(payloadOf(app), {
        'transactionId': id,
        'assignment': saved(ids, MoneyOrigin.outside),
        'expectStatus': 'waiting',
      });
    });

    testApp('it is in the list of the page too, and marked later', (
      tester,
      app,
    ) async {
      final ids = addFilled(app);
      final id = addExpense(app, ids.pillow, 24000, merchant: null);
      app.server.review(id, const OtherIncome());
      await openTransactionOf(app, 'Pillow', '+240.00');
      await openChange(app);
      await app.tap(find.text('To a savings pot or the cushion'));
      await fill(app);
      final counts = find.text('It counts as a contribution of this period.');
      await app.tap(find.text('A transfer from my own account'));
      // The trip has none.
      expect(counts, findsNothing);
      await type(app, {'Summer trip': '', 'Emergency cushion': '240'});
      expect(counts, findsOneWidget);

      await type(app, {'Summer trip': '240', 'Emergency cushion': ''});
      await app.tap(find.text(outside));
      await app.submit();
      await app.waitFor(find.text('Saved'));
      expect(payloadOf(app), {
        'transactionId': id,
        'assignment': saved(ids, MoneyOrigin.outside),
      });

      await app.settle();
      await openChange(app);
      ChoiceOption option(String label) =>
          tester.widget(find.widgetWithText(ChoiceOption, label));
      expect(option('To a savings pot or the cushion').isSelected, isTrue);
      expect(option('Between own accounts').isSelected, isFalse);
      await app.tap(find.text('To a savings pot or the cushion'));
      await app.waitFor(find.text('Where is the money from?'));
      expect(app.canSubmit, isTrue);
    });

    testApp('a lost answer, a day later: it is set aside once', (
      tester,
      app,
    ) async {
      final ids = addFilled(app);
      addExpense(app, ids.pillow, 24000, merchant: null);
      await openReviewTab(app);
      await app.tap(find.text('To a savings pot or the cushion'));
      await fill(app);
      await app.tap(find.text(outside));
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
      expect(app.server.applied, hasLength(1));

      app.clock.advance(const Duration(days: 1));
      app.server
        ..losesSync = false
        ..change();
      await app.goOnline();
      await app.settle();
      await app.submit();
      await app.waitFor(find.text('+240.00: set aside, Summer trip'));
      expect(find.text('Money from outside'), findsOneWidget);
      expect(app.server.applied, hasLength(1));
    });

    testApp('an own account that is named is where it is from', (
      tester,
      app,
    ) async {
      final ids = addFilled(app);
      final id = addExpense(app, ids.pillow, 24000, merchant: null);
      app.server
        ..review(
          id,
          ToSavings([
            Split(SavingsTarget.goal(ids.trip), euros(240)),
          ], from: MoneyOrigin.outside),
        )
        ..addTransfer(id, const OwnTransfer());
      final transfer = app.server.transfers.keys.last;
      app.server.transfers[transfer] = {
        ...app.server.transfers[transfer]!,
        'debit_tx': null,
        'credit_tx': id,
        'assignment': saved(ids, MoneyOrigin.outside),
      };
      await openTransactionOf(app, 'Pillow', '+240.00');
      await openChange(app);
      await app.tap(find.text('Between own accounts'));
      await app.waitFor(find.byType(OwnTransferScreen));
      await app.submit();
      await app.waitFor(find.byType(SplitScreen));
      expect(find.text('Where is the money from?'), findsNothing);
      await app.submit();
      await app.waitUntil(() => app.server.applied.isNotEmpty);

      expect(payloadOf(app), {
        'transactionId': id,
        'assignment': saved(ids, MoneyOrigin.own),
        'otherAccountId': ids.card,
      });
    });

    testApp('money on another account has no such answer', (tester, app) async {
      final ids = addFilled(app);
      addExpense(app, ids.card, 24000, merchant: null);
      await openReviewTab(app);
      expect(find.text('To a savings pot or the cushion'), findsNothing);
      await openElse(app);
      expect(find.text('To a savings pot or the cushion'), findsNothing);
    });
  });

  testApp('money that left a savings account can have come from a pot', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final id = addExpense(app, ids.card, 24000, merchant: null);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('Between own accounts'));
    await app.waitFor(find.byType(OwnTransferScreen));
    await app.submit();
    await app.tap(find.text('Summer trip'));
    await app.waitFor(became('750.00', '510.00'));
    await app.submit();
    await app.waitFor(find.text('+240.00: from savings, Summer trip'));

    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': FromGoal(ids.trip).toJson(),
      'expectStatus': 'waiting',
    });
  });

  testApp('an inflow that is the payout opens its confirmation', (
    tester,
    app,
  ) async {
    final ids = addPlan(app, payout: LocalDate(2026, 12, 26));
    final id = addExpense(app, ids.card, 260000, merchant: null);
    await openReviewTab(app);
    await app.tap(find.text('Payout'));
    await app.waitFor(find.byType(ConfirmPayoutScreen));

    for (final step in ['Step 2 of 3', 'Step 3 of 3']) {
      await app.tap(find.text('Continue'));
      await app.waitFor(find.text(step));
    }
    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.waitFor(find.text('+2,600.00: payout'));

    expect(app.server.applied.single['type'], 'confirmPayout');
    expect(payloadOf(app)['transactionId'], id);
    // It is not undone here.
    expect(find.text('Undo'), findsNothing);
  });

  testApp('a transfer that waits is asked about as a whole', (
    tester,
    app,
  ) async {
    final ids = addFilled(app);
    final (debit, _) = addWhole(app, ids);
    await openReviewTab(app);
    expect(find.text('People / unexpected'), findsNothing);
    expect(find.text('Mark as everyday'), findsNothing);

    await app.tap(find.text('To a savings pot or the cushion'));
    await app.waitFor(find.byType(SplitScreen));
    await type(app, {'Summer trip': '240'});
    await app.submit();
    await app.waitFor(find.byType(DecidedCard));
    final payload = payloadOf(app);
    expect(payload['transactionId'], debit);
    expect(Assignment.fromJson(payload['assignment']), isA<ToSavings>());

    await app.settle();
    await app.tap(find.text('Undo'));
    await app.waitFor(find.text('It waits for review again.'));
  });

  group('later', () {
    /// The way to the question about what has been said already.
    Future<void> openSaid(
      AppHarness app,
      PlanIds ids,
      Assignment said, {
      String day = '2026-12-24',
    }) async {
      final id = addExpense(app, ids.card, -18000, day: day);
      app.server.review(id, said);
      if (said is PaymentPaid) {
        app.server.editFeed = (feed) =>
            assignFeed(feed, ids, marks: {said.itemId: (PaymentMark.paid, id)});
      }
      await openTransactionOf(app, 'Card', '-180.00');
      await openChange(app);
    }

    ChoiceOption optionOf(WidgetTester tester, String label) =>
        tester.widget(find.widgetWithText(ChoiceOption, label));

    void expectUnchanged(AppHarness app) {
      expect(find.text('Nothing has changed yet.'), findsOneWidget);
      expect(app.canSubmit, isFalse);
    }

    testApp('the event of now is marked, and counted once', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      await openSaid(app, ids, EventSpend(ids.gift));
      expect(optionOf(tester, 'Yearly event').isSelected, isTrue);
      expect(optionOf(tester, 'Mandatory payment').isSelected, isFalse);
      expectUnchanged(app);

      await app.tap(find.text('Yearly event'));
      await app.waitFor(find.byType(WhichScreen));
      await tester.pumpAndSettle();
      expect(optionOf(tester, 'Birthday gift').isSelected, isTrue);
      expect(find.text('Expected 150.00, spent 180.00'), findsOneWidget);
      expectUnchanged(app);

      await app.tap(find.text('Car insurance'));
      expect(app.canSubmit, isTrue);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      // Another answer takes the mark.
      await app.tap(find.text('People / unexpected'));
      expect(optionOf(tester, 'Yearly event').isSelected, isFalse);
      expect(app.canSubmit, isTrue);
    });

    testApp('the payment of now is marked', (tester, app) async {
      final ids = addPlan(app);
      await openSaid(
        app,
        ids,
        PaymentPaid(ids.boiler, LocalDate(2026, 12, 23)),
      );
      expect(optionOf(tester, 'Mandatory payment').isSelected, isTrue);
      expectUnchanged(app);

      await app.tap(find.text('Mandatory payment'));
      await app.waitFor(find.byType(WhichScreen));
      await tester.pumpAndSettle();
      expect(optionOf(tester, 'Boiler').isSelected, isTrue);
      expect(find.text('The payment becomes paid'), findsNothing);
      expectUnchanged(app);

      await app.tap(find.text('Internet'));
      expect(find.text('The payment becomes paid'), findsOneWidget);
      expect(app.canSubmit, isTrue);
    });

    testApp('in a closed period "for people" uses nothing of this one', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      app.server.editFeed = (feed) =>
          assignFeed(feed, ids, start: LocalDate(2026, 12, 20));
      await openSaid(app, ids, const LargeOther(), day: '2026-12-10');
      await app.tap(find.text('People / unexpected'));

      expect(app.canSubmit, isTrue);
      expect(find.textContaining('from the line'), findsNothing);
      expect(find.byType(ClosedPeriodNote), findsOneWidget);
    });

    testApp('S-15c another purpose, and the way back', (tester, app) async {
      final ids = addPlan(app);
      final id = addExpense(app, ids.card, -24000);
      app.server.review(id, const LargeOther());
      await openTransactionOf(app, 'Card', '-240.00');
      await openChange(app);
      expect(find.text('Mark as everyday'), findsNothing);
      expect(find.text('Nothing has changed yet.'), findsOneWidget);
      expect(app.canSubmit, isFalse);

      await app.tap(find.text('People / unexpected'));
      await app.submit();
      await app.waitFor(find.text(saved));
      expect(payloadOf(app), {
        'transactionId': id,
        'assignment': const PeopleUnexpected().toJson(),
      });
      expect(find.byType(TransactionScreen), findsOneWidget);
      expect(find.text('for people / unexpected'), findsWidgets);
    });

    testApp('a lost answer, a day later: it is changed once', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      final id = addExpense(app, ids.card, -24000);
      app.server.review(id, const LargeOther());
      await openTransactionOf(app, 'Card', '-240.00');
      await openChange(app);
      await app.tap(find.text('People / unexpected'));
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));

      app.clock.advance(const Duration(days: 1));
      app.server
        ..losesSync = false
        ..editFeed = ((feed) => assignFeed(feed, ids, lineLeft: 0))
        ..change();
      await app.goOnline();
      await app.settle();
      await app.submit();
      await app.waitFor(find.text(saved));
      expect(app.server.applied, hasLength(1));
    });

    testApp('a payout and what a rule has set aside have their own ways', (
      tester,
      app,
    ) async {
      final ids = addFilled(app);
      final payout = app.server.addTransaction(ids.card, 260000);
      app.server.transactions[payout]!['assignment'] = const Payout(
        '00000000-0000-4000-a005-000000000009',
      ).toJson();
      final deposit = app.server.addTransaction(ids.card, 30000);
      app.server.setAsideByRule(deposit, SavingsTarget.goal(ids.laptop));

      await openTransactionOf(app, 'Card', '+2,600.00');
      expect(find.text('Change what it was'), findsNothing);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.widgetWithText(TransactionLine, '+300.00'));
      await app.waitFor(find.byType(TransactionScreen));
      await app.settle();
      expect(find.text('Change what it was'), findsNothing);
    });

    testApp('it needs the server', (tester, app) async {
      final ids = addPlan(app);
      addExpense(app, ids.card, -24000);
      await openTransactionOf(app, 'Card', '-240.00');
      await app.waitFor(find.text('Say what it was'));
      await app.goOffline();
      await tester.pumpAndSettle();
      await app.waitFor(find.text('Server connection needed'));

      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Say what it was'),
            )
            .enabled,
        isFalse,
      );
    });

    for (final (code, title) in [
      ('notFound', 'It could not be saved'),
      ('closedPeriodsNotRewritten', 'It has paid a payment of a closed period'),
    ]) {
      testApp('refused: $code', (tester, app) async {
        final ids = addPlan(app);
        final id = addExpense(app, ids.card, -24000);
        app.server
          ..review(id, const LargeOther())
          ..commandRefusal = (code, const {});
        await openTransactionOf(app, 'Card', '-240.00');
        await openChange(app);
        await app.tap(find.text('People / unexpected'));
        await app.submit();

        await app.waitFor(find.text(title));
        expect(find.byType(AssignScreen), findsOneWidget);
      });
    }
  });

  for (final (name, choose, line)
      in <(String, Future<void> Function(AppHarness), String)>[
        (
          'people',
          (app) => app.tap(find.text('People / unexpected')),
          '-240.00: for people / unexpected',
        ),
        (
          'an event',
          (app) async {
            await app.tap(find.text('Yearly event'));
            await app.tap(find.text('Birthday gift'));
            await app.waitFor(find.text('Expected 150.00, spent 240.00'));
          },
          '-240.00: Birthday gift',
        ),
      ]) {
    testApp('a lost answer, a day later: $name is said once', (
      tester,
      app,
    ) async {
      final ids = addPlan(app);
      addExpense(app, ids.card, -24000);
      await openReviewTab(app);
      await openElse(app);
      await choose(app);
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
      expect(app.server.applied, hasLength(1));

      app.clock.advance(const Duration(days: 1));
      app.server
        ..losesSync = false
        ..editFeed = ((feed) => assignFeed(feed, ids, lineLeft: 0))
        ..change();
      await app.goOnline();
      await app.settle();
      await app.submit();
      await app.waitFor(find.text(line));
      expect(app.server.applied, hasLength(1));
    });
  }

  testApp('another device was faster', (tester, app) async {
    final ids = addPlan(app);
    final id = addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('People / unexpected'));
    app.server
      ..review(id, const LargeOther())
      ..change()
      ..commandRefusal = ('alreadyReviewed', const {});
    await app.submit();

    await app.waitFor(find.text('-240.00: already reviewed'));
  });

  testApp('an account that is gone is not "saved"', (tester, app) async {
    final ids = addPlan(app);
    app.server.addAccount('Cash');
    addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await openElse(app);
    await app.tap(find.text('Between own accounts'));
    await app.waitFor(find.byType(OwnTransferScreen));
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();

    await app.waitFor(find.text('It could not be saved'));
    expect(find.byType(OwnTransferScreen), findsOneWidget);
  });

  testApp('an event that is gone is not "saved"', (tester, app) async {
    final ids = addPlan(app);
    addExpense(app, ids.card, -24000);
    await openReviewTab(app);
    await app.tap(find.text('Yearly event'));
    await app.tap(find.text('Birthday gift'));
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();

    await app.waitFor(find.text('It could not be saved'));
    expect(find.byType(WhichScreen), findsOneWidget);
  });

  for (final (language, brightness) in [
    ('ru', Brightness.light),
    ('ru', Brightness.dark),
    ('uk', Brightness.light),
    ('en', Brightness.light),
  ]) {
    testApp('the screens can be read: '
        '$language, ${brightness.name}', (tester, app) async {
      await loadNunito(tester);
      await walkAssign(
        app,
        language: language,
        brightness: brightness,
        check: (state) async {
          expect(tester.takeException(), isNull, reason: state);
          expect(brokenWords(tester), isEmpty, reason: state);
          await expectContrast(tester, language, reason: state);
          for (final guideline in [
            labeledTapTargetGuideline,
            iOSTapTargetGuideline,
          ]) {
            await expectLater(tester, meetsGuideline(guideline), reason: state);
          }
        },
      );
    });
  }
}
