import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import 'ledger_support.dart';

void main() {
  late String card;
  late String sam;

  Future<void> openNew(AppHarness app, String button) async {
    card = app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    await app.openLedger('sam');
    await app.open(find.text(button), RecordFormScreen);
  }

  /// The form of the content of a record of 60.00 with a transaction.
  Future<String> openEdit(
    AppHarness app, {
    ShareSpec shares = const EqualShares(),
  }) async {
    final server = app.server;
    card = server.addAccount('Card', minor: 80000);
    sam = server.addPair('sam', PairStatus.active);
    final id = server.addShared(
      sam,
      6000,
      whatFor: 'Dinner',
      shares: shares,
      transactionId: server.addTransaction(card, -6000),
    );
    await app.openLedger('sam');
    await app.open(find.text('Open'), RecordScreen);
    await app.open(find.text('Edit'), RecordFormScreen);

    return id;
  }

  Object money(int minor) => {'minor': minor, 'currency': 'EUR'};

  testApp('S-24: an expense is recorded with its transaction', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await app.type('Amount', '100.01');
    await app.type('What for, if you like', ' Groceries ');
    // The odd cent is of who has paid.
    expect(find.text('50.01'), findsOneWidget);
    expect(find.text('50.00'), findsWidgets);
    expect(became('0.00', '50.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(app.lastSent, [
      'recordSharedExpense',
      {
        'pairId': sam,
        'amount': money(10001),
        'date': '2026-12-24',
        'payer': 'me',
        'shares': {'type': 'equal'},
        'whatFor': 'Groceries',
        'accountId': card,
      },
    ]);
    await app.waitFor(find.text('You paid 100.01'));
    expect(find.text('+50.00'), findsOneWidget);
  });

  testApp('what the other one has paid has no account of the user', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    expect(find.text('From the account'), findsOneWidget);
    await app.type('Amount', '36');
    await app.tap(find.widgetWithText(Chip, 'sam'));
    await tester.pump();
    expect(find.text('From the account'), findsNothing);
    expect(find.text('You owe sam'), findsOneWidget);
    expect(became('0.00', '18.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      allOf([containsPair('payer', 'partner'), isNot(contains('accountId'))]),
    );
  });

  testApp('AC-159: shares in percent, the usual ones come first', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.pairs[sam]!['default_shares'] = const PercentShares(33).toJson();
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount', '100');
    expect(find.text('33.00'), findsOneWidget);
    expect(find.text('67.00'), findsWidgets);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      containsPair('shares', {'type': 'percent', 'own': 33}),
    );
  });

  testApp('S-24c: shares that do not add up say by how much', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '100');
    await app.tap(find.text('Amounts'));
    await tester.pump();
    await app.type('You', '40');
    await app.type('sam', '50');
    expect(
      find.text('The shares are 90.00, the expense is 100.00'),
      findsOneWidget,
    );
    expect(find.text('Share out 10.00 more.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await app.type('sam', '70');
    expect(find.text('Make the shares 10.00 smaller.'), findsOneWidget);
    await app.type('sam', '60');
    expect(app.canSubmit, isTrue);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      containsPair('shares', {
        'type': 'amounts',
        'own': money(4000),
        'partner': money(6000),
      }),
    );
  });

  testApp('a settlement begins with the balance, and is no income', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 12800);
    await app.openLedger('sam');
    await app.open(find.text('Settle up'), RecordFormScreen);
    expect(find.text('sam gave you'), findsOneWidget);
    expect(
      tester.widget<TextField>(app.field('sam gave you')).controller!.text,
      '64.00',
    );
    expect(became('64.00', '0.00'), findsOneWidget);
    expect(find.text('Not income and not an expense'), findsOneWidget);
    // More than the debt.
    await app.type('sam gave you', '70');
    expect(find.text('After this you owe sam 6.00.'), findsOneWidget);
    await app.type('sam gave you', '64');
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastSent, [
      'recordSettlement',
      {
        'pairId': sam,
        'amount': money(6400),
        'date': '2026-12-24',
        'payer': 'partner',
        'accountId': card,
      },
    ]);
    await app.waitFor(find.text('Settled'));
  });

  testApp(
    'a settlement of who owes is from the user, also without an account',
    (tester, app) async {
      app.server
        ..addAccount('Card', minor: 80000)
        ..addShared(
          app.server.addPair('sam', PairStatus.active),
          12800,
          payer: Payer.partner,
        );
      await app.openLedger('sam');
      await app.open(find.text('Settle up'), RecordFormScreen);
      expect(find.text('You gave sam'), findsOneWidget);
      expect(find.text('From the account'), findsOneWidget);
      await app.tap(find.text('Card'));
      await tester.pumpAndSettle();
      await app.tap(find.text('No account'));
      await tester.pumpAndSettle();
      await app.submit();
      await app.waitFor(find.text('Recorded'));
      expect(
        app.lastPayload,
        allOf([containsPair('payer', 'me'), isNot(contains('accountId'))]),
      );
    },
  );

  testApp('of an edit only what was changed is sent, the transaction stays', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    expect(app.canSubmit, isFalse);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    await app.type('Amount', '64');
    expect(find.text('was 60.00'), findsOneWidget);
    expect(became('30.00', '32.00'), findsOneWidget);
    expect(find.text('sam will see the change'), findsOneWidget);
    expect(
      find.textContaining('Your transaction stays as it is: 60.00.'),
      findsOneWidget,
    );
    await app.type('What for, if you like', '');
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastSent, [
      'editSharedExpense',
      {'expenseId': id, 'amount': money(6400), 'whatFor': ''},
    ]);
    expect(app.server.transactions.values.single['amount'], -6000);
  });

  testApp('another payer takes the transaction off the record', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    await app.tap(find.widgetWithText(Chip, 'sam'));
    await tester.pump();
    expect(
      find.textContaining(
        'Your transaction will not belong to this record any more.',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastPayload, {'expenseId': id, 'payer': 'partner'});
    await app.waitUntil(() => find.text('Your transaction').evaluate().isEmpty);
  });

  testApp('the other one changes the record while it is open here', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    await app.type('What for, if you like', 'Pizza');
    app.server
      ..changeShared(id, {'amount': money(8000)}, isOwn: false)
      ..change();
    await app.waitFor(
      find.text('The record was changed while it was open here'),
    );
    expect(find.text('Pizza'), findsOneWidget);
    // Of the 80.00 half is owed, nothing changes that.
    expect(find.text('60.00'), findsOneWidget);
    expect(became('40.00', '30.00'), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    // The amount of the other one stays.
    expect(app.lastPayload, {'expenseId': id, 'whatFor': 'Pizza'});
    expect(app.server.sharedExpenses[id]!['amount'], 8000);
  });

  testApp('the other one deletes the record while it is open here', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    await app.type('What for, if you like', 'Pizza');
    app.server
      ..changeShared(id, {'deleted': true}, isOwn: false)
      ..change();
    await app.waitFor(find.text('This record is deleted'));
    expect(app.canSubmit, isFalse);
    // What was typed is not lost.
    expect(find.text('Pizza'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    if (find.byType(RecordScreen).evaluate().isEmpty) {
      await app.tap(find.text('Leave'));
      await tester.pumpAndSettle();
    }
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Record deleted'), findsNothing);
  });

  testApp('the other one breaks the link while a record is typed', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    app.server.setPairStatus(sam, PairStatus.broken);
    await app.waitFor(find.text('The link is broken'));
    expect(app.canSubmit, isFalse);
    expect(find.text('45'), findsOneWidget);
  });

  testApp('the server knows first that the link is broken', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    app.server.commandRefusal = ('pairBroken', const {});
    await app.submit();
    await app.waitFor(find.text('The link with this joint payer is broken'));
    expect(find.text('45'), findsOneWidget);
  });

  for (final (code, params, text) in [
    ('notFound', const <String, Object?>{}, 'The record could not be saved'),
    (
      'invalidPayload',
      const {'field': 'payload.amount'},
      'The server has not accepted this amount.',
    ),
  ]) {
    testApp('a refusal ($code) says what to do', (tester, app) async {
      await openNew(app, 'Record an expense');
      await app.type('Amount', '45');
      app.server.commandRefusal = (code, params);
      await app.submit();
      await app.waitFor(find.textContaining(text));
      expect(app.server.sharedExpenses, isEmpty);
    });
  }

  testApp('S-24d: after a lost answer the same record is not made twice', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    final ids = <String>{};
    app.server
      ..onCommand = ids.add
      ..losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitUntil(() => app.server.losesAnswerTo == null);
    await app.waitFor(find.text('Try again'));
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(ids, hasLength(1));
    expect(app.server.sharedExpenses, hasLength(1));
    await app.waitFor(find.byType(LedgerScreen));
  });

  testApp('a record that may be there is not left without a question', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The record may have been saved already'));
    expect(
      find.text('Check the shared ledger when there is a connection.'),
      findsOneWidget,
    );
  });

  testApp('without a connection the form keeps what was typed', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    await app.goOffline();
    await app.settle();
    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
    await app.goOnline();
    await app.waitUntil(() => app.canSubmit);
    expect(find.text('45'), findsOneWidget);
  });

  testApp('a day that has not come cannot be recorded', (tester, app) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    await app.tap(find.text('Dec 24'));
    await tester.pumpAndSettle();
    await app.tap(find.text('30').hitTestable());
    await tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('This day has not come yet.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
  });

  testApp('a form is hidden while the module is off, the text is kept', (
    tester,
    app,
  ) async {
    await openNew(app, 'Record an expense');
    await app.type('Amount', '45');
    app.turnOffPairs();
    await app.waitFor(find.text('The module “Shared expenses” is off'));
    expect(app.canSubmit, isFalse);
    expect(find.textContaining('sam'), findsNothing);
    app.turnPairsOn();
    await app.waitFor(find.text('45'));

    app.server.commandRefusal = ('moduleDisabled', const {});
    await app.submit();
    await app.waitFor(find.text('This module is off'));
    expect(app.server.sharedExpenses, isEmpty);
  });
}
