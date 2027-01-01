import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_app/src/ui/ledger/shares_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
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

  const onlyHere =
      'Only what you change here is saved. '
      'The rest stays as it is in the ledger, not as it is on this screen.';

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
    await expectTogether(
      tester,
      'What for, if you like',
      'Share out 10.00 more.',
    );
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
    await app.waitFor(find.text('Saved'));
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
    await app.waitFor(find.text('Saved'));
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
    expect(find.text('Now: 80.00\n$onlyHere'), findsOneWidget);
    expect(find.text('Pizza'), findsOneWidget);
    // Of the 80.00 half is owed, nothing changes that.
    expect(find.text('60.00'), findsOneWidget);
    expect(became('40.00', '30.00'), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Saved'));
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
      // The button is dimmed only when another try does not help.
      expect(app.canSubmit, code != 'notFound');
      expect(
        find.text('The record could not be saved'),
        code == 'notFound' ? findsNWidgets(2) : findsNothing,
      );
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

  /// Loses the answer to what the form holds: the server has applied it.
  Future<void> loseAnswer(AppHarness app) async {
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitUntil(() => app.server.losesAnswerTo == null);
    await app.waitUntil(() => app.canSubmit);
  }

  Future<void> chooseDay(AppHarness app, String from, String to) async {
    await app.tap(find.text(from));
    await app.tester.pumpAndSettle();
    await app.tap(find.text(to).hitTestable());
    await app.tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await app.tester.pumpAndSettle();
  }

  Future<void> choose(AppHarness app, String chip) async {
    await app.tap(find.widgetWithText(Chip, chip));
    await app.tester.pump();
  }

  final fields =
      <
        String,
        ({
          Future<void> Function(AppHarness app) change,
          Future<void> Function(AppHarness app) back,
          Object? old,
        })
      >{
        'amount': (
          change: (app) => app.type('Amount', '64'),
          back: (app) => app.type('Amount', '60'),
          old: money(6000),
        ),
        'date': (
          change: (app) => chooseDay(app, 'Dec 10', '11'),
          back: (app) => chooseDay(app, 'Dec 11', '10'),
          old: '2026-12-10',
        ),
        'payer': (
          change: (app) => choose(app, 'sam'),
          back: (app) => choose(app, 'You'),
          old: 'me',
        ),
        'shares': (
          change: (app) => choose(app, 'Percent'),
          back: (app) => choose(app, 'Equal'),
          old: {'type': 'equal'},
        ),
        'whatFor': (
          change: (app) => app.type('What for, if you like', 'Pizza'),
          back: (app) => app.type('What for, if you like', 'Dinner'),
          old: 'Dinner',
        ),
      };

  for (final MapEntry(key: field, value: (:change, :back, :old))
      in fields.entries) {
    testApp('after a lost answer the old value is a change too: $field', (
      tester,
      app,
    ) async {
      final id = await openEdit(app);
      await change(app);
      await loseAnswer(app);
      await back(app);
      await tester.pumpAndSettle();
      expect(find.text('Nothing has changed yet.'), findsNothing);
      expect(find.textContaining('was 60.00'), findsNothing);
      await app.submit();
      await app.waitFor(find.byType(RecordScreen));
      expect(app.lastPayload, {'expenseId': id, field: old});
      expect(app.server.applied, hasLength(2));
    });
  }

  testApp('only what may be there already is sent again', (tester, app) async {
    final id = await openEdit(app);
    await app.type('Amount', '64');
    await loseAnswer(app);
    await app.type('Amount', '60');
    await app.type('What for, if you like', 'Pizza');
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.byType(RecordScreen));
    expect(app.lastPayload, {
      'expenseId': id,
      'amount': money(6000),
      'whatFor': 'Pizza',
    });
  });

  testApp('a refusal says that nothing is there', (tester, app) async {
    await openEdit(app);
    await app.type('Amount', '64');
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.amount'},
    );
    await app.submit();
    await app.waitFor(
      find.textContaining('The server has not accepted this amount.'),
    );
    await app.type('Amount', '60');
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
  });

  testApp('after a lost answer the old usual shares are a change too', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    await app.openLedger('sam');
    await app.open(find.text('Shares and the link'), SharesScreen);
    await choose(app, 'Percent');
    await app.type('You, %', '60');
    await loseAnswer(app);
    await choose(app, 'Equal');
    await app.submit();
    await app.waitFor(find.byType(LedgerScreen));
    expect(app.lastPayload, {
      'pairId': sam,
      'shares': {'type': 'equal'},
    });
  });

  testApp('usual shares that were not saved are not left without a question', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addPair('sam', PairStatus.active);
    await app.openLedger('sam');
    await app.open(find.text('Shares and the link'), SharesScreen);
    await choose(app, 'Percent');
    await app.type('You, %', '60');
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The usual shares are not saved'));
    await app.tap(find.text('Stay'));
    await tester.pumpAndSettle();
    expect(app.field('You, %'), findsOneWidget);
    await choose(app, 'Equal');
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(LedgerScreen), findsOneWidget);
  });

  AmountShares amounts(int own, int partner) => AmountShares(
    own: Money(own, currencies['EUR']!),
    partner: Money(partner, currencies['EUR']!),
  );

  testApp('the shares are compared with the amount that the other one has '
      'given meanwhile', (tester, app) async {
    final id = await openEdit(app, shares: amounts(3000, 3000));
    app.server
      ..changeShared(id, {
        'amount': money(8000),
        'shares': amounts(4000, 4000).toJson(),
      }, isOwn: false)
      ..change();
    await app.waitFor(find.text('Now: 80.00, your share 40.00\n$onlyHere'));
    await app.type('You', '45');
    await app.type('sam', '15');
    expect(
      find.text('The shares are 60.00, the expense is 80.00'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    await app.type('sam', '35');
    expect(app.canSubmit, isTrue);
  });

  testApp('the amount is compared with the shares that the other one has '
      'given meanwhile', (tester, app) async {
    final id = await openEdit(app);
    app.server
      ..changeShared(id, {'shares': amounts(3000, 3000).toJson()}, isOwn: false)
      ..change();
    await app.waitFor(find.text('Now: your share 30.00\n$onlyHere'));
    await app.type('Amount', '80');
    expect(
      find.text('The shares are 60.00, the expense is 80.00'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('what was sent from here is not a change of the other one', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    await app.type('Amount', '64');
    await loseAnswer(app);
    app.server
      ..changeShared(
        id,
        {'date': '2026-12-12'},
        isOwn: false,
        at: '2026-12-24T11:35:00.000Z',
      )
      ..change();
    await app.waitFor(find.text('Now: Dec 12\n$onlyHere'));
  });

  testApp('the shares on the screen can be said again when the other one has '
      'changed them', (tester, app) async {
    final id = await openEdit(app);
    app.server
      ..changeShared(id, {'shares': amounts(3000, 3000).toJson()}, isOwn: false)
      ..change();
    await app.waitFor(find.textContaining('Now: your share 30.00'));
    await app.type('Amount', '90');
    expect(app.canSubmit, isFalse);
    // It is chosen already.
    await choose(app, 'Equal');
    expect(app.canSubmit, isTrue);
    await app.submit();
    await app.waitUntil(() => find.byType(RecordFormScreen).evaluate().isEmpty);
    expect(app.lastSent, [
      'editSharedExpense',
      {
        'expenseId': id,
        'amount': {'minor': 9000, 'currency': 'EUR'},
        'shares': {'type': 'equal'},
      },
    ]);
  });

  testApp('what the other one has changed meanwhile is named as it is now', (
    tester,
    app,
  ) async {
    final id = await openEdit(app);
    app.server
      ..changeShared(id, {
        'payer': 'partner',
        'date': '2026-12-09',
        'whatFor': 'Lunch',
      }, isOwn: false)
      ..change();
    await app.waitFor(find.text('Now: sam paid, Dec 9, Lunch\n$onlyHere'));
    app.server
      ..changeShared(id, {'whatFor': null}, isOwn: false)
      ..change();
    await app.waitFor(
      find.text('Now: sam paid, Dec 9, no “What for”\n$onlyHere'),
    );
  });

  const noBalance = 'No balance changes, your everyday spending becomes ';

  /// Chooses it in the list, which says the [note] too.
  Future<void> chooseNoAccount(AppHarness app, String note) async {
    expect(find.text(note), findsNothing);
    await app.tap(find.text('Card'));
    await app.tester.pumpAndSettle();
    expect(find.text(note), findsOneWidget);
    await app.tap(find.text('No account'));
    await app.tester.pumpAndSettle();
    expect(find.byType(RecordFormScreen), findsOneWidget);
    expect(find.text(note), findsOneWidget);
  }

  testApp('without an account the share of the other one is taken off the '
      'everyday spending, and that is said before', (tester, app) async {
    await openNew(app, 'Record an expense');
    await chooseNoAccount(app, '${noBalance}smaller by sam’s share');
    await app.type('Amount', '45.01');
    expect(
      find.text('${noBalance}smaller by 22.50 (sam’s share)'),
      findsOneWidget,
    );
    // Nothing of it is of the other one.
    await choose(app, 'Percent');
    await app.type('You, %', '100');
    expect(find.textContaining('everyday spending'), findsNothing);
  });

  // Of who owes 30.00: the settlement begins with that.
  for (final (owes, change) in [
    (Payer.partner, 'smaller'),
    (Payer.me, 'larger'),
  ]) {
    testApp('a settlement without an account makes the everyday spending '
        '$change, and that is said before', (tester, app) async {
      app.server
        ..addAccount('Card', minor: 80000)
        ..addShared(
          app.server.addPair('sam', PairStatus.active),
          6000,
          payer: owes,
        );
      await app.openLedger('sam');
      await app.open(find.text('Settle up'), RecordFormScreen);
      expect(find.textContaining('only settles the shared'), findsOneWidget);
      await chooseNoAccount(app, '$noBalance$change by 30.00');
      expect(find.textContaining('only settles the shared'), findsNothing);
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();
      expect(find.text('$noBalance$change by this amount'), findsOneWidget);
    });
  }

  testApp('a new record says what the other one will see', (tester, app) async {
    await openNew(app, 'Record an expense');
    expect(
      find.text('sam will see the amount, the day, the shares and “What for”'),
      findsOneWidget,
    );
    expect(
      find.text('The transaction and the account stay yours only.'),
      findsOneWidget,
    );
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.open(find.text('Settle up'), RecordFormScreen);
    expect(
      find.textContaining(
        'sam will see the amount and the day, '
        'but not the transaction or the account.',
      ),
      findsOneWidget,
    );
  });

  testApp('when nobody owes, who gives the money is not guessed', (
    tester,
    app,
  ) async {
    await openNew(app, 'Settle up');
    await app.type('Amount', '20');
    expect(find.text('Choose who gave the money.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    for (final name in ['You', 'sam']) {
      expect(
        tester.widget<Chip>(find.widgetWithText(Chip, name)).isSelected,
        isFalse,
      );
    }
    expect(find.text('From the account'), findsNothing);
    expect(find.text('To the account'), findsNothing);
    await choose(app, 'sam');
    expect(find.text('To the account'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastPayload, containsPair('payer', 'partner'));
  });
}
