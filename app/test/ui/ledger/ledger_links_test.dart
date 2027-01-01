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
import 'package:vektor_app/src/ui/ledger/ledger_text.dart';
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
      allOf([
        containsPair('pairId', kim),
        containsPair('payer', 'me'),
        containsPair('expectStatus', 'waiting'),
      ]),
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
    // Not of the same direction, and of another transaction.
    app.server
      ..addShared(sam, 24150, shares: null, isOwn: false)
      ..addShared(
        sam,
        24150,
        payer: Payer.partner,
        shares: null,
        isOwn: true,
        transactionId: app.server.addTransaction(card, 24150),
      );
    await openAssign(app);
    // Money that came in is no expense.
    expect(find.text('Shared expense'), findsNothing);
    await app.open(find.text('Settlement'), RecordFormScreen);
    expect(find.text('Already in the ledger'), findsOneWidget);
    expect(find.text('Settlement, 240.00'), findsOneWidget);
    expect(find.text('Settlement, 900.00'), findsNothing);
    expect(find.text('Settlement, 241.50'), findsNothing);
    expect(find.text('Recorded by sam, Dec 22'), findsOneWidget);
    // Not to have it twice, nothing is chosen for the user.
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose a record or “New record”.'), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNWidgets(2));
    // The others are not in the way, and they are there.
    await app.tap(find.text('Show more'));
    await tester.pump();
    expect(find.text('Settlement, 900.00'), findsOneWidget);
    expect(find.text('Show more'), findsNothing);
    expect(app.canSubmit, isFalse);
    expect(find.text('With whom'), findsNothing);
    await app.tap(find.text('Settlement, 240.00'));
    await tester.pump();
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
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

  for (final (day, isChosen, isAsked) in [
    ('2026-12-21', true, false),
    ('2026-12-20', false, true),
    ('2026-12-10', false, true),
    ('2026-12-09', false, false),
  ]) {
    testApp('the same amount on $day is chosen: $isChosen, asked: $isAsked', (
      tester,
      app,
    ) async {
      prepare(app);
      addExpense(app, card, -24000);
      app.server.addShared(sam, 24000, date: day, isOwn: false);
      await openAssign(app);
      await app.open(find.text('Shared expense'), RecordFormScreen);
      expect(app.canSubmit, !isAsked);
      expect(
        find.text('Link to the record'),
        isChosen ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Choose a record or “New record”.'),
        isAsked ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final (minor, day, isNear) in [
    (25263, '2026-12-22', true),
    (25264, '2026-12-22', false),
    (23000, '2026-12-21', true),
    (23000, '2026-12-20', false),
  ]) {
    testApp('$minor on $day may be the same money as 240.00: $isNear', (
      tester,
      app,
    ) async {
      prepare(app);
      addExpense(app, card, -24000);
      app.server.addShared(
        sam,
        minor,
        whatFor: 'Fridge',
        date: day,
        isOwn: false,
      );
      await openAssign(app);
      await app.open(find.text('Shared expense'), RecordFormScreen);
      expect(
        find.textContaining('Fridge, '),
        isNear ? findsOneWidget : findsNothing,
      );
      // Else a new record needs no other step.
      expect(app.canSubmit, !isNear);
      expect(
        find.text('Choose a record of the ledger'),
        isNear ? findsNothing : findsOneWidget,
      );
    });
  }

  testApp('records that are far are shown in parts, and one can be chosen', (
    tester,
    app,
  ) async {
    prepare(app);
    addExpense(app, card, -24000);
    for (var i = 1; i <= 23; i++) {
      app.server.addShared(sam, 1000 * i, date: '2026-08-12');
    }
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    await app.type('What for, if you like', 'Fridge');
    await app.tap(find.text('Choose a record of the ledger'));
    await tester.pump();
    final records = find.textContaining('Shared expense, ');
    expect(records, findsNWidgets(20));
    // "New record" is chosen until the user says something else.
    expect(app.canSubmit, isTrue);
    await app.tap(find.text('Show more'));
    await tester.pump();
    expect(records, findsNWidgets(23));
    await app.tap(find.text('Shared expense, 10.00'));
    await tester.pump();
    expect(find.text('Link to the record'), findsOneWidget);
    expect(app.canSubmit, isTrue);
  });

  testApp('the bank says it after the user has recorded it: the transaction is '
      'linked, and the record does not follow it', (tester, app) async {
    prepare(app);
    final id = addExpense(app, card, -24000);
    final record = app.server.addShared(
      sam,
      24000,
      whatFor: 'Fridge',
      date: '2026-12-24',
    );
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    expect(find.text('Fridge, 240.00'), findsOneWidget);
    expect(find.text('Recorded by you, with sam, Dec 24'), findsOneWidget);
    await app.tap(find.text('Link to the record'));
    await app.waitFor(find.text('-240.00: shared expense'));
    expect(app.lastSent, [
      'assign',
      {
        'transactionId': id,
        'assignment': {'type': 'shared', 'expenseId': record},
        'expectStatus': 'waiting',
      },
    ]);
    expect(app.server.sharedExpenses, hasLength(1));
    expect(
      find.text('Shared ledger with sam. “Undo” keeps the record.'),
      findsOneWidget,
    );
    await app.tap(find.text('Undo'));
    await app.waitUntil(
      () => app.server.transactions[id]!['assignment'] == null,
    );
    expect(app.server.sharedExpenses[record]!['deleted'], isFalse);
  });

  testApp('a record whose transaction waits as a possible duplicate is not '
      'offered', (tester, app) async {
    prepare(app);
    addExpense(app, card, -24000);
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -9000),
    ];
    final record = app.server.addShared(sam, 9000, whatFor: 'Taxi');
    app.server.addDuplicate(later, first, purpose: Shared(record));
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    expect(find.text('Already in the ledger'), findsNothing);
    expect(app.canSubmit, isTrue);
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
    final id = app.server.addShared(
      sam,
      23900,
      whatFor: 'Fridge',
      date: '2026-12-24',
      isOwn: false,
    );
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    await app.tap(find.text('Fridge, 239.00'));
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
    expect(
      find.text(
        'The record in the shared ledger becomes 250.00, '
        'sam will see the change.',
      ),
      findsOneWidget,
    );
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

  /// Another day of the month in the form of a transaction.
  Future<void> chooseDay(AppHarness app, String day) async {
    await app.tap(find.textContaining('Today'));
    await app.tester.pumpAndSettle();
    await app.tap(find.text(day).hitTestable());
    await app.tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await app.tester.pumpAndSettle();
    // The time stays.
    await app.tap(find.text('OK'));
    await app.tester.pumpAndSettle();
  }

  for (final follows in [true, false]) {
    testApp('another day of a transaction, the record follows: $follows', (
      tester,
      app,
    ) async {
      prepare(app);
      final id = addLarge(app);
      final record = app.server.addShared(
        sam,
        24000,
        date: '2026-12-24',
        transactionId: follows ? id : null,
      );
      // Linked later: only the first one is made of the transaction.
      if (!follows) app.server.review(id, Shared(record));
      await openTransaction(app);
      await app.open(find.text('Edit'), EditTransactionScreen);
      await chooseDay(app, '22');
      const sees = 'sam will see the change.';
      expect(
        find.text(
          'The day of the record in the shared ledger becomes Dec 22, $sees',
        ),
        follows ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('The record in the shared ledger stays as it is.'),
        follows ? findsNothing : findsOneWidget,
      );
      await app.type('Amount', '250');
      expect(
        find.text(
          'The record in the shared ledger becomes 250.00, Dec 22: $sees',
        ),
        follows ? findsOneWidget : findsNothing,
      );
      expect(find.textContaining(sees), findsNWidgets(follows ? 1 : 0));
    });
  }

  const deleted =
      'sam deleted the record of this transaction in the shared ledger.';
  const corrected =
      'sam corrected who paid in the shared record of this transaction.';

  for (final (became, text) in [
    ({'deleted': true}, deleted),
    ({'payer': 'partner'}, corrected),
  ]) {
    testApp('the other one has taken the transaction off its record '
        '(${became.keys.single}): the review and its page say it', (
      tester,
      app,
    ) async {
      prepare(app);
      final id = addLarge(app);
      app.server.addToReview(id);
      final record = app.server.addShared(sam, 24000, transactionId: id);
      app.server.changeShared(record, became, isOwn: false);
      await openTransaction(app);
      expect(find.text(text), findsOneWidget);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.byIcon(Icons.inbox_outlined).last);
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      app.turnOffPairs();
      await app.waitUntil(() => find.text(text).evaluate().isEmpty);
    });
  }

  for (final (title, act) in <(String, void Function(AppHarness, String))>[
    (
      'the user has deleted the record',
      (app, record) => app.server.changeShared(record, {'deleted': true}),
    ),
    (
      'the user took it off after the payer was put back',
      (app, record) {
        final server = app.server;
        final id = server.transactions.keys.single;
        for (final (i, payer) in ['partner', 'me'].indexed) {
          server.changeShared(
            record,
            {'payer': payer},
            isOwn: false,
            at: '2026-12-24T09:0$i:00.000Z',
          );
        }
        // It was not taken off meanwhile: that has not reached the user.
        server
          ..transactionHistory.removeLast()
          ..transactions[id]!['assignment'] = Shared(record).toJson()
          ..review(id, null, at: '2026-12-24T09:30:00.000Z');
      },
    ),
    (
      'the user took the transaction off before',
      (app, record) => app.server
        ..review(
          app.server.transactions.keys.single,
          null,
          at: '2026-12-24T11:20:00.000Z',
        )
        ..changeShared(record, {'deleted': true}, isOwn: false),
    ),
    (
      'the user took it off what they had corrected before it was linked',
      (app, record) {
        final id = app.server.transactions.keys.single;
        app.server
          ..review(id, null, at: '2026-12-24T09:00:00.000Z')
          ..changeShared(
            record,
            {'payer': 'me'},
            isOwn: false,
            at: '2026-12-24T09:10:00.000Z',
          )
          ..review(id, Shared(record), at: '2026-12-24T09:20:00.000Z')
          ..review(id, null, at: '2026-12-24T09:30:00.000Z');
      },
    ),
  ]) {
    testApp('nothing is said of the other one when $title', (
      tester,
      app,
    ) async {
      prepare(app);
      final id = addLarge(app);
      app.server.addToReview(id);
      act(
        app,
        app.server.addShared(sam, 24000, isOwn: false, transactionId: id),
      );
      await openTransaction(app);
      expect(find.text(deleted), findsNothing);
      expect(find.text(corrected), findsNothing);
      expect(find.text('Say what it was'), findsOneWidget);
    });
  }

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

  testApp('a record that was linked again does not follow the transaction', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = addLarge(app);
    final record = app.server.addShared(sam, 24000, transactionId: id);
    for (final payer in ['partner', 'me']) {
      app.server.changeShared(record, {'payer': payer}, isOwn: false);
    }
    app.server.review(id, Shared(record), at: '2026-12-24T11:40:00.000Z');
    await openTransaction(app);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '90');
    expect(
      find.text('The record in the shared ledger stays as it is.'),
      findsOneWidget,
    );
    expect(find.textContaining('sam will see'), findsNothing);
    await app.submit();
    await app.waitUntil(() => app.server.transactions[id]!['amount'] == -9000);
    expect(app.server.sharedExpenses[record]!['amount'], 24000);
  });

  const mayFollow =
      'The record in the shared ledger changes with this transaction only if '
      'it was made from it.';

  testApp('a server that does not say what follows: nothing is promised', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = addLarge(app);
    app.server
      ..saysAuthor = false
      ..addShared(sam, 24000, transactionId: id);
    await openTransaction(app);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '90');
    expect(find.text(mayFollow), findsOneWidget);
    expect(find.textContaining('becomes'), findsNothing);
    await app.type('Amount', '240');
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.open(find.text('Delete'), DeleteTransactionScreen);
    expect(find.text(mayFollow), findsOneWidget);
    expect(find.textContaining('is deleted from'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.open(find.text('Cancel assignment'), CancelAssignmentScreen);
    expect(find.text(mayFollow), findsOneWidget);
    await app.submit();
    await app.waitUntil(
      () => find.byType(CancelAssignmentScreen).evaluate().isEmpty,
    );
    expect(find.textContaining(mayFollow), findsOneWidget);
    expect(find.textContaining('without this transaction'), findsNothing);
  });

  testApp('nor what the balance is without the record from before', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server
      ..saysAuthor = false
      ..addShared(sam, 24000, transactionId: addLarge(app));
    await openTransaction(app);
    await app.open(find.text('Change what it was'), AssignScreen);
    await app.open(find.text('Settlement'), RecordFormScreen);
    expect(app.canSubmit, isTrue);
    expect(find.byType(LedgerChange), findsNothing);
  });

  testApp('nor for what was said in the review', (tester, app) async {
    prepare(app);
    addExpense(app, card, -24000);
    app.server.saysAuthor = false;
    await openAssign(app);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    await app.submit();
    await app.waitFor(find.text(mayFollow));
    expect(find.textContaining('“Undo”'), findsNothing);
  });

  testApp('nor with the module off', (tester, app) async {
    prepare(app);
    final id = addLarge(app);
    app.server
      ..saysAuthor = false
      ..addShared(sam, 24000, transactionId: id);
    await openTransaction(app);
    app.turnOffPairs();
    await app.waitUntil(() => find.textContaining('sam').evaluate().isEmpty);
    await app.open(find.text('Edit'), EditTransactionScreen);
    await app.type('Amount', '90');
    expect(find.text(mayFollow), findsOneWidget);
    expect(find.textContaining('changes too'), findsNothing);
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
    await app.waitFor(find.text('sam owes you 240.00'));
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

  testApp('what it was of a deleted account cannot be changed', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(
      app.server.addPair(null, PairStatus.broken),
      24000,
      transactionId: addLarge(app),
    );
    await openTransaction(app);
    expect(
      find.text(
        'The account of the joint payer is deleted: '
        'what this was cannot be changed',
      ),
      findsOneWidget,
    );
  });

  for (final (saysAuthor, text) in [
    (
      true,
      'Both are in one shared ledger: '
          'the record of the second one is deleted.',
    ),
    (false, mayFollow),
  ]) {
    testApp('two transactions of one shared expense: whose record goes, the '
        'server says it: $saysAuthor', (tester, app) async {
      prepare(app);
      final [first, later] = [
        for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
      ];
      app.server
        ..saysAuthor = saysAuthor
        ..addShared(sam, 24000, transactionId: first)
        ..addDuplicate(
          later,
          first,
          purpose: Shared(app.server.addShared(sam, 24000)),
        );
      await openApp(app);
      await app.tap(find.byIcon(Icons.inbox_outlined).last);
      await app.waitFor(find.text(text));
    });
  }
}
