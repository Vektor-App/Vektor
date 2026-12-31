import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debt_form_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/feed/breakdown_screen.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/payout/payout_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../assign/assign_support.dart' show addExpense, sentOf;
import '../entry/entry_support.dart' show openEntry;
import 'debts_support.dart';

void main() {
  late String card;
  late String robin;

  Future<void> open(AppHarness app) async {
    app.turnOnDebts();
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
  }

  Future<void> openReview(AppHarness app) async {
    await open(app);
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await app.tester.pumpAndSettle();
  }

  Future<void> openTransaction(AppHarness app, String name) async {
    await open(app);
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.tap(find.text(name));
    await app.waitFor(find.byType(TransactionScreen));
    await app.settle();
  }

  testApp('AC-104: a large expense becomes a loan in the review', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.lent, 20000);
    final id = addExpense(app, card, -24000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();

    // The money went out.
    expect(find.text('You lent'), findsOneWidget);
    expect(find.text('You gave back'), findsOneWidget);
    expect(find.text('You borrowed'), findsNothing);
    expect(app.canSubmit, isFalse);
    await app.tap(find.text('Robin'));
    await tester.pump();
    expect(became('200.00', '440.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('-240.00: you lent'));

    expect(sentOf(app), [
      [
        'recordDebt',
        {
          'counterpartyId': robin,
          'kind': 'lent',
          'amount': {'minor': 24000, 'currency': 'EUR'},
          'date': '2026-12-24',
          'transactionId': id,
          'expectStatus': 'waiting',
        },
      ],
    ]);
  });

  testApp('before "Undo" in the review: whose record goes', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    addExpense(app, card, -24000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Robin'));
    await app.submit();
    await app.waitFor(find.text('-240.00: you lent'));

    expect(
      find.text('Debt with Robin. “Undo” deletes the record.'),
      findsOneWidget,
    );
  });

  testApp('another device was first with a transaction of the queue', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = addExpense(app, card, -24000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Robin'));

    // It is not here yet.
    app.server
      ..review(id, const LargeOther())
      ..commandRefusal = ('alreadyReviewed', const {});
    await app.submit();
    await app.waitUntil(() => find.byType(AssignScreen).evaluate().isEmpty);
    app.server.change();
    await app.waitFor(find.text('-240.00: already reviewed'));
  });

  testApp('the debt of a large income closes what was lent', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.lent, 20000);
    addExpense(app, card, 20000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Robin'));
    await tester.pump();

    // A repayment by itself: there is a debt the other way.
    expect(became('200.00', '0.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('+200.00: gave back to you'));
    expect(app.lastPayload, containsPair('kind', 'returnedToMe'));
  });

  for (final isChosen in [false, true]) {
    testApp('an expense for somebody whom the user owes is '
        '${isChosen ? 'what the user has chosen' : 'a repayment'}', (
      tester,
      app,
    ) async {
      card = app.server.addAccount('Card', minor: 80000);
      robin = app.server.addPerson('Robin');
      app.server.addDebt(robin, DebtKind.borrowed, 30000);
      addExpense(app, card, -24000);
      await openReview(app);
      await app.tap(find.text('Something else'));
      await app.waitFor(find.byType(AssignScreen));
      await app.tap(find.text('Debt or loan'));
      await app.waitFor(find.byType(DebtFormScreen));
      if (isChosen) await app.tap(find.text('You lent'));
      await app.tap(find.text('Robin'));
      await app.submit();
      await app.waitFor(
        find.text(isChosen ? '-240.00: you lent' : '-240.00: you gave back'),
      );

      expect(
        app.lastPayload,
        containsPair('kind', isChosen ? 'lent' : 'returnedByMe'),
      );
    });
  }

  testApp('without the module nothing offers a debt', (tester, app) async {
    card = app.server.addAccount('Card', minor: 80000);
    addExpense(app, card, -24000);
    await app.openMore();
    expect(find.text('Debts'), findsNothing);
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await tester.pumpAndSettle();
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.settle();
    expect(find.text('Debt or loan'), findsNothing);
  });

  testApp('the purpose of a recorded transaction changes to a debt and back', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server
      ..addToReview(id)
      ..review(id, const LargeOther());
    await openTransaction(app, 'Bistro');
    await app.tap(find.text('Change what it was'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Robin'));
    await app.submit();
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('You lent: Robin'));
    expect(app.lastPayload, containsPair('transactionId', id));
    expect(app.server.debtRecords, hasLength(1));

    // It can be asked about again, and then there is no debt.
    await app.tap(find.text('Back to review'));
    await app.waitFor(find.byType(CancelAssignmentScreen));
    await app.settle();
    expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
    expect(find.text('The record of the debt is deleted.'), findsOneWidget);
    expect(became('240.00', '0.00'), findsOneWidget);
    expect(app.server.debtRecords, hasLength(1));
    await app.submit();
    await app.waitUntil(() => app.server.debtRecords.isEmpty);
  });

  testApp('an edit or a deletion says what becomes of the debt', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    app.server.addAccount('Cash', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server
      ..addDebt(robin, DebtKind.lent, 24000, transactionId: id)
      ..addDebt(robin, DebtKind.returnedToMe, 20000);
    await openTransaction(app, 'Bistro');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.settle();
    // On another account it is the same debt.
    await app.tap(find.text('Card').last);
    await tester.pumpAndSettle();
    await app.tap(find.text('Cash').last);
    await tester.pumpAndSettle();
    expect(find.text('What will change'), findsOneWidget);
    expect(find.text('You lent: Robin, 240.00'), findsNothing);
    await tester.enterText(app.field('Amount'), '250');
    await tester.pump();
    expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
    expect(became('40.00', '50.00'), findsOneWidget);
    // More was given back already.
    await tester.enterText(app.field('Amount'), '100');
    await tester.pump();
    expect(find.text('After this you owe Robin 100.00.'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.settle();
    expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
    expect(find.text('The record of the debt is deleted.'), findsOneWidget);
    expect(find.text('After this you owe Robin 200.00.'), findsOneWidget);
  });

  testApp('before another purpose is chosen: which record goes', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server
      ..addToReview(id)
      ..addDebt(robin, DebtKind.lent, 24000, transactionId: id)
      ..addDebt(robin, DebtKind.returnedToMe, 20000);
    await openTransaction(app, 'Bistro');
    await app.tap(find.text('Change what it was'));
    await app.waitFor(find.byType(AssignScreen));
    await app.settle();

    expect(find.text('If it was something else'), findsOneWidget);
    expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
    expect(find.text('The record of the debt is deleted.'), findsOneWidget);
    expect(find.text('After this you owe Robin 200.00.'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });

  testApp('a transaction names its debt, and leads to an archived person', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server
      ..addToReview(id)
      ..addDebt(robin, DebtKind.lent, 24000, transactionId: id);
    await open(app);
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.waitFor(find.textContaining('You lent: Robin'));
    await app.tap(find.text('Bistro'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('Robin owes you 240.00'));
    expect(find.text('Back to review'), findsOneWidget);
    expect(find.text('Change what it was'), findsOneWidget);

    app.server.archivePerson(robin);
    await app.waitFor(
      find.text(
        'Robin is in the archive: restore the person to change this debt',
      ),
    );
    expect(find.text('Back to review'), findsNothing);
    expect(find.text('Change what it was'), findsNothing);
    // The transaction itself can go, and its record with it.
    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.settle();
    expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
    expect(find.text('The record of the debt is deleted.'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('You lent: Robin'));
    await app.waitFor(find.byType(CounterpartyScreen));
    await app.settle();
    expect(find.text('Restore'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The person is back'));
    await app.waitFor(find.text('Back to review'));
    expect(app.lastPayload, {'kind': 'counterparty', 'id': robin});
  });

  testApp('two debts of one transaction: the second stays without it', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
    ];
    app.server
      ..addDebt(robin, DebtKind.lent, 24000, transactionId: first)
      ..addDebt(
        app.server.addPerson('Kim'),
        DebtKind.lent,
        24000,
        transactionId: later,
      )
      ..addDuplicate(later, first);
    await openReview(app);

    await app.waitFor(find.text('by hand, you lent: Robin'));
    expect(find.text('The record “you lent” (Robin) stays.'), findsOneWidget);
    expect(
      find.text('The record “you lent” (Kim) stays, without a transaction.'),
      findsOneWidget,
    );
  });

  testApp('of a debt that is deleted meanwhile a duplicate says nothing', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
    ];
    app.server.addDuplicate(
      later,
      first,
      purpose: const Debt('00000000-0000-4000-a0c2-000000000000'),
    );
    await openReview(app);
    await app.waitFor(find.text('Merge'));

    expect(find.textContaining('debt or loan'), findsNothing);
    expect(find.textContaining('What it was for stays'), findsNothing);
  });

  testApp('without numbers from the server: whose record goes or changes', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server
      ..hasFeed = false
      ..addToReview(id)
      ..addDebt(robin, DebtKind.lent, 24000, transactionId: id);
    await app.openDebts();
    final DebtsScreen(:data, :currency, :timeZone) = tester.widget(
      find.byType(DebtsScreen),
    );
    await tester.pumpWidget(
      VektorApp(
        key: UniqueKey(),
        home: TransactionScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          id: id,
        ),
      ),
    );
    await app.waitFor(find.text('You lent: Robin'));

    for (final (action, screen) in [
      ('Back to review', CancelAssignmentScreen),
      ('Delete', DeleteTransactionScreen),
    ]) {
      await app.tap(find.text(action));
      await app.waitFor(find.byType(screen));
      await app.settle();
      expect(find.text('You lent: Robin, 240.00'), findsOneWidget);
      expect(find.text('The record of the debt is deleted.'), findsOneWidget);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }

    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.settle();
    await tester.enterText(app.field('Amount'), '250');
    await tester.pump();
    expect(find.text('You lent: Robin'), findsOneWidget);
    expect(became('240.00', '250.00'), findsOneWidget);
  });

  testApp('the debt of an archived account only stays', (tester, app) async {
    app.server.addAccount('Cash', minor: 80000);
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    app.server.addDebt(robin, DebtKind.lent, 24000, transactionId: id);
    await openTransaction(app, 'Bistro');
    expect(find.text('Change what it was'), findsOneWidget);
    app.server.archiveAccount(card);
    await app.waitFor(
      find.text(
        'The account of this transaction is in the archive: restore it to '
        'delete the record or to make it something else',
      ),
    );

    expect(find.text('Change what it was'), findsNothing);
    expect(find.text('Back to review'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
  });

  testApp('an entry goes on to whom it is with', (tester, app) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await open(app);
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '45');
    await tester.pump();
    await app.tap(find.text('Debt or loan'));
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    // It was an expense.
    expect(find.text('You borrowed'), findsNothing);
    await app.tap(find.text('Robin'));
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(sentOf(app), [
      [
        'recordDebt',
        {
          'counterpartyId': robin,
          'kind': 'lent',
          'amount': {'minor': 4500, 'currency': 'EUR'},
          'date': '2026-12-24',
          'accountId': card,
        },
      ],
    ]);
    // The entry is done too.
    await tester.pumpAndSettle();
    expect(find.byType(EntryScreen), findsNothing);
  });

  testApp('an entry that may have been saved is not entered again', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addPerson('Robin');
    await open(app);
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '45');
    await tester.pump();
    await app.tap(find.text('Debt or loan'));
    await app.tap(find.text('Continue'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    await app.tap(find.text('Robin'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The record may have been saved already'));
    await app.submit();
    await tester.pumpAndSettle();

    expect(find.byType(EntryScreen), findsNothing);
    expect(app.server.debtRecords, hasLength(1));
  });

  testApp('AC-109: "can spend" names my debts, one press from the person', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final ash = app.server.addPerson('Ash');
    app.server
      ..addDebt(ash, DebtKind.borrowed, 5000, expected: '2026-12-01')
      ..editFeed = (feed) => FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: feed.current,
        debts: feed.debts,
        canSpend: canSpendOf([
          ...feed.canSpend.terms,
          CanSpendTerm(
            kind: CanSpendTermKind.debts,
            amount: euros(0),
            items: [
              CanSpendItem(
                id: ash,
                amount: euros(-50),
                occurrence: LocalDate(2026, 12, 1),
              ),
            ],
          ),
        ]),
      );
    await open(app);
    await app.tap(find.text('What it is made of').first);
    await app.waitFor(find.byType(BreakdownScreen));
    await app.settle();

    expect(find.text('Your debts'), findsOneWidget);
    expect(find.text('-50.00'), findsOneWidget);
    expect(find.text('overdue since Dec 1'), findsOneWidget);
    await app.tap(find.text('Ash'));
    await app.waitFor(find.byType(CounterpartyScreen));
  });

  testApp('AC-107: a payout has the debts of both directions apart', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final kim = app.server.addPerson('Kim');
    app.server.editFeed = (feed) {
      final all = withForecast(feed);
      final [first, ...rest] = all.payouts;

      return FeedView(
        rev: all.rev,
        computedFor: all.computedFor,
        current: all.current,
        canSpend: all.canSpend,
        payouts: [
          PayoutView(
            expectedDate: first.expectedDate,
            income: first.income,
            freeBalance: first.freeBalance,
            deductions: [
              ...first.deductions,
              PayoutDeduction(
                kind: PayoutDeductionKind.debts,
                amount: euros(80),
                items: [
                  CanSpendItem(
                    id: robin,
                    amount: euros(200),
                    occurrence: LocalDate(2027, 1, 20),
                  ),
                  CanSpendItem(
                    id: kim,
                    amount: euros(-120),
                    occurrence: LocalDate(2027, 2, 5),
                  ),
                ],
              ),
            ],
          ),
          ...rest,
        ],
      );
    };
    await open(app);
    // In the road it is one line, with the sign of all.
    expect(find.text('+80.00'), findsOneWidget);
    await app.tap(find.text('What it is made of').last);
    await app.waitFor(find.byType(PayoutScreen));
    await app.settle();

    expect(find.text('Robin gives back, Jan 20'), findsOneWidget);
    expect(find.text('+200.00'), findsOneWidget);
    expect(find.text('You give back to Kim, Feb 5'), findsOneWidget);
    expect(find.text('-120.00'), findsOneWidget);
  });

  testApp('"More" sums up both directions', (tester, app) async {
    robin = app.server.addPerson('Robin');
    app.server
      ..addDebt(robin, DebtKind.lent, 20000)
      ..addDebt(app.server.addPerson('Kim'), DebtKind.borrowed, 12000)
      ..addDebt(app.server.addPerson('Ash'), DebtKind.borrowed, 5000)
      ..addDebt(
        app.server.addPerson('Noa', isArchived: true),
        DebtKind.borrowed,
        99900,
      );
    app.turnOnDebts();
    await app.openMore();

    expect(find.text('owed to you 200.00, you owe 170.00'), findsOneWidget);
  });
}
