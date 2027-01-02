import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/local/debt.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debt_form_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/debts/delete_debt_screen.dart';
import 'package:vektor_app/src/ui/debts/people_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import 'debts_support.dart';

void main() {
  testApp('who owes whom is said in words, with the day', (tester, app) async {
    final robin = app.server.addPerson('Robin');
    final kim = app.server.addPerson('Kim');
    final ash = app.server.addPerson('Ash');
    app.server
      ..addPerson('Noa')
      ..addDebt(robin, DebtKind.lent, 20000, expected: '2027-01-20')
      ..addDebt(kim, DebtKind.borrowed, 12000, expected: '2027-02-05')
      ..addDebt(ash, DebtKind.borrowed, 5000, expected: '2026-12-01');
    await app.openDebts();

    expect(find.text('Owed to you'), findsOneWidget);
    expect(find.text('You owe'), findsOneWidget);
    for (final (text, value) in [
      ('expected by Jan 20, 2027', '200.00'),
      ('to give back by Feb 5, 2027', '120.00'),
      ('overdue since Dec 1', '50.00'),
    ]) {
      expect(find.text(text), findsOneWidget);
      // No sign: the title of the card says the direction.
      expect(find.text(value), findsOneWidget);
    }
    expect(find.text('No records yet'), findsOneWidget);
    expect(find.text('Closed'), findsNothing);
    expect(find.text('Archived'), findsNothing);
  });

  testApp('of several loans the first one that is due is named', (
    tester,
    app,
  ) async {
    final robin = app.server.addPerson('Robin');
    app.server
      ..addDebt(robin, DebtKind.lent, 20000, expected: '2027-01-20')
      ..addDebt(robin, DebtKind.lent, 10000, expected: '2027-01-05')
      ..addDebt(robin, DebtKind.returnedToMe, 4000);
    await app.openDebts();

    expect(find.text('260.00'), findsOneWidget);
    expect(find.text('60.00 expected by Jan 5, 2027'), findsOneWidget);
  });

  testApp('S-21e: without people one press begins, and leads to the record', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    await app.openDebts();
    expect(find.text('No debts yet'), findsOneWidget);
    expect(find.text('Record a debt'), findsNothing);

    await app.tap(find.text('Add a counterparty'));
    await app.waitFor(find.text('Who is it?'));
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter a name.'), findsOneWidget);
    await tester.enterText(app.field('Name or nickname'), ' Robin ');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();

    expect(app.lastPayload, {'name': 'Robin'});
    expect(find.text('New record'), findsOneWidget);
    expect(find.text('Robin'), findsOneWidget);
    // It is known who.
    expect(find.text('Someone new'), findsNothing);
  });

  testApp('closed and archived people are counted and have lists', (
    tester,
    app,
  ) async {
    final robin = app.server.addPerson('Robin');
    final kim = app.server.addPerson('Kim');
    final ash = app.server.addPerson('Ash', isArchived: true);
    app.server
      ..addDebt(robin, DebtKind.lent, 20000, date: '2026-12-01')
      ..addDebt(robin, DebtKind.returnedToMe, 20000, date: '2026-12-20')
      ..addDebt(kim, DebtKind.borrowed, 3000, date: '2026-12-02')
      ..addDebt(kim, DebtKind.returnedByMe, 3000, date: '2026-12-21')
      ..addDebt(ash, DebtKind.borrowed, 5000);
    await app.openDebts();

    expect(find.text('You owe'), findsNothing);
    expect(find.text('2 people'), findsOneWidget);
    expect(find.text('1 person'), findsOneWidget);

    await app.tap(find.text('Closed'));
    await app.waitFor(find.byType(PeopleScreen));
    expect(find.text('Closed on Dec 20'), findsOneWidget);
    expect(find.text('Closed on Dec 21'), findsOneWidget);
    expect(find.text('Ash'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Archived'));
    await app.waitFor(find.text('Archived people'));
    expect(find.text('You owe: 50.00\nArchived on Dec 24'), findsOneWidget);
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The person is back'));

    expect(app.lastPayload, {'kind': 'counterparty', 'id': ash});
    expect(find.text('The archive is empty'), findsOneWidget);
    expectFirstCardUnderTitle(tester);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('You owe'));
    expect(find.text('Ash'), findsOneWidget);
  });

  testApp('without a connection the list stays, and the archive asks for it', (
    tester,
    app,
  ) async {
    final robin = app.server.addPerson('Robin');
    app.server
      ..addPerson('Ash', isArchived: true)
      ..addDebt(robin, DebtKind.lent, 20000);
    await app.openDebts();
    await app.goOffline();
    await app.settle();

    expect(find.text('200.00'), findsOneWidget);
    expect(find.text('without a date'), findsOneWidget);
    expect(find.text('offline'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
    await app.tap(find.text('Archived'));
    await app.waitFor(find.text('Server connection needed'));
  });

  testApp('without a connection nobody is added', (tester, app) async {
    await app.openDebts();
    expect(app.canSubmit, isTrue);
    await app.goOffline();
    await app.settle();

    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
  });

  testApp(
    'until the people and the records are read, nothing is called empty',
    (tester, app) async {
      final card = app.server.addAccount('Card', minor: 80000);
      final robin = app.server.addPerson('Robin');
      final transaction = app.server.addTransaction(card, -24000);
      final id = app.server.addDebt(
        robin,
        DebtKind.lent,
        24000,
        transactionId: transaction,
      );
      await app.openDebts();
      final DebtsScreen(:data, :currency, :timeZone) = tester.widget(
        find.byType(DebtsScreen),
      );
      final record = DebtRecord(
        id: id,
        counterpartyId: robin,
        kind: DebtKind.lent,
        minor: 24000,
        date: LocalDate(2026, 12, 10),
        expectedDate: null,
        transactionId: transaction,
      );

      for (final (screen, content) in [
        (
          DebtsScreen(data: data, currency: currency, timeZone: timeZone),
          find.text('Robin'),
        ),
        (
          CounterpartyScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            id: robin,
          ),
          find.text('Owes you'),
        ),
        (
          DebtFormScreen(data: data, currency: currency, timeZone: timeZone),
          find.text('Robin'),
        ),
        (
          DeleteDebtScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            record: record,
          ),
          became('240.00', '0.00'),
        ),
        (
          TransactionScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            id: transaction,
          ),
          find.text('You lent: Robin'),
        ),
      ]) {
        await tester.pumpWidget(
          VektorApp(key: UniqueKey(), locale: null, home: screen),
        );
        expect(
          find.text('Loading your data'),
          findsOneWidget,
          reason: '$screen',
        );
        expect(find.byType(FilledButton), findsNothing, reason: '$screen');
        expect(content, findsNothing, reason: '$screen');

        await app.waitFor(content);
        expect(find.text('Loading your data'), findsNothing, reason: '$screen');
      }
    },
  );

  testApp('without numbers from the server nobody is said to owe nothing', (
    tester,
    app,
  ) async {
    final robin = app.server.addPerson('Robin');
    app.server
      ..hasFeed = false
      ..addDebt(robin, DebtKind.lent, 20000);
    await app.openDebts();

    expect(find.text('Robin'), findsOneWidget);
    expect(find.text('Closed'), findsNothing);
    await app.tap(find.text('Robin'));
    await app.settle();
    expect(find.text('Settled'), findsNothing);
    expect(find.textContaining('Closed on'), findsNothing);
    expect(find.text('You lent'), findsOneWidget);
  });
}
