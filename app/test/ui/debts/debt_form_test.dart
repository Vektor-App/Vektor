import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/debts/debt_form_screen.dart';
import 'package:vektor_app/src/ui/debts/delete_debt_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import 'debts_support.dart';

void main() {
  late String card;
  late String robin;

  Future<void> openRecord(AppHarness app) async {
    await app.tap(find.text('Record a debt'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
  }

  Future<void> type(AppHarness app, String label, String amount) async {
    await app.tester.enterText(app.field(label), amount);
    await app.tester.pump();
  }

  testApp('S-21b: more than the debt is warned about before it is recorded', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.lent, 20000);
    await app.openPerson('Robin');
    await app.tap(find.text('Record a repayment'));
    await app.waitFor(find.byType(DebtFormScreen));
    await type(app, 'Gave back to you', '250');

    expect(
      find.text(
        'The difference of 50.00 will become a debt in the opposite direction',
      ),
      findsOneWidget,
    );
    expect(find.text('After this you owe Robin 50.00.'), findsOneWidget);
    expect(app.server.applied, isEmpty);
    // It is not only closed: 200.00 exactly has no warning.
    await type(app, 'Gave back to you', '200');
    expect(find.textContaining('opposite direction'), findsNothing);
    expect(find.text('Record'), findsOneWidget);

    await type(app, 'Gave back to you', '250');
    await app.tap(find.text('Record 250.00'));
    await app.waitFor(find.text('You owe'));
    expect(find.text('50.00'), findsOneWidget);
  });

  testApp('my overpayment makes the other person owe me', (tester, app) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.borrowed, 20000);
    await app.openPerson('Robin');
    await app.tap(find.text('Record a repayment'));
    await app.waitFor(find.byType(DebtFormScreen));
    await type(app, 'You gave back', '230');

    expect(find.text('After this Robin owes you 30.00.'), findsOneWidget);
  });

  testApp('a loan with a new person, without an account and with a day', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openDebts();
    await openRecord(app);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await type(app, 'Amount', '120.50');
    expect(find.text('Choose who.'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Someone new'));
    await app.waitFor(find.text('Who is it?'));
    await tester.enterText(app.field('Name or nickname'), 'Kim');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    final kim = app.server.counterparties.keys.last;
    // What was typed stays, and the new person is chosen.
    expect(app.canSubmit, isTrue);

    await app.tap(find.text('You borrowed'));
    await app.tap(find.text('Card'));
    await app.tap(find.text('No account'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(app.lastPayload, {
      'counterpartyId': kim,
      'kind': 'borrowed',
      'amount': {'minor': 12050, 'currency': 'EUR'},
      'date': '2026-12-24',
    });
    expect(app.server.balances[card], 80000);
    expect(
      [for (final command in app.server.applied) command['type']],
      ['saveCounterparty', 'recordDebt'],
    );
  });

  for (final (kind, chosen, balance) in [
    (DebtKind.borrowed, 'You borrowed', '230.00'),
    (DebtKind.lent, 'You lent', '230.00'),
  ]) {
    testApp('more with somebody is ${kind.name} again, not the other way', (
      tester,
      app,
    ) async {
      app.server.addAccount('Card', minor: 80000);
      app.server.addDebt(app.server.addPerson('Robin'), kind, 20000);
      await app.openPerson('Robin');
      await app.tap(find.text('Lend or borrow more'));
      await app.waitFor(find.byType(DebtFormScreen));
      await app.settle();
      await type(app, 'Amount', '30');

      expect(became('200.00', balance), findsOneWidget);
      await app.submit();
      await app.waitFor(find.text('Recorded'));
      expect(app.lastPayload, containsPair('kind', kind.name));
      expect(find.text(chosen), findsNWidgets(2));
    });
  }

  testApp('what is chosen stays when somebody is chosen in the list', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    app.server
      ..addPerson('Robin')
      ..addDebt(app.server.addPerson('Kim'), DebtKind.borrowed, 12000);
    await app.openDebts();
    await openRecord(app);
    await type(app, 'Amount', '30');
    expect(find.text('From the account'), findsOneWidget);
    await app.tap(find.text('Kim'));

    expect(find.text('From the account'), findsOneWidget);
    expect(became('120.00', '90.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastPayload, containsPair('kind', 'lent'));
  });

  testApp('S-21b: the warning is between the fields and the button', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    app.server.addDebt(app.server.addPerson('Robin'), DebtKind.lent, 20000);
    await app.openPerson('Robin');
    await app.tap(find.text('Record a repayment'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    await type(app, 'Gave back to you', '250');
    double topOf(Finder finder) => tester.getTopLeft(finder).dy;
    final warning = topOf(find.textContaining('opposite direction'));

    expect(warning, greaterThan(topOf(find.text('Card'))));
    expect(warning, lessThan(topOf(find.text('Record 250.00'))));
  });

  testApp('a person archived meanwhile comes back from the form', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.lent, 20000);
    await app.openPerson('Robin');
    await app.tap(find.text('Record a repayment'));
    await app.waitFor(find.byType(DebtFormScreen));
    await type(app, 'Gave back to you', '50');
    app.server.archivePerson(robin);
    await app.waitFor(find.text('Robin is in the archive now'));
    expect(find.text('Robin owes you 200.00'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose who.'), findsNothing);

    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The person is back'));
    await app.waitUntil(() => app.canSubmit);
    expect(app.lastPayload, {'kind': 'counterparty', 'id': robin});
    // What was typed is still there.
    expect(became('200.00', '150.00'), findsOneWidget);
  });

  testApp('a person deleted meanwhile leaves nothing to record', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openPerson('Robin');
    await app.tap(find.text('Record a debt'));
    await app.waitFor(find.byType(DebtFormScreen));
    await type(app, 'Amount', '50');
    app.server.deletePerson(robin);
    await app.waitFor(find.text('Robin is not here any more'));

    expect(app.canSubmit, isFalse);
    expect(find.text('Choose who.'), findsNothing);
    expect(find.text('This person was deleted or archived.'), findsNothing);
    expect(
      find.text('The person was deleted. Nothing can be recorded here.'),
      findsOneWidget,
    );
    await app.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(DebtFormScreen), findsNothing);
  });

  testApp('the record of an archived account is not deleted, it is said why', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash', minor: 80000);
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    app.server.addDebt(
      robin,
      DebtKind.lent,
      24000,
      transactionId: app.server.addTransaction(card, -24000),
    );
    await app.openPerson('Robin');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    const why =
        'The account of this transaction is in the archive: restore it to '
        'delete the record or to make it something else';
    expect(find.text(why), findsNothing);
    await app.tap(find.text('Delete the record'));
    await app.waitFor(find.byType(DeleteDebtScreen));
    await app.settle();
    expect(app.canSubmit, isTrue);

    app.server.archiveAccount(card);
    await app.waitFor(find.text(why));
    expect(app.canSubmit, isFalse);
    expect(find.text('Restore the account first'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text(why), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Delete the record'),
          )
          .enabled,
      isFalse,
    );
  });

  for (final isDeletion in [true, false]) {
    testApp('the person was archived before the record is '
        '${isDeletion ? 'deleted' : 'changed'}: it is still there', (
      tester,
      app,
    ) async {
      robin = app.server.addPerson('Robin');
      final record = app.server.addDebt(robin, DebtKind.lent, 20000);
      await app.openPerson('Robin');
      await app.tap(find.text('Edit'));
      await app.waitFor(find.byType(DebtFormScreen));
      await app.settle();

      if (isDeletion) {
        await app.tap(find.text('Delete the record'));
        await app.waitFor(find.byType(DeleteDebtScreen));
        await app.settle();
      } else {
        await type(app, 'Amount', '30');
      }

      const why =
          'Robin is in the archive: restore the person to change this debt';
      app.server.commandRefusal = (
        'invalidPayload',
        {'field': 'payload.recordId'},
      );
      await app.submit();
      await app.waitFor(find.text(why));
      expect(find.text('The record is deleted'), findsNothing);

      // This device learns about it too.
      app.server
        ..commandRefusal = null
        ..archivePerson(robin);
      await app.waitFor(find.text('Restore'));
      expect(find.text(why), findsOneWidget);
      expect(app.canSubmit, isFalse);
      await app.tap(find.text('Restore'));
      await app.waitFor(find.text('The person is back'));
      await app.waitUntil(() => app.canSubmit);
      expect(find.text(why), findsNothing);

      await app.submit();
      await app.waitFor(
        find.text(isDeletion ? 'The record is deleted' : 'Recorded'),
      );
      expect(app.lastPayload, containsPair('recordId', record));
    });
  }

  testApp('the transaction of a deleted record is a possible duplicate', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -4000),
    ];
    app.server
      ..addDebt(robin, DebtKind.lent, 4000, transactionId: later)
      ..addDuplicate(later, first);
    await app.openPerson('Robin');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Delete the record'));
    await app.waitFor(find.byType(DeleteDebtScreen));
    await app.settle();

    expect(
      find.text('The transaction stays and waits in “Review” again.'),
      findsOneWidget,
    );
  });

  testApp('a small income that was decided in the review waits there again', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final [small, decided] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, 4000),
    ];
    app.server
      ..addToReview(decided)
      ..addDebt(
        robin,
        DebtKind.returnedToMe,
        4000,
        date: '2026-12-11',
        transactionId: small,
      )
      ..addDebt(robin, DebtKind.returnedToMe, 4000, transactionId: decided);
    await app.openPerson('Robin');

    for (final (edit, text) in [
      (find.text('Edit').first, 'The transaction stays, as everyday income.'),
      (
        find.text('Edit').last,
        'The transaction stays and waits in “Review” again.',
      ),
    ]) {
      await app.tap(edit);
      await app.waitFor(find.byType(DebtFormScreen));
      await app.tap(find.text('Delete the record'));
      await app.waitFor(find.byType(DeleteDebtScreen));
      await app.settle();
      expect(find.text(text), findsOneWidget);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
  });

  testApp('a refusal says what to do, and nothing is recorded', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openDebts();
    await openRecord(app);
    await type(app, 'Amount', '10');
    await app.tap(find.text('Robin'));
    app.server.commandRefusal = ('notFound', {});
    await app.submit();
    await app.waitFor(find.text('The debt could not be saved'));

    expect(find.byType(DebtFormScreen), findsOneWidget);
  });

  testApp('without a connection nothing is sent, and it is said', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openDebts();
    await openRecord(app);
    await type(app, 'Amount', '10');
    await app.tap(find.text('Robin'));
    await app.goOffline();
    await app.settle();
    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);

    // What was typed is still there.
    await app.goOnline();
    await app.waitUntil(() => app.canSubmit);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.server.applied, hasLength(1));
  });

  testApp('after a lost answer the same record is not made twice', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openDebts();
    await openRecord(app);
    await type(app, 'Amount', '10');
    await app.tap(find.text('Robin'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitUntil(() => app.canSubmit);
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(app.server.debtRecords, hasLength(1));
  });

  testApp('a record is corrected as a whole', (tester, app) async {
    robin = app.server.addPerson('Robin');
    final kim = app.server.addPerson('Kim');
    final record = app.server.addDebt(
      robin,
      DebtKind.lent,
      20000,
      expected: '2027-01-20',
    );
    await app.openPerson('Robin');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    expect(app.canSubmit, isFalse);

    await type(app, 'Amount', '30');
    await app.tap(find.text('Kim'));
    await app.tap(find.text('Remove the date'));
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(app.lastPayload, {
      'recordId': record,
      'counterpartyId': kim,
      'kind': 'lent',
      'amount': {'minor': 3000, 'currency': 'EUR'},
      'date': '2026-12-10',
    });
  });

  testApp('the amount of a record with a transaction is that of it', (
    tester,
    app,
  ) async {
    card = app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    final record = app.server.addDebt(
      robin,
      DebtKind.lent,
      24000,
      transactionId: app.server.addTransaction(card, -24000),
    );
    await app.openPerson('Robin');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();

    expect(app.field('Amount'), findsNothing);
    expect(find.text('Correct the amount, date or account'), findsOneWidget);
    // The money went to the person.
    expect(find.text('You borrowed'), findsNothing);
    await app.tap(find.text('You gave back'));
    await app.submit();
    await app.waitFor(find.text('Recorded'));

    expect(app.lastPayload, {
      'recordId': record,
      'counterpartyId': robin,
      'kind': 'returnedByMe',
    });
  });

  for (final (minor, text) in [
    (24000, 'The transaction stays and waits in “Review” again.'),
    (4000, 'The transaction stays, as everyday spending.'),
    (null, 'It is linked to no transaction: no balance changes.'),
  ]) {
    testApp('before a record of ${minor ?? 'cash'} is deleted: what becomes of '
        'the transaction', (tester, app) async {
      card = app.server.addAccount('Card', minor: 80000);
      robin = app.server.addPerson('Robin');
      final record = app.server.addDebt(
        robin,
        DebtKind.lent,
        minor ?? 24000,
        transactionId: minor == null
            ? null
            : app.server.addTransaction(card, -minor),
      );
      await app.openPerson('Robin');
      await app.tap(find.text('Edit'));
      await app.waitFor(find.byType(DebtFormScreen));
      await app.tap(find.text('Delete the record'));
      await app.waitFor(find.byType(DeleteDebtScreen));
      await app.settle();

      expect(find.text(text), findsOneWidget);
      expect(became('${(minor ?? 24000) ~/ 100}.00', '0.00'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.text('The record is deleted'));

      expect(app.lastPayload, {'recordId': record});
      expect(app.server.debtRecords, isEmpty);
      expect(find.text('No records yet'), findsOneWidget);
    });
  }

  testApp('a day that has not come cannot be recorded', (tester, app) async {
    app.server.addAccount('Card', minor: 80000);
    robin = app.server.addPerson('Robin');
    await app.openDebts();
    await openRecord(app);
    await type(app, 'Amount', '10');
    await app.tap(find.text('Robin'));
    await app.tap(find.text('Dec 24'));
    await tester.pumpAndSettle();
    await app.tap(find.text('30').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('This day has not come yet.'), findsOneWidget);
    expect(find.text('Choose today or an earlier day.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
  });
}
