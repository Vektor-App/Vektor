import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../assign/assign_support.dart' show addExpense;
import '../entry/entry_support.dart' show openEntry;
import 'ledger_support.dart';

/// The shared ledger where the transactions are: the review, the history and
/// the entry.
void main() {
  late String card;
  late String sam;

  Object money(int minor) => {'minor': minor, 'currency': 'EUR'};

  void prepare(AppHarness app) {
    app.server.addAccount('Cash', minor: 80000);
    card = app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    app.turnOnPairs();
  }

  Future<void> openApp(AppHarness app) async {
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
  }

  /// "What was it?" of the first transaction in the review.
  Future<void> openAssign(AppHarness app) async {
    await openApp(app);
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await app.tester.pumpAndSettle();
    await app.open(find.text('Something else'), AssignScreen);
  }

  Future<void> openTransaction(AppHarness app, [String name = 'Bistro']) async {
    await openApp(app);
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.open(find.text(name), TransactionScreen);
  }

  String addLarge(AppHarness app, {int minor = -24000}) =>
      app.server.addTransaction(
        card,
        minor,
        columns: {'kind': 'large', 'merchant': 'Bistro'},
      );

  testApp('AC-41: a large expense becomes a shared one in the review', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = addExpense(app, card, -24000);
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    // There is only one, and the transaction knows the rest.
    expect(app.canSubmit, isTrue);
    expect(find.text('Who paid'), findsNothing);
    expect(find.text('From the account'), findsNothing);
    expect(became('0.00', '120.00'), findsOneWidget);
    await app.type('What for, if you like', 'Fridge');
    await app.submit();
    await app.waitFor(find.text('-240.00: shared expense'));

    expect(app.lastSent, [
      'recordSharedExpense',
      {
        'pairId': sam,
        'amount': money(24000),
        'date': '2026-12-24',
        'payer': 'me',
        'shares': {'type': 'equal'},
        'whatFor': 'Fridge',
        'transactionId': id,
        'expectStatus': 'waiting',
      },
    ]);
    expect(
      find.text('Shared ledger with sam. “Undo” deletes the record.'),
      findsOneWidget,
    );
    await app.tap(find.text('Undo'));
    await app.waitUntil(
      () => app.server.sharedExpenses.values.single['deleted'] == true,
    );
  });

  testApp('of several joint payers one is chosen', (tester, app) async {
    prepare(app);
    final kim = app.server.addPair('kim', PairStatus.active);
    app.server.addPair('max', PairStatus.broken);
    addExpense(app, card, -24000);
    await openAssign(app);
    await app.open(find.text('Settlement'), RecordFormScreen);
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose a joint payer.'), findsOneWidget);
    expect(find.text('max'), findsNothing);
    await app.tap(find.text('kim'));
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('-240.00: settlement'));
    expect(
      app.lastPayload,
      allOf([containsPair('pairId', kim), containsPair('payer', 'me')]),
    );
  });

  testApp('a transaction is linked to what the other one has recorded, also '
      'when the amounts differ', (tester, app) async {
    prepare(app);
    final id = addExpense(app, card, 24150);
    final [far, near] = [
      for (final minor in [90000, 24000])
        app.server.addShared(
          sam,
          minor,
          payer: Payer.partner,
          shares: null,
          date: '2026-12-22',
          isOwn: false,
        ),
    ];
    // Not of the same direction, and of the user.
    app.server
      ..addShared(sam, 24150, shares: null, isOwn: false)
      ..addShared(sam, 24150, payer: Payer.partner, shares: null, isOwn: true);
    await openAssign(app);
    // Money that came in is no expense.
    expect(find.text('Shared expense'), findsNothing);
    await app.open(find.text('Settlement'), RecordFormScreen);
    expect(find.text('Already in the ledger'), findsOneWidget);
    expect(find.text('Settlement, 240.00'), findsOneWidget);
    expect(find.text('Settlement, 900.00'), findsOneWidget);
    expect(find.text('Settlement, 241.50'), findsNothing);
    expect(find.text('Recorded by sam, Dec 22'), findsNWidgets(2));
    expect(find.text('Record the settlement'), findsOneWidget);
    await app.tap(find.text('Settlement, 240.00'));
    await tester.pump();
    expect(
      find.text(
        'The amounts differ: your transaction is 241.50, the record is 240.00',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Link to the record'));
    await app.waitFor(find.text('+241.50: settlement'));

    expect(app.lastSent, [
      'assign',
      {
        'transactionId': id,
        'assignment': {'type': 'settlement', 'settlementId': near},
        'expectStatus': 'waiting',
      },
    ]);
    expect(app.server.settlements[near]!['amount'], 24000);
    expect(app.server.settlements[far]!['deleted'], isFalse);
    expect(
      find.text('Shared ledger with sam. “Undo” keeps the record.'),
      findsOneWidget,
    );
  });

  testApp('a record with the same amount is chosen at once', (
    tester,
    app,
  ) async {
    prepare(app);
    addExpense(app, card, -24000);
    app.server.addShared(
      sam,
      24000,
      whatFor: 'Fridge',
      date: '2026-12-23',
      isOwn: false,
    );
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    expect(find.text('Link to the record'), findsOneWidget);
    await app.tap(find.text('New record'));
    await tester.pump();
    expect(find.text('Link to the record'), findsNothing);
    expect(find.text('Record'), findsOneWidget);
  });

  testApp('a record that comes later is offered, and nothing is chosen for the '
      'user', (tester, app) async {
    prepare(app);
    addExpense(app, card, -24000);
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    await app.type('What for, if you like', 'Fridge');
    app.server
      ..addShared(sam, 24000, date: '2026-12-23', isOwn: false)
      ..change();
    await app.waitFor(find.text('Already in the ledger'));
    expect(find.text('Fridge'), findsOneWidget);
    expect(find.text('Record'), findsOneWidget);
    expect(find.text('Link to the record'), findsNothing);
  });

  testApp('the other one deletes the record that was chosen', (
    tester,
    app,
  ) async {
    prepare(app);
    addExpense(app, card, -24000);
    final id = app.server.addShared(sam, 9000, whatFor: 'Fridge', isOwn: false);
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    await app.tap(find.text('Fridge, 90.00'));
    await tester.pump();
    app.server
      ..changeShared(id, {'deleted': true}, isOwn: false)
      ..change();
    await app.waitFor(
      find.text('Choose again: the record you chose cannot be used any more.'),
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('another device was first with a transaction of the queue', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = addExpense(app, card, -24000);
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    app.server
      ..review(id, const LargeOther())
      ..commandRefusal = ('alreadyReviewed', const {});
    await app.submit();
    await app.waitUntil(() => find.byType(AssignScreen).evaluate().isEmpty);
    expect(app.server.sharedExpenses, isEmpty);
  });

  testApp('nothing offers a shared ledger without a link', (tester, app) async {
    app.server
      ..addPair('sam', PairStatus.broken)
      ..addPair('kim', PairStatus.invited);
    card = app.server.addAccount('Card', minor: 80000);
    app.turnOnPairs();
    addExpense(app, card, -24000);
    await openAssign(app);
    expect(find.text('Shared expense'), findsNothing);
    expect(find.text('Settlement'), findsNothing);
  });

  testApp('the page of a transaction leads to its record, and warns of what '
      'an edit and a deletion do to it', (tester, app) async {
    prepare(app);
    final id = addLarge(app);
    app.server.addShared(sam, 24000, whatFor: 'Dinner', transactionId: id);
    await openTransaction(app);
    expect(find.text('Shared expense: sam'), findsOneWidget);
    await app.open(find.text('sam owes you 120.00'), RecordScreen);
    expect(find.text('Dinner'), findsWidgets);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '250');
    expect(find.text('Shared expense: sam, 240.00'), findsOneWidget);
    expect(became('120.00', '125.00'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    if (find.byType(EditTransactionScreen).evaluate().isNotEmpty) {
      await app.tap(find.text('Leave'));
      await tester.pumpAndSettle();
    }

    await app.open(find.text('Delete'), DeleteTransactionScreen);
    expect(
      find.text('The record is deleted from the shared ledger too.'),
      findsOneWidget,
    );
    expect(became('120.00', '0.00'), findsOneWidget);
    await app.submit();
    await app.waitUntil(
      () => app.server.sharedExpenses.values.single['deleted'] == true,
    );
  });

  testApp('an amount below the part of the other one is not sent', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(
      sam,
      24000,
      shares: AmountShares(
        own: Money(10000, currencies['EUR']!),
        partner: Money(14000, currencies['EUR']!),
      ),
      transactionId: addLarge(app),
    );
    await openTransaction(app);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '139');
    expect(
      find.text(
        'sam’s share is 140.00: the shared expense cannot be smaller. '
        'Change the shares in the ledger first.',
      ),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    await app.type('Amount', '140');
    expect(app.canSubmit, isTrue);
  });

  testApp('what the other one has recorded stays without the transaction', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(
      sam,
      24000,
      transactionId: addLarge(app),
      isOwn: false,
    );
    await openTransaction(app);
    await app.open(find.text('Cancel assignment'), CancelAssignmentScreen);
    expect(
      find.text('The record in the shared ledger stays as it is.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitUntil(
      () => find.byType(CancelAssignmentScreen).evaluate().isEmpty,
    );
    expect(app.server.sharedExpenses.values.single['deleted'], isFalse);
  });

  testApp('of a broken link the transaction is edited, what it was is not', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server
      ..addShared(sam, 24000, transactionId: addLarge(app))
      ..setPairStatus(sam, PairStatus.broken);
    await openTransaction(app);
    expect(
      find.text('The link with sam is broken: what this was cannot be changed'),
      findsOneWidget,
    );
    expect(find.text('Cancel assignment'), findsNothing);
    expect(find.text('Change what it was'), findsNothing);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '250');
    expect(
      find.text('The record in the shared ledger stays as it is.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isTrue);
  });

  testApp('the record is corrected from "What was it?"', (tester, app) async {
    prepare(app);
    final own = addLarge(app);
    app.server.addToReview(own);
    final id = app.server.addShared(sam, 24000, transactionId: own);
    await openTransaction(app);
    await app.open(find.text('Change what it was'), AssignScreen);
    expect(find.text('If it was something else'), findsOneWidget);
    await app.open(find.text('Shared expense').first, RecordFormScreen);
    await app.type('What for, if you like', 'Dinner');
    await app.submit();
    await app.waitUntil(() => find.byType(RecordFormScreen).evaluate().isEmpty);
    expect(app.lastSent, [
      'editSharedExpense',
      {'expenseId': id, 'whatFor': 'Dinner'},
    ]);
    expect(app.server.sharedExpenses, hasLength(1));
  });

  testApp('a settlement that was a shared expense: the balance has it once', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(sam, 24000, transactionId: addLarge(app));
    await openTransaction(app);
    await app.open(find.text('Change what it was'), AssignScreen);
    expect(became('120.00', '0.00'), findsOneWidget);
    await app.open(find.text('Settlement'), RecordFormScreen);
    expect(became('120.00', '240.00'), findsOneWidget);
    await app.submit();
    await app.waitUntil(() => app.server.settlements.isNotEmpty);
    await app.settle();
    expect(app.server.sharedExpenses.values.single['deleted'], isTrue);
    expect(find.text('sam owes you 240.00'), findsOneWidget);
  });

  for (final (button, type, extra) in [
    (
      'Shared expense',
      'recordSharedExpense',
      {
        'shares': {'type': 'equal'},
      },
    ),
    ('Settlement', 'recordSettlement', const <String, Object?>{}),
  ]) {
    testApp('an entry goes on to a $button', (tester, app) async {
      prepare(app);
      await openApp(app);
      await openEntry(app);
      await tester.enterText(app.field('Amount'), '45');
      await tester.pump();
      await app.tap(find.text('Card'));
      await tester.pumpAndSettle();
      await app.tap(find.text('Card').last);
      await tester.pumpAndSettle();
      await app.tap(find.text(button));
      await tester.pump();
      await app.open(find.text('Continue'), RecordFormScreen);
      await app.submit();
      await app.waitFor(find.text('Recorded'));
      expect(app.lastSent, [
        type,
        {
          'pairId': sam,
          'amount': money(4500),
          'date': '2026-12-24',
          'payer': 'me',
          ...extra,
          'accountId': card,
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.byType(EntryScreen), findsNothing);
    });
  }

  testApp('an entry does not become everyday when the link is broken or the '
      'module is off', (tester, app) async {
    prepare(app);
    await openApp(app);
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '45');
    await tester.pump();
    await app.tap(find.text('Shared expense'));
    await tester.pump();
    app.server.setPairStatus(sam, PairStatus.broken);
    await app.waitFor(find.text('The link with this joint payer is broken'));
    expect(app.canSubmit, isFalse);
    app.server.setPairStatus(sam, PairStatus.active);
    await app.waitFor(find.text('Shared expense'));
    app.turnOffPairs();
    await app.waitFor(find.text('The module “Shared expenses” is off'));
    expect(app.canSubmit, isFalse);
    expect(app.server.applied, isEmpty);
  });

  testApp('while the module is off a transaction says it, and what an edit '
      'does to the record', (tester, app) async {
    const off =
        'The module “Shared expenses” is off: '
        'turn it on in the settings to change what this was';
    prepare(app);
    app.server.addShared(sam, 24000, transactionId: addLarge(app));
    await openTransaction(app);
    await app.waitFor(find.text('Shared expense: sam'));
    app.turnOffPairs();
    await app.waitFor(find.text(off));
    expect(find.textContaining('sam'), findsNothing);
    expect(find.text('Cancel assignment'), findsNothing);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '250');
    expect(
      find.text('Its record in the module “Shared expenses” changes too.'),
      findsOneWidget,
    );
    expect(find.textContaining('sam'), findsNothing);
  });

  testApp('two transactions of one shared expense: whose record goes', (
    tester,
    app,
  ) async {
    prepare(app);
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
    ];
    app.server.addShared(sam, 24000, transactionId: first);
    final second = app.server.addShared(sam, 24000, transactionId: later);
    app.server.addDuplicate(later, first, purpose: Shared(second));
    await openApp(app);
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await app.waitFor(
      find.text(
        'Both are in one shared ledger: '
        'the record of the second one is deleted.',
      ),
    );
  });
}
