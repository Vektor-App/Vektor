import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/debts/people_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import 'debts_support.dart';

void main() {
  testApp('S-21c: each part of the debt says by when, and where it counts', (
    tester,
    app,
  ) async {
    final robin = app.server.addPerson('Robin');
    app.server
      ..addDebt(robin, DebtKind.lent, 20000, expected: '2027-01-20')
      ..addDebt(robin, DebtKind.lent, 10000, expected: '2026-12-01')
      ..addDebt(robin, DebtKind.lent, 5000);
    await app.openPerson('Robin');

    expect(find.text('Owes you'), findsOneWidget);
    expect(find.text('350.00'), findsOneWidget);
    for (final (title, text, action) in [
      (
        '200.00 expected by Jan 20, 2027',
        'It is in the forecast, not in “can spend”.',
        'Change the date',
      ),
      (
        '100.00 overdue since Dec 1',
        'The repayment is out of the forecast until you set a new date.',
        'Set a new date',
      ),
      (
        '50.00 without a date',
        'It is not in the forecast until it has a date.',
        'Set a date',
      ),
    ]) {
      expect(find.text(title), findsOneWidget);
      expect(find.text(text), findsOneWidget);
      expect(find.text(action), findsOneWidget);
    }
  });

  for (final isSubtracted in [true, false]) {
    testApp(
      'my debt says that it is ${isSubtracted ? '' : 'not yet '}in "can spend"',
      (tester, app) async {
        final date = LocalDate(2027, 1, 5);
        final kim = app.server.addPerson('Kim');
        app.server
          ..addDebt(kim, DebtKind.borrowed, 12000, expected: '$date')
          ..editFeed = (feed) => !isSubtracted
              ? feed
              : FeedView(
                  rev: feed.rev,
                  computedFor: feed.computedFor,
                  current: feed.current,
                  debts: feed.debts,
                  canSpend: canSpendOf([
                    CanSpendTerm(
                      kind: CanSpendTermKind.debts,
                      amount: euros(0),
                      items: [
                        CanSpendItem(
                          id: kim,
                          amount: euros(-120),
                          occurrence: date,
                        ),
                      ],
                    ),
                  ]),
                );
        await app.openPerson('Kim');

        expect(find.text('You owe'), findsOneWidget);
        expect(find.text('To give back by Jan 5, 2027'), findsOneWidget);
        expect(
          find.text('It is subtracted from “can spend”.'),
          isSubtracted ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('It is in the forecast, not in “can spend” yet.'),
          isSubtracted ? findsNothing : findsOneWidget,
        );
      },
    );
  }

  testApp('AC-105: a repayment is taken off, the history has both', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card', minor: 80000);
    final robin = app.server.addPerson('Robin');
    app.server.addDebt(robin, DebtKind.lent, 20000, expected: '2027-01-20');
    await app.openPerson('Robin');
    await app.tap(find.text('Record a repayment'));
    await app.waitFor(find.text('Repayment'));
    await tester.enterText(app.field('Gave back to you'), '50');
    await tester.pump();

    expect(find.text('Robin owes you 200.00'), findsOneWidget);
    expect(became('200.00', '150.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('150.00'));
    await app.settle();

    expect(app.lastPayload, {
      'counterpartyId': robin,
      'kind': 'returnedToMe',
      'amount': {'minor': 5000, 'currency': 'EUR'},
      'date': '2026-12-24',
      'accountId': card,
    });
    expect(find.text('Gave back to you'), findsOneWidget);
    expect(find.text('You lent'), findsOneWidget);
    // The loan was without an account.
    expect(find.text('No account'), findsOneWidget);
    expect(find.text('Dec 10, expected by Jan 20, 2027'), findsOneWidget);
  });

  testApp('a settled person can be lent to again', (tester, app) async {
    final robin = app.server.addPerson('Robin');
    app.server
      ..addDebt(robin, DebtKind.lent, 20000, date: '2026-12-01')
      ..addDebt(robin, DebtKind.returnedToMe, 20000, date: '2026-12-20');
    await app.openDebts();
    await app.tap(find.text('Closed'));
    await app.waitFor(find.byType(PeopleScreen));
    await app.tap(find.text('Robin'));
    await app.waitFor(find.byType(CounterpartyScreen));

    expect(find.text('Closed on Dec 20'), findsOneWidget);
    expect(find.text('Settled'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
    expect(find.text('Record a repayment'), findsNothing);
    expect(find.text('Lend or borrow again'), findsOneWidget);
  });

  testApp('S-21d: a person with records is archived, and it is said why', (
    tester,
    app,
  ) async {
    final kim = app.server.addPerson('Kim');
    app.server.addDebt(kim, DebtKind.borrowed, 12000, expected: '2027-01-05');
    await app.openPerson('Kim');

    expect(find.text('Delete'), findsNothing);
    expect(
      find.text(
        'A person with records can only be archived: the history stays.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Archive'));
    await app.waitFor(find.text('Archive this person?'));
    expect(
      find.text('The debt of 120.00 will no longer be counted'),
      findsOneWidget,
    );
    expect(
      find.text('It leaves the list, the sums, “can spend” and the forecast.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('The person is in the archive'));

    expect(app.lastPayload, {'counterpartyId': kim});
    expect(find.byType(DebtsScreen), findsOneWidget);
    expect(find.text('Kim'), findsNothing);

    // There it can only be looked at and restored.
    await app.tap(find.text('Archived'));
    await app.waitFor(find.byType(PeopleScreen));
    await app.tap(find.text('Kim'));
    await app.waitFor(find.byType(CounterpartyScreen));
    expect(find.text('You borrowed'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Record a repayment'), findsNothing);
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The person is back'));
    expect(find.text('Record a repayment'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
  });

  testApp('without a connection nobody is archived', (tester, app) async {
    app.server.addDebt(app.server.addPerson('Kim'), DebtKind.borrowed, 12000);
    await app.openPerson('Kim');
    await app.tap(find.text('Archive'));
    await app.waitFor(find.text('Archive this person?'));
    await app.settle();
    expect(app.canSubmit, isTrue);
    await app.goOffline();
    await app.settle();

    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
  });

  testApp('without a connection a person without records is only shown', (
    tester,
    app,
  ) async {
    app.server.addPerson('Noa');
    await app.openPerson('Noa');

    for (final action in ['Change the name', 'Delete']) {
      await app.tap(find.text(action));
      await app.waitFor(find.byType(FilledButton));

      if (action == 'Change the name') {
        await tester.enterText(app.field('Name or nickname'), 'Noa B.');
        await tester.pump();
      }

      expect(app.canSubmit, isTrue, reason: action);
      await app.goOffline();
      await app.settle();
      expect(app.canSubmit, isFalse, reason: action);
      expect(find.text('Server connection needed'), findsOneWidget);
      await app.goOnline();
      await app.waitUntil(() => app.canSubmit);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }

    expect(find.text('Record a debt'), findsOneWidget);
    expect(app.canSubmit, isTrue);
    await app.goOffline();
    await app.settle();
    expect(app.canSubmit, isFalse);
    expect(find.text('Server connection needed'), findsOneWidget);
  });

  testApp('a person without records is deleted', (tester, app) async {
    final noa = app.server.addPerson('Noa');
    await app.openPerson('Noa');
    await app.tap(find.text('Delete'));
    await app.waitFor(find.text('Delete this person?'));
    await app.submit();
    await app.waitFor(find.text('The person is deleted'));

    expect(app.lastPayload, {'counterpartyId': noa});
    expect(find.text('No debts yet'), findsOneWidget);
  });

  testApp('a record that came meanwhile keeps the person', (tester, app) async {
    app.server.addPerson('Noa');
    await app.openPerson('Noa');
    await app.tap(find.text('Delete'));
    await app.waitFor(find.text('Delete this person?'));
    app.server.commandRefusal = ('counterpartyHasRecords', {});
    await app.submit();
    await app.waitFor(find.text('There are records of debts'));

    expect(
      find.text('The history would be lost. Archive the person instead.'),
      findsOneWidget,
    );
  });

  testApp('a name is changed, and the same one is not saved again', (
    tester,
    app,
  ) async {
    final noa = app.server.addPerson('Noa');
    await app.openPerson('Noa');
    await app.tap(find.text('Change the name'));
    await app.waitFor(app.field('Name or nickname'));
    expect(app.canSubmit, isFalse);
    await tester.enterText(app.field('Name or nickname'), 'Noa B.');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Noa B.'));

    expect(app.lastPayload, {'counterpartyId': noa, 'name': 'Noa B.'});
  });

  testApp('a person that another device has deleted is gone', (
    tester,
    app,
  ) async {
    final noa = app.server.addPerson('Noa');
    await app.openPerson('Noa');
    app.server.deletePerson(noa);
    await app.waitFor(find.text('This person is not here any more'));

    expect(find.text('Record a debt'), findsNothing);
  });
}
