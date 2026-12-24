import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import 'history_support.dart';

const _command = 'POST /v1/commands';

/// The balances of the feed are of 10:00, the clock shows 13:00.
const _before = '2026-12-24T08:00:00.000Z';

void main() {
  Future<void> openHistory(AppHarness app, [String name = 'Card']) async {
    await app.tap(find.text(name).last);
    await app.waitFor(find.byType(HistoryScreen));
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

  for (final (name, columns, why) in [
    (
      'a discrepancy',
      {'kind': 'discrepancy', 'remaining': -3000},
      'It is the difference between a balance and what the app had counted.',
    ),
    (
      'a notification',
      {'source': 'notification', 'merchant': 'Bakery'},
      'That is only for what was entered by hand.',
    ),
  ]) {
    testApp('UC-25: $name can be read only, and it says why', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server
        ..addTransaction(card, -3000, columns: columns)
        ..change();
      await openTransaction(app, '-30.00');

      expect(find.text(why), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Delete'), findsNothing);
    });
  }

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
    await tester.testTextInput.receiveAction(TextInputAction.done);

    await app.waitFor(became('-30.00', '-25.00'));
    expect(
      find.bySemanticsLabel(RegExp('was -30.00, now -25.00')),
      findsOneWidget,
    );
  });
}
