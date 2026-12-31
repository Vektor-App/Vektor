import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/savings/rules_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/savings.dart';
import '../entry/entry_support.dart';
import 'history_support.dart';

const _command = 'POST /v1/commands';

const _other = '00000000-0000-4000-a000-000000000001';

/// The balances of the feed are of 10:00, the clock shows 13:00.
const _before = '2026-12-24T08:00:00.000Z';

/// On the screen.
double _leftOf(SemanticsNode node) {
  var rect = node.rect;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }

  return rect.left;
}

void main() {
  Future<void> openHistory(AppHarness app, [String name = 'Card']) async {
    await app.tap(find.text(name).last);
    // The local database is read: until then the screen has only the name.
    await app.waitFor(
      find.descendant(
        of: find.byType(HistoryScreen),
        matching: find.byType(SecondaryButton),
      ),
    );
  }

  Future<void> openTransaction(AppHarness app, String amount) async {
    await openHistory(app);
    await app.waitFor(find.widgetWithText(TransactionLine, amount));
    await app.tap(find.widgetWithText(TransactionLine, amount));
    await app.waitFor(find.byType(TransactionScreen));
    await app.tester.pumpAndSettle();
  }

  Future<void> openEdit(AppHarness app, String amount) async {
    await openTransaction(app, amount);
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.waitFor(find.byType(TextField));
  }

  Future<void> openDelete(AppHarness app, String amount) async {
    await openTransaction(app, amount);
    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.tester.pumpAndSettle();
  }

  Future<void> enter(AppHarness app, String amount) async {
    await app.tester.enterText(find.byType(TextField), amount);
    await app.tester.pump();
  }

  /// In the field that shows [value]; the time stays.
  Future<void> chooseDay(AppHarness app, String value, int day) async {
    await app.tap(find.text(value));
    await app.waitFor(find.byType(CalendarDatePicker));
    await app.tester.pumpAndSettle();
    // The next month is there too, beside the window.
    await app.tap(find.text('$day').hitTestable());
    await app.tap(find.text('OK'));
    await app.waitFor(find.byType(TimePickerDialog));
    await app.tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await app.tester.pumpAndSettle();
  }

  Map<String, Object?> payload(AppHarness app) =>
      app.server.applied.last['payload']! as Map<String, Object?>;

  testApp('the history of one account by days, the last one first', (
    tester,
    app,
  ) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -2360)
      ..addTransaction(card, -24000, columns: {'kind': 'large'}, at: _before)
      ..addTransaction(
        card,
        260000,
        at: '2026-12-20T09:00:00.000Z',
        on: '2026-12-20',
      )
      ..addTransaction(cash, -999)
      ..addTransaction(card, -555, columns: {'deleted_at': _before})
      ..change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    final order = [
      for (final text in [
        'In the account now',
        'Today',
        '-23.60',
        '-240.00',
        'Dec 20',
        '+2,600.00',
      ])
        top(text),
    ];
    expect(order, [...order]..sort());
    expect(find.text('everyday, 11:00'), findsOneWidget);
    expect(find.text('09:00'), findsOneWidget);
    expect(find.text('to review'), findsOneWidget);
    expect(find.byType(TransactionLine), findsNWidgets(3));
  });

  testApp('what is of a shared ledger says so, also while the module is off', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    const id = '3f2504e0-4f89-41d3-9a0c-0305e82c33ff';
    app.server
      ..addTransaction(
        card,
        -24000,
        columns: {'kind': 'large', 'assignment': const Shared(id).toJson()},
      )
      ..addTransaction(
        card,
        5000,
        columns: {'assignment': const Settlement(id).toJson()},
      )
      ..change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));

    expect(find.textContaining('settlement'), findsOneWidget);
    await app.tap(find.textContaining('shared expense'));
    await app.waitFor(find.byType(TransactionScreen));

    expect(find.textContaining('shared expense'), findsOneWidget);
    // The transaction is of the user, whose module is off.
    await app.waitFor(find.text('Edit'));
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Change what it was'), findsNothing);
    expect(find.text('Cancel assignment'), findsNothing);
    expect(
      find.text(
        'The module “Shared expenses” is off: '
        'turn it on in the settings to change what this was',
      ),
      findsOneWidget,
    );
  });

  testApp('an account without transactions offers the first one', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await openHistory(app, 'Cash');
    expect(find.text('No transactions yet'), findsOneWidget);

    await app.tap(find.text('Add a transaction'));
    await app.waitFor(find.byType(EntryScreen));
    await app.waitFor(find.byType(TextField));
    // Of this account, not of the last transaction.
    expect(find.text('Cash'), findsOneWidget);
    await type(tester, '30');
    await app.tap(find.text('Save'));

    await app.waitFor(find.widgetWithText(TransactionLine, '-30.00'));
    expect(find.byType(HistoryScreen), findsOneWidget);
  });

  testApp('after an app update the history is empty until it is loaded', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await app.goOffline();
    final db = app.session.db;
    await app.act(() async {
      await db
          .update(db.syncState)
          .write(const SyncStateCompanion(rev: Value(0)));
      await db.load();
    });
    await openHistory(app);

    expect(find.text('The transactions are not loaded yet'), findsOneWidget);
    expect(find.text('No transactions yet'), findsNothing);
    expect(find.text('1,000.00'), findsOneWidget);

    app.server.isOnline = true;
    await app.waitFor(find.text('No transactions yet'));
  });

  testApp('the list of accounts opens the history too', (tester, app) async {
    await openFeed(app);
    await app.tap(find.text('More'));
    await app.waitFor(find.text('Accounts'));
    await app.tap(find.text('Accounts'));
    await app.waitFor(find.widgetWithText(AccountLink, 'Pillow'));

    await openHistory(app, 'Pillow');

    expect(find.text('savings'), findsOneWidget);
    expect(find.text('5,000.00'), findsOneWidget);
  });

  testApp('UC-25: only the changed amount is sent, the balance and the history '
      'follow', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await enter(app, '25');
    expect(find.text('was 30.00'), findsOneWidget);
    expect(became('1,000.00', '1,005.00'), findsOneWidget);
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('Amount corrected'));

    expect(payload(app), {
      'transactionId': app.server.transactions.keys.single,
      'amount': {'minor': -2500, 'currency': 'EUR'},
    });
    expect(became('-30.00', '-25.00'), findsOneWidget);
    expect(find.text('Today, 12:30'), findsOneWidget);
    expect(find.byType(EditTransactionScreen), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('1,005.00'));
    expect(find.widgetWithText(TransactionLine, '-25.00'), findsOneWidget);
  });

  testApp('UC-25: another account changes both balances', (tester, app) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');

    await choose(app, 'Card', 'Cash');
    expect(became('1,000.00', '1,030.00'), findsOneWidget);
    expect(became('200.00', '170.00'), findsOneWidget);
    await app.tap(find.text('Save'));
    await app.waitFor(became('Card', 'Cash'));

    expect(payload(app).keys, ['transactionId', 'accountId']);
    expect(payload(app)['accountId'], cash);
  });

  testApp('UC-25: another day keeps the time and the amount', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');

    await chooseDay(app, 'Today, 11:00', 20);

    // From now on the balance of 10:00 has it.
    expect(became('1,000.00', '1,030.00'), findsOneWidget);
    expect(
      find.textContaining('The balance of Card is from today 10:00.'),
      findsOneWidget,
    );
    await app.tap(find.text('Save'));
    await app.waitFor(find.byType(TransactionScreen));

    expect(payload(app).keys, ['transactionId', 'date']);
    expect(payload(app)['date'], '2026-12-20');
  });

  testApp(
    'UC-25: a day of the closed period warns, a time to come is refused',
    (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, -3000)
        ..change();
      await openEdit(app, '-30.00');

      await chooseDay(app, 'Today, 11:00', 10);
      expect(find.text('Period closed'), findsOneWidget);

      await chooseDay(app, 'Dec 10, 11:00', 30);
      expect(find.text('Period closed'), findsNothing);
      expect(
        find.text('Choose the present time or an earlier one.'),
        findsOneWidget,
      );
    },
  );

  testApp('UC-25: a balance that has the transaction already stays, and it says '
      'why', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000, at: _before)
      ..change();
    const why =
        'The balance of Card is from today 10:00. '
        'Transactions before that time are in it already and do not change it.';

    await openEdit(app, '-30.00');
    await enter(app, '25');
    expect(find.text('Card stays 1,000.00'), findsOneWidget);
    expect(find.text(why), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Delete'));

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    expect(find.text('Card stays 1,000.00'), findsOneWidget);
    expect(find.text(why), findsOneWidget);
  });

  testApp('UC-25: deleted only after the question, once', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..addTransaction(card, -500)
      ..change();
    await openDelete(app, '-30.00');
    expect(find.text('Delete the transaction?'), findsOneWidget);
    expect(became('1,000.00', '1,030.00'), findsOneWidget);

    await app.tap(find.text('Keep'));
    await app.waitFor(find.text('Edit'));
    expect(app.server.applied, isEmpty);

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await tester.pumpAndSettle();
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _command) await answer.future;
    };
    await tester.runAsync(() async {
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
    });
    await tester.pump();
    expect(find.text('Deleting'), findsOneWidget);
    answer.complete();
    await app.waitFor(find.byType(HistoryScreen));
    await tester.pumpAndSettle();

    expect(app.server.applied, hasLength(1));
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('1,030.00'), findsOneWidget);
    expect(find.byType(TransactionLine), findsOneWidget);
  });

  testApp('AC-69: without a connection nothing is corrected or deleted', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));
    await app.goOffline();
    await tester.pumpAndSettle();
    // It can still be read.
    await app.tap(find.byType(TransactionLine));
    await app.waitFor(find.text('Edit'));

    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(TextField));
    await enter(app, '25');
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('Server connection needed'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Delete'));
    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await tester.pumpAndSettle();
    await app.tap(find.byType(FilledButton));
    await app.waitFor(find.text('Server connection needed'));

    expect(app.server.requests, isNot(contains(_command)));
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
  });

  testApp('an unsent record is not in the history yet, and it says so', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await app.goOffline();
    await openEntry(app);
    await type(tester, '7');
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('Provisional'));
    await openHistory(app);

    expect(find.text('Not everything is sent yet'), findsOneWidget);
    expect(find.text('-7.00'), findsNothing);

    app.server.isOnline = true;
    await app.waitFor(find.text('-7.00'));
    expect(find.text('Not everything is sent yet'), findsNothing);
  });

  testApp(
    'UC-25: a lost answer locks the fields, the same command goes again',
    (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, -3000)
        ..change();
      await openEdit(app, '-30.00');
      final ids = <String>[];
      app.server
        ..onCommand = ids.add
        ..losesAnswerTo = _command;

      await enter(app, '25');
      await app.tap(find.text('Save'));
      await app.waitFor(find.textContaining('may have been saved already'));
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      await app.tap(find.text('Try again'));
      await app.waitFor(find.byType(TransactionScreen));

      expect({...ids}, hasLength(1));
      expect(app.server.applied, hasLength(1));
    },
  );

  testApp('UC-25: a lost answer to another account: the same command goes again, also '
      'when the transaction is there already', (tester, app) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(card, -3000);
    app.server.change();
    await openEdit(app, '-30.00');
    final ids = <String>[];
    app.server
      ..onCommand = ids.add
      ..losesAnswerTo = _command;

    await choose(app, 'Card', 'Cash');
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('may have been saved already'));
    app.server.change();
    await app.settle();
    expect(app.server.transactions[id]!['account_id'], cash);
    expect(find.text('Nothing has changed yet.'), findsNothing);

    await app.tap(find.text('Try again'));
    await app.waitFor(find.byType(TransactionScreen));
    expect({...ids}, hasLength(1));
    expect(ids, hasLength(2));
  });

  testApp('UC-25: another device has deleted it: the edit is not saved, the '
      'deletion is done', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');
    app.server.commandRefusal = ('notFound', const {});
    await enter(app, '25');
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('Not saved'));

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Delete'));
    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await tester.pumpAndSettle();
    await app.tap(find.byType(FilledButton));
    await app.waitFor(find.byType(HistoryScreen));
  });

  testApp('UC-25: a transaction that goes while it is open says so', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(card, -3000);
    app.server.change();
    await openTransaction(app, '-30.00');

    app.server.transactions[id]!['deleted_at'] = _before;
    app.server.change();

    await app.waitFor(find.text('This transaction is not here any more'));
    expect(find.text('Edit'), findsNothing);
  });

  for (final (name, columns, title, why, canBeDeleted) in [
    (
      'a discrepancy',
      {'kind': 'discrepancy', 'remaining': -3000},
      'It cannot be edited',
      'It is the difference between a balance and what the app has counted: '
          'its amount and day are those of the balance.',
      true,
    ),
    (
      'a hold',
      {'status': 'hold'},
      'It cannot be edited',
      'The bank has not posted it yet, so its amount and day can still change. '
          'If the bank has cancelled it, delete it.',
      true,
    ),
    (
      'a payout',
      {
        'kind': 'large',
        'assignment': {'type': 'payout', 'payoutId': _other},
      },
      'It cannot be edited or deleted',
      'It is a payout: the plan is counted from it.',
      false,
    ),
  ]) {
    testApp('UC-25: $name cannot be edited, and it says why', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, -3000, columns: columns)
        ..change();
      await openTransaction(app, '-30.00');

      expect(find.text(title), findsOneWidget);
      expect(find.text(why), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), canBeDeleted ? findsOneWidget : findsNothing);
    });
  }

  for (final (name, columns) in [
    ('a notification', {'source': 'notification', 'merchant': 'Bakery'}),
    (
      'a line of a statement',
      {'source': 'statement', 'occurred_at': null, 'merchant': 'Bakery'},
    ),
    (
      'a paid payment',
      {
        'kind': 'large',
        'assignment': {
          'type': 'paymentPaid',
          'itemId': _other,
          'occurrence': '2026-12-20',
        },
      },
    ),
    (
      'a side of a transfer of the bank',
      {'transfer_id': _other, 'source': 'notification'},
    ),
    (
      'something for people',
      {
        'kind': 'large',
        'assignment': {'type': 'peopleUnexpected'},
      },
    ),
  ]) {
    testApp('UC-25: $name can be edited and deleted', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, -3000, columns: columns)
        ..change();
      await openTransaction(app, '-30.00');

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.textContaining('It cannot be edited'), findsNothing);
    });
  }

  group('AC-180: a transfer', () {
    const columns = {'transfer_id': _other};
    const apart =
        'If they were two different transactions, add each of them again with '
        'the same amount and date: they will stay separate.';

    /// 30 from the card to the cash; returns the ids of the sides.
    Future<(String, String)> addTransfer(
      AppHarness app, {
      Map<String, Object?> credit = const {},
    }) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      final server = app.server;
      final ids = (
        server.addTransaction(card, -3000, columns: columns),
        server.addTransaction(cash, 3000, columns: {...columns, ...credit}),
      );
      server.change();

      return ids;
    }

    testApp('is deleted with both sides, and says so', (tester, app) async {
      final (debit, credit) = await addTransfer(
        app,
        credit: {
          'occurred_on': '2026-12-23',
          'occurred_at': '2026-12-24T10:00:00.000Z',
        },
      );
      await openTransaction(app, '-30.00');

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Transfer to Cash'), findsOneWidget);
      expect(find.text('Other side'), findsOneWidget);
      expect(route('Card', 'Cash', 'Dec 23'), findsOneWidget);
      expect(
        tester.getSemantics(route('Card', 'Cash', 'Dec 23')).label,
        contains('from Card to Cash, Dec 23'),
      );

      await app.tap(find.text('Delete'));
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await tester.pumpAndSettle();

      expect(find.text('Delete the transfer?'), findsOneWidget);
      expect(find.text('Transfer to Cash'), findsOneWidget);
      expect(find.text('Transfer from Card'), findsOneWidget);
      expect(find.text('Expense'), findsNothing);
      expect(find.text('Income'), findsNothing);
      expect(find.textContaining('The transfer was changed'), findsNothing);
      expect(find.textContaining('Card\n'), findsOneWidget);
      expect(find.textContaining('Cash\n'), findsOneWidget);
      expect(became('1,000.00', '1,030.00'), findsOneWidget);
      expect(became('200.00', '170.00'), findsOneWidget);
      expect(
        find.text('Both records will be deleted, they cannot be brought back.'),
        findsOneWidget,
      );
      expect(find.text(apart), findsOneWidget);
      expect(find.textContaining('goal or the cushion'), findsNothing);

      await app.tap(find.byType(FilledButton));
      await app.waitFor(find.byType(HistoryScreen));
      await tester.pumpAndSettle();

      expect(payload(app), {'transactionId': debit, 'otherSideId': credit});
      expect(find.byType(TransactionLine), findsNothing);
      expect(find.text('1,030.00'), findsOneWidget);
    });

    for (final (name, from, fits) in [
      ('any account', false, true),
      ('its account', true, true),
      ('another amount', false, false),
    ]) {
      testApp('that a rule for $name joins again says so: $fits', (
        tester,
        app,
      ) async {
        final (debit, credit) = await addTransfer(app);
        String accountOf(String id) =>
            app.server.transactions[id]!['account_id']! as String;
        app.server
          ..editFeed = ((feed) => withSavings(feed, [
            savingsOf(_other, accountOf(credit), isCushion: true),
          ]))
          ..addRule(
            accountOf(credit),
            fits ? 3000 : 3100,
            SavingsTarget.cushion,
            fromId: from ? accountOf(debit) : null,
          )
          ..change();
        await openDelete(app, '-30.00');
        final note = find.text(
          'When you add them again, leave the expense as "Everyday". '
          'Otherwise the rule joins them again.',
        );

        if (!fits) {
          await app.settle();
          expect(note, findsNothing);
          return;
        }

        await app.waitFor(note);

        await app.tap(find.text('Open the rules'));
        await app.waitFor(find.byType(RulesScreen));
      });
    }

    for (final (name, edit) in [
      (
        'that does nothing',
        (AppHarness app, String debit, String credit) {
          app.server.addRule(
            app.server.transactions[credit]!['account_id']! as String,
            3000,
            const SavingsTarget.goal('00000000-0000-4000-a000-000000000099'),
          );
        },
      ),
      (
        'of another currency',
        (AppHarness app, String debit, String credit) {
          app.server.turnOnSecond();
          for (final id in [debit, credit]) {
            app.server.accounts[app
                    .server
                    .transactions[id]!['account_id']]!['currency_role'] =
                'second';
          }
          app.server.addRule(
            app.server.transactions[credit]!['account_id']! as String,
            3000,
            SavingsTarget.cushion,
          );
        },
      ),
    ]) {
      testApp('that a rule $name joins again is not said', (tester, app) async {
        final (debit, credit) = await addTransfer(app);
        final server = app.server;
        final account = server.transactions[credit]!['account_id']! as String;
        server.editFeed = (feed) =>
            withSavings(feed, [savingsOf(_other, account, isCushion: true)]);
        edit(app, debit, credit);
        server.change();
        await openDelete(app, '-30.00');
        await app.settle();

        expect(find.text('Open the rules'), findsNothing);
      });
    }

    testApp('with one side is deleted alone', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final id = app.server.addTransaction(card, -3000, columns: columns);
      app.server.change();
      await openTransaction(app, '-30.00');
      expect(find.text('Transfer'), findsOneWidget);
      expect(find.text('Other side'), findsNothing);
      await app.tap(find.text('Delete'));
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await tester.pumpAndSettle();

      expect(find.text('Delete the transfer?'), findsOneWidget);
      expect(find.text('It cannot be brought back.'), findsOneWidget);
      expect(find.text(apart), findsNothing);
      await app.tap(find.byType(FilledButton));
      await app.waitFor(find.byType(HistoryScreen));

      expect(payload(app), {'transactionId': id});
    });

    for (final (name, assignment, isShown) in [
      ('a goal', const FromGoal(_other), true),
      ('the cushion', const FromCushion('x'), true),
      ('nothing else', const OwnTransfer(), false),
    ]) {
      testApp('of $name says whether that changes', (tester, app) async {
        final (debit, _) = await addTransfer(app);
        app.server
          ..correct(debit, 'assignment', null, assignment.toJson())
          ..change();
        await openDelete(app, '-30.00');

        expect(
          find.text(
            'What has been saved in the goal or the cushion it was for will '
            'change too.',
          ),
          isShown ? findsOneWidget : findsNothing,
        );
      });
    }

    testApp('whose balances have it already says so once', (tester, app) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      for (final (account, minor) in [(card, -3000), (cash, 3000)]) {
        app.server.addTransaction(
          account,
          minor,
          at: _before,
          columns: columns,
        );
      }
      app.server.change();
      await openDelete(app, '-30.00');

      expect(find.text('Card stays 1,000.00'), findsOneWidget);
      expect(find.text('Cash stays 200.00'), findsOneWidget);
      expect(
        find.text(
          'The balance of Card is from today 10:00, that of Cash from today '
          '10:00. Transactions before that time are in them already and do not '
          'change them.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('in it already'), findsNothing);
    });

    testApp('that this device does not know yet: the refusal says so, then the '
        'other side comes', (tester, app) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      final server = app.server;
      final debit = server.addTransaction(card, -3000);
      server
        ..commandRefusal = ('invalidPayload', {'field': 'payload.otherSideId'})
        ..change();
      await openDelete(app, '-30.00');
      await app.tap(find.byType(FilledButton));

      const changed = 'The transfer was changed on another device';
      await app.waitFor(find.text(changed));
      expect(find.textContaining('did not accept'), findsNothing);
      expect(app.canSubmit, isTrue);

      final credit = server.addTransaction(cash, 3000);
      server
        ..join(debit, credit)
        ..commandRefusal = null
        ..change();
      await app.waitFor(find.text('Delete the transfer?'));
      await tester.pumpAndSettle();
      expect(find.text(changed), findsOneWidget);
      expect(find.text('Transfer from Card'), findsOneWidget);
      await app.tap(find.byType(FilledButton));
      await app.waitFor(find.byType(HistoryScreen));

      expect(payload(app), {'transactionId': debit, 'otherSideId': credit});
    });

    testApp('is not deleted without a connection', (tester, app) async {
      await addTransfer(app);
      await openTransaction(app, '-30.00');
      await app.goOffline();
      await tester.pumpAndSettle();
      await app.tap(find.text('Delete'));
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await tester.pumpAndSettle();
      await app.tap(find.byType(FilledButton));
      await app.waitFor(find.text('Server connection needed'));

      expect(app.server.requests, isNot(contains(_command)));
    });

    testApp('whose money is not there any more stays, and it says why', (
      tester,
      app,
    ) async {
      await addTransfer(app);
      final euros = currencies['EUR']!;
      final [goal, old] = [
        for (final name in ['Trip', 'Bike'])
          app.server.addPlanVersion(
            Goal(
              name: name,
              accountId: _other,
              kind: GoalKind.asap,
              target: Money(100000, euros),
              contribution: Money(1000, euros),
            ),
          ),
      ];
      app.server.editFeed = (feed) => FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: feed.current,
        canSpend: feed.canSpend,
        savings: [
          SavingsView(
            itemId: goal,
            target: SavingsTarget.goal(goal),
            accountId: _other,
            accumulated: Money(0, euros),
            size: Money(100000, euros),
            contribution: Money(1000, euros),
            deposited: Money(0, euros),
            left: Money(1000, euros),
            status: SavingsStatus.building,
          ),
        ],
      );
      app.server
        ..commandRefusal = (
          'savingsUsed',
          {
            'list': [goal, old],
          },
        )
        ..change();
      await openDelete(app, '-30.00');
      await app.tap(find.byType(FilledButton));

      await app.waitFor(find.text('These savings cannot be changed any more'));
      expect(
        find.text(
          'Trip: the money has been spent already. First cancel that '
          'spending: it is in the history of the savings pot.\n'
          'Bike: not in the plan any more, so its money cannot be changed. This '
          'transaction stays as it is.',
        ),
        findsOneWidget,
      );
      expect(app.canSubmit, isFalse);
    });

    testApp('that was joined after the question shows its other side', (
      tester,
      app,
    ) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      final server = app.server;
      final debit = server.addTransaction(card, -3000);
      server.change();
      await openDelete(app, '-30.00');
      expect(find.text('Delete the transaction?'), findsOneWidget);

      final credit = server.addTransaction(cash, 3000, columns: columns);
      server.transactions[debit]!['transfer_id'] = _other;
      server.change();
      await app.waitFor(find.text('Delete the transfer?'));
      await tester.pumpAndSettle();
      expect(
        find.text('The transfer was changed on another device'),
        findsOneWidget,
      );
      await app.tap(find.byType(FilledButton));
      await app.waitFor(find.byType(HistoryScreen));

      expect(payload(app), {'transactionId': debit, 'otherSideId': credit});
    });
  });

  testApp('UC-25: other income can be edited and deleted', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(
        card,
        30000,
        columns: {
          'kind': 'large',
          'assignment': {'type': 'otherIncome'},
        },
      )
      ..change();
    await openTransaction(app, '+300.00');

    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('It cannot be edited or deleted'), findsNothing);
  });

  for (final (minor, amount, hint) in [
    (-3000, '-30.00', 'An expense instead of an income?'),
    (3000, '+30.00', 'An income instead of an expense?'),
  ]) {
    testApp('UC-25: how to make another kind of $amount', (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, minor)
        ..change();
      await openEdit(app, amount);

      expect(
        find.text('$hint Delete the record and enter it again.'),
        findsOneWidget,
      );
    });
  }

  testApp('UC-25: "Done" closes the keyboard and saves nothing', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');
    await enter(app, '25');
    expect(tester.testTextInput.isVisible, isTrue);

    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isFalse);
    expect(app.server.requests, isNot(contains(_command)));
    expect(became('1,000.00', '1,005.00'), findsOneWidget);
    await app.tap(find.text('Save'));
    await app.waitFor(became('-30.00', '-25.00'));
  });

  testApp('UC-25: a transaction that goes while it is edited says so', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(card, -3000);
    app.server.change();
    await openEdit(app, '-30.00');
    await enter(app, '25');

    app.server.transactions[id]!['deleted_at'] = _before;
    app.server.change();

    await app.waitFor(find.text('This transaction is not here any more'));
    expect(find.byType(EditTransactionScreen), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testApp('UC-25: an archived account of the transaction stays, and only the '
      'amount is sent', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');

    await archive(app, card);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    await enter(app, '25');
    await app.tap(find.text('Save'));
    await app.waitFor(became('-30.00', '-25.00'));

    expect(payload(app).keys, ['transactionId', 'amount']);
  });

  testApp(
    'UC-25: another device has moved it: its account now is shown, and the '
    'old one can be chosen again',
    (tester, app) async {
      final (:card, :cash, savings: _) = await openFeed(app);
      final id = app.server.addTransaction(card, -3000);
      app.server.change();
      await openEdit(app, '-30.00');

      app.server.transactions[id]!['account_id'] = cash;
      app.server.change();
      await app.waitFor(find.text('Cash'));
      expect(find.text('Card'), findsNothing);
      expect(find.text('Nothing has changed yet.'), findsOneWidget);

      await choose(app, 'Cash', 'Pillow');
      // The second one is in what will change.
      await app.tap(find.text('Pillow').first);
      await app.waitFor(find.text('Search'));
      await app.tap(find.text('Card').last);
      await app.tester.pumpAndSettle();
      await app.tap(find.text('Save'));
      await app.waitFor(find.byType(TransactionScreen));

      expect(payload(app), {'transactionId': id, 'accountId': card});
    },
  );

  testApp('UC-25: a chosen account that is archived is not replaced silently', (
    tester,
    app,
  ) async {
    final (:card, :cash, :savings) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');
    await choose(app, 'Card', 'Cash');

    await archive(app, cash);
    await app.waitFor(find.text('This account was deleted or archived.'));
    expect(find.text('Cash'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await choose(app, 'Cash', 'Pillow');
    await app.tap(find.text('Save'));
    await app.waitFor(became('Card', 'Pillow'));

    expect(payload(app)['accountId'], savings);
  });

  testApp(
    'UC-25: what will change is counted from the transaction as it is now',
    (tester, app) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      final id = app.server.addTransaction(card, -3000);
      app.server.change();
      await openEdit(app, '-30.00');
      await choose(app, 'Card', 'Cash');

      // Another device has made it 20.
      Future<void> makeIt20() async {
        app.server.transactions[id]!['amount'] = -2000;
        app.server.balances[card] = 101000;
        app.server.change();
      }

      await makeIt20();
      await app.waitFor(became('1,010.00', '1,030.00'));
      expect(became('200.00', '180.00'), findsOneWidget);
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('Delete'));

      app.server.transactions[id]!['amount'] = -3000;
      app.server.balances[card] = 100000;
      app.server.change();
      await app.waitFor(find.text('-30.00'));
      await app.tap(find.text('Delete'));
      await app.waitFor(became('1,000.00', '1,030.00'));
      await makeIt20();
      await app.waitFor(became('1,010.00', '1,030.00'));
      expect(find.text('-20.00'), findsOneWidget);
    },
  );

  testApp('UC-25: another time of the same day is sent without the day', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openEdit(app, '-30.00');
    // The clock is typed there.
    tester.view.physicalSize = const Size(320, 2400);
    await tester.pumpAndSettle();
    await app.tap(find.text('Today, 11:00'));
    await tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await app.waitFor(find.byType(TimePickerDialog));
    await tester.pumpAndSettle();
    await tester.enterText(
      find
          .descendant(
            of: find.byType(TimePickerDialog),
            matching: find.byType(TextField),
          )
          .first,
      '12',
    );
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Save'));
    await app.waitFor(find.byType(TransactionScreen));

    expect(payload(app).keys, ['transactionId', 'time']);
    expect(payload(app)['time'], '12:00');
  });

  testApp('UC-25: a transaction of a closed period warns at once', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(
        card,
        -3000,
        at: '2026-12-10T10:00:00.000Z',
        on: '2026-12-10',
      )
      ..change();
    await openEdit(app, '-30.00');

    expect(find.text('Period closed'), findsOneWidget);
    // It leaves the closed one, that changes too.
    await chooseDay(app, 'Dec 10, 11:00', 20);
    expect(find.text('Period closed'), findsOneWidget);
  });

  testApp('a wide window has two columns, a low one scrolls', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    for (var i = 0; i < 40; i++) {
      final day = '2026-11-${'${i % 28 + 1}'.padLeft(2, '0')}';
      app.server.addTransaction(
        card,
        -100 - i,
        at: '${day}T09:00:00Z',
        on: day,
      );
    }
    app.server.change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byType(TransactionLine).first).dx,
      greaterThan(tester.getRect(find.text('In the account now')).right),
    );

    // The keyboard brings a line that was not there.
    expect(find.text('Nov 1'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Nov 1'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Nov 1'), findsOneWidget);
  });

  testApp('in a wide window the columns are read one after another', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    final (:card, cash: _, savings: _) = await openFeed(app);
    for (var i = 0; i < 6; i++) {
      app.server.addTransaction(card, -100 - i);
    }
    app.server.change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));
    tester.view.physicalSize = const Size(1280, 720);
    await tester.pumpAndSettle();
    final edge = tester.getTopLeft(find.text('Today')).dx - 20;

    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (node.getSemanticsData().label.isNotEmpty) _leftOf(node) >= edge,
    ];
    expect(read, containsAll([true, false]));
    expect(read, [...read.where((it) => !it), ...read.where((it) => it)]);

    final reached = <bool>[];
    for (var i = 0; i < 9; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      reached.add(FocusManager.instance.primaryFocus!.rect.left >= edge);
    }
    // "Back" and both buttons, then the transactions.
    expect(reached, [false, false, false, for (var i = 0; i < 6; i++) true]);
    semantics.dispose();
  });

  testApp('the keyboard corrects an amount', (tester, app) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    app.server
      ..addTransaction(card, -3000)
      ..change();
    await openHistory(app);
    await app.waitFor(find.byType(TransactionLine));

    Future<void> press(Finder label) async {
      for (var i = 0; i < 20; i++) {
        if (Focus.of(tester.element(label)).hasPrimaryFocus) break;

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));
    }

    await press(find.text('-30.00'));
    await app.waitFor(find.text('Edit'));
    await tester.pumpAndSettle();
    await press(find.text('Edit'));
    await app.waitFor(find.byType(TextField));
    await tester.pumpAndSettle();
    await enter(app, '25');
    await press(find.text('Save'));

    await app.waitFor(became('-30.00', '-25.00'));
    expect(
      find.bySemanticsLabel(RegExp('was -30.00, now -25.00')),
      findsOneWidget,
    );
  });
}
