import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/ledger/break_link_screen.dart';
import 'package:vektor_app/src/ui/ledger/delete_record_screen.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_app/src/ui/ledger/shares_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import 'ledger_support.dart';

void main() {
  late String sam;

  testApp('S-21e: the three empty states say how to begin', (
    tester,
    app,
  ) async {
    app.server.settings['modules'] = [
      Module.debts.name,
      Module.sharedExpenses.name,
    ];
    await app.openMore();
    await app.tap(find.text('Debts'));
    await app.waitFor(find.byType(DebtsScreen));
    await app.settle();
    expect(find.text('No debts yet'), findsOneWidget);
    expect(find.text('Add a counterparty'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Shared expenses'));
    await app.waitFor(find.byType(PairsScreen));
    await app.settle();
    expect(find.text('No joint payers yet'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Invite'), findsOneWidget);

    app.server
      ..addPair('sam', PairStatus.active)
      ..change();
    await app.waitFor(find.text('sam'));
    await app.tap(find.text('sam'));
    await app.waitFor(find.byType(LedgerScreen));
    await app.settle();
    expect(find.text('Balance'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('No shared expenses yet'), findsOneWidget);
    expect(
      find.text('Record the first one: both of you will see it.'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(FilledButton, 'Record an expense'),
      findsOneWidget,
    );
  });

  testApp('the list says who owes whom, also of a broken link', (
    tester,
    app,
  ) async {
    final server = app.server;
    sam = server.addPair('sam', PairStatus.active);
    server
      ..addShared(sam, 12800)
      ..addShared(
        server.addPair('kim', PairStatus.active),
        3000,
        payer: Payer.partner,
      )
      ..addShared(server.addPair('jo', PairStatus.active), 0)
      ..addPair('noa', PairStatus.active)
      ..addShared(server.addPair('ash', PairStatus.broken), 2000);
    await app.openPairs();

    for (final (name, text, amount) in [
      ('sam', 'owes you', '64.00'),
      ('kim', 'you owe', '15.00'),
      ('jo', 'settled', '0.00'),
      ('noa', 'you are linked', null),
      ('ash', 'owes you, the link is broken', '10.00'),
    ]) {
      final entry = find.ancestor(
        of: find.text(name),
        matching: find.byType(InkWell),
      );
      expect(
        find.descendant(of: entry, matching: find.text(text)),
        findsOneWidget,
        reason: name,
      );
      if (amount != null) {
        expect(
          find.descendant(of: entry, matching: find.text(amount)),
          findsOneWidget,
          reason: name,
        );
      }
    }
  });

  testApp('AC-41: every record says who, what, how much and by whom', (
    tester,
    app,
  ) async {
    final server = app.server;
    sam = server.addPair('sam', PairStatus.active);
    server
      ..addShared(sam, 9000, payer: Payer.partner, date: '2026-12-01')
      ..addShared(sam, 4500, shares: null, date: '2026-12-02')
      ..addShared(sam, 10000, whatFor: 'Groceries', date: '2026-12-20')
      ..addShared(
        sam,
        3600,
        payer: Payer.partner,
        date: '2026-12-21',
        shares: const PercentShares(25),
      );
    final taxi = server.addShared(sam, 2000, whatFor: 'Taxi');
    server.changeShared(taxi, {'deleted': true}, isOwn: false);
    await app.openLedger('sam');

    // 50 of the groceries less 9 of what Sam has paid.
    expect(find.text('sam owes you'), findsOneWidget);
    expect(find.text('41.00'), findsOneWidget);
    expect(find.text('Not part of “can spend”'), findsOneWidget);
    expect(find.text('You paid 100.00'), findsOneWidget);
    expect(find.text('+50.00'), findsOneWidget);
    expect(find.text('Groceries, Dec 20, shared equally'), findsOneWidget);
    expect(find.text('sam paid 36.00'), findsOneWidget);
    expect(find.text('-9.00'), findsOneWidget);
    expect(find.text('Dec 21, your share 25%'), findsOneWidget);
    expect(find.text('You gave sam 45.00'), findsOneWidget);
    expect(find.text('The balance became 0.00'), findsOneWidget);
    // It is not counted, and it is there.
    expect(find.text('You paid 20.00, deleted'), findsOneWidget);
    expect(find.text('Deleted by sam, today 12:30'), findsOneWidget);
  });

  testApp('a long ledger is shown in parts', (tester, app) async {
    sam = app.server.addPair('sam', PairStatus.active);
    for (var i = 1; i <= 23; i++) {
      app.server.addShared(
        sam,
        1000,
        whatFor: 'No. $i',
        date: '2026-11-${10 + i % 20}',
      );
    }
    await app.openLedger('sam');
    expect(find.text('Open'), findsNWidgets(20));
    await app.tap(find.text('Show earlier records'));
    await tester.pump();
    expect(find.text('Open'), findsNWidgets(23));
    expect(find.text('Show earlier records'), findsNothing);
  });

  testApp('AC-66, AC-198: a record keeps who has changed what, and when', (
    tester,
    app,
  ) async {
    final server = app.server;
    final card = server.addAccount('Card', minor: 80000);
    sam = server.addPair('sam', PairStatus.active);
    final id = server.addShared(
      sam,
      10000,
      whatFor: 'Groceries',
      transactionId: server.addTransaction(card, -10000),
    );
    server
      ..changeShared(id, {
        'amount': {'minor': 12000, 'currency': 'EUR'},
      }, isOwn: false)
      ..changeShared(id, {
        'whatFor': 'Dinner',
        'shares': const PercentShares(25).toJson(),
      }, at: '2026-12-24T12:00:00.000Z');
    await app.openLedger('sam');
    expect(find.text('You changed it, today 13:00'), findsOneWidget);
    await app.open(find.text('Open'), RecordScreen);

    expect(find.text('Dinner'), findsWidgets);
    expect(find.text('Shared with sam, Dec 10'), findsOneWidget);
    expect(find.text('sam owes you 90.00 of it'), findsOneWidget);
    expect(find.text('30.00'), findsOneWidget);
    expect(became('100.00', '120.00'), findsOneWidget);
    expect(find.text('sam, today 12:30'), findsOneWidget);
    expect(became('Groceries', 'Dinner'), findsOneWidget);
    expect(became('shared equally', 'your share 25%'), findsOneWidget);
    expect(find.text('You, today 13:00'), findsNWidgets(2));
    // The money has not become more on the card.
    expect(find.text('-100.00'), findsOneWidget);
    await app.open(find.text('Your transaction'), TransactionScreen);
    expect(find.text('Shared expense: sam'), findsOneWidget);
  });

  testApp('nothing is said of a transaction of the other one', (
    tester,
    app,
  ) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 10000, payer: Payer.partner);
    await app.openLedger('sam');
    await app.open(find.text('Open'), RecordScreen);
    expect(find.text('Your transaction'), findsNothing);
    // It is no money of the user.
    expect(find.text('No transaction of yours is here'), findsNothing);
    await app.open(find.text('Delete'), DeleteRecordScreen);
    expect(
      find.text(
        'None of your transactions belongs to it: '
        'your balances do not change.',
      ),
      findsOneWidget,
    );
  });

  for (final (minor, wasInReview, text) in [
    (24000, false, 'waits in “Review” again'),
    (4000, true, 'waits in “Review” again'),
    (4000, false, 'as everyday spending'),
  ]) {
    testApp('before a record of $minor is deleted (in the review: '
        '$wasInReview): what becomes of the balance and the transaction', (
      tester,
      app,
    ) async {
      final server = app.server;
      final card = server.addAccount('Card', minor: 80000);
      sam = server.addPair('sam', PairStatus.active);
      final own = server.addTransaction(card, -minor);
      if (wasInReview) server.addToReview(own);
      final id = server.addShared(sam, minor, transactionId: own);
      server.addShared(sam, 6400);
      await app.openLedger('sam');
      await app.open(find.text('Open').last, RecordScreen);
      await app.open(find.text('Delete'), DeleteRecordScreen);

      expect(find.text('Delete the record?'), findsOneWidget);
      expect(
        became('${(minor ~/ 2 + 3200) ~/ 100}.00', '32.00'),
        findsOneWidget,
      );
      expect(
        find.text('sam will see in the history that you deleted it.'),
        findsOneWidget,
      );
      expect(find.textContaining(text), findsOneWidget);
      expect(find.text('It cannot be brought back.'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.text('The record is deleted'));
      expect(app.lastSent, [
        'deleteSharedExpense',
        {'expenseId': id},
      ]);
      await app.waitFor(find.text('You paid ${minor ~/ 100}.00, deleted'));
      expect(server.transactions[own]!['assignment'], isNull);
    });
  }

  testApp('the usual shares are saved, never as amounts', (tester, app) async {
    sam = app.server.addPair('sam', PairStatus.active);
    await app.openLedger('sam');
    await app.open(find.text('Shares and the link'), SharesScreen);
    expect(find.text('Amounts'), findsNothing);
    expect(app.canSubmit, isFalse);
    await app.tap(find.text('Percent'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '130');
    await tester.pump();
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter a whole percent from 0 to 100.'), findsWidgets);
    await tester.enterText(find.byType(TextField), '60');
    await tester.pump();
    expect(find.text('sam: 40%'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('The usual shares are saved'));
    expect(app.lastSent, [
      'setDefaultShares',
      {
        'pairId': sam,
        'shares': {'type': 'percent', 'own': 60},
      },
    ]);
  });

  testApp('the link is broken only after a question, then it is read only', (
    tester,
    app,
  ) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 12800);
    await app.openLedger('sam');
    await app.open(find.text('Shares and the link'), SharesScreen);
    await app.open(find.text('Break the link'), BreakLinkScreen);
    expect(find.text('Break the link with sam?'), findsOneWidget);
    expect(find.text('sam owes you 64.00'), findsOneWidget);
    expect(app.server.applied, isEmpty);
    await app.tap(find.text('Keep'));
    await tester.pumpAndSettle();
    await app.open(find.text('Break the link'), BreakLinkScreen);
    await app.submit();
    await app.waitFor(find.text('Read-only'));
    await tester.pumpAndSettle();

    expect(app.lastSent, [
      'breakPair',
      {'pairId': sam},
    ]);
    expect(find.byType(LedgerScreen), findsOneWidget);
    expect(find.text('The final balance'), findsOneWidget);
    expect(find.text('64.00'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('Shares and the link'), findsNothing);
    await app.open(find.text('Open'), RecordScreen);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
  });

  testApp('the ledger with a deleted account stays, without a name', (
    tester,
    app,
  ) async {
    sam = app.server.addPair(null, PairStatus.broken);
    app.server.addShared(sam, 12800, payer: Payer.partner);
    await app.openLedger('Deleted account');
    expect(find.text('Deleted account paid 128.00'), findsOneWidget);
    expect(
      find.text(
        'This account was deleted. The history stays with you, '
        'new records are not possible.',
      ),
      findsOneWidget,
    );
    expect(find.byType(FilledButton), findsNothing);
    await app.open(find.text('Open'), RecordScreen);
    expect(find.text('Deleted account, Dec 10'), findsOneWidget);
    expect(find.textContaining('This account was deleted.'), findsOneWidget);
    expect(find.textContaining('both of you'), findsNothing);
  });

  for (final (shares, payer, option) in [
    (const EqualShares(), Payer.me, 'Shared expense'),
    (null, Payer.partner, 'Settlement'),
  ]) {
    testApp('a record without a transaction says how to link one: $option', (
      tester,
      app,
    ) async {
      sam = app.server.addPair('sam', PairStatus.active);
      final id = app.server.addShared(
        sam,
        10000,
        shares: shares,
        payer: payer,
        isOwn: false,
      );
      await app.openLedger('sam');
      await app.open(find.text('Open'), RecordScreen);
      expect(find.text('No transaction of yours is here'), findsOneWidget);
      expect(
        find.text(
          'If you have one of this money, open it in the review or in the '
          'history, choose “$option”, then this record.',
        ),
        findsOneWidget,
      );
      app.server
        ..changeShared(id, {'deleted': true}, isOwn: false)
        ..change();
      await app.waitFor(find.text('This record is deleted'));
      expect(find.text('No transaction of yours is here'), findsNothing);
    });
  }

  testApp('in Russian words say who gave the money', (tester, app) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server
      ..addShared(sam, 4500, shares: null)
      ..addShared(sam, 1500, shares: null, payer: Payer.partner);
    await app.openLedger('sam', locale: const Locale('ru'));
    expect(find.text('Вы отдали sam 45,00'), findsOneWidget);
    expect(find.text('Вы получили от sam 15,00'), findsOneWidget);
  });

  testApp('without a connection everything is read, nothing is recorded', (
    tester,
    app,
  ) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 12800);
    await app.openLedger('sam');
    await app.goOffline();
    await app.settle();
    expect(find.text('64.00'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
    await app.open(find.text('Open'), RecordScreen);
    expect(find.text('Server connection needed'), findsOneWidget);
  });

  testApp('without numbers from the server nobody is said to be settled', (
    tester,
    app,
  ) async {
    app.server
      ..hasFeed = false
      ..addShared(app.server.addPair('sam', PairStatus.active), 12800);
    await app.openPairs();
    expect(find.text('settled'), findsNothing);
    await app.tap(find.text('sam'));
    await app.waitFor(find.byType(LedgerScreen));
    await app.settle();
    expect(find.text('Settled'), findsNothing);
    expect(find.text('You paid 128.00'), findsOneWidget);
  });

  testApp('the other one breaks the link while the ledger is open', (
    tester,
    app,
  ) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 12800);
    await app.openLedger('sam');
    app.server.setPairStatus(sam, PairStatus.broken);
    await app.waitFor(find.text('Read-only'));
    expect(find.byType(FilledButton), findsNothing);
  });

  testApp('AC-46: the ledger is hidden while the module is off', (
    tester,
    app,
  ) async {
    sam = app.server.addPair('sam', PairStatus.active);
    app.server.addShared(sam, 12800, whatFor: 'Groceries');
    await app.openLedger('sam');
    await app.open(find.text('Open'), RecordScreen);
    app.turnOffPairs();
    await app.waitFor(find.text('The module “Shared expenses” is off'));
    expect(find.textContaining('sam'), findsNothing);
    expect(find.textContaining('Groceries'), findsNothing);
    app.turnPairsOn();
    await app.waitFor(find.text('Groceries'));
  });
}
