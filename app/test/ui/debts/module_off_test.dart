import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/chip.dart' as kinds;
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debt_form_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/debts/delete_debt_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/feed/breakdown_screen.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../assign/assign_support.dart' show addExpense;
import '../entry/entry_support.dart' show openEntry, openFeed;
import 'debts_support.dart';

/// The module of debts is turned off on another device (UC-24).
void main() {
  const moduleOff =
      'The module “Debts” is off: '
      'turn it on in the settings to change what this was';

  void turnOn(AppHarness app) {
    app.turnOnDebts();
    app.server.change();
  }

  /// A loan to Robin from the card, on its page.
  Future<({String card, String robin})> openLoan(
    AppHarness app, {
    bool wasInReview = false,
  }) async {
    app.server.addAccount('Cash', minor: 80000);
    final card = app.server.addAccount('Card', minor: 80000);
    final robin = app.server.addPerson('Robin');
    final id = app.server.addTransaction(
      card,
      -24000,
      columns: {'kind': 'large', 'merchant': 'Bistro'},
    );
    if (wasInReview) app.server.addToReview(id);
    app.server.addDebt(robin, DebtKind.lent, 24000, transactionId: id);
    app.turnOnDebts();
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.waitFor(find.textContaining('You lent: Robin'));
    await app.tap(find.text('Bistro'));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('Robin owes you 240.00'));

    return (card: card, robin: robin);
  }

  Future<void> openReview(AppHarness app) async {
    app.turnOnDebts();
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await app.tester.pumpAndSettle();
  }

  testApp('AC-46: the open debts are hidden, and back as they were', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addDebt(app.server.addPerson('Robin'), DebtKind.lent, 20000);
    await app.openDebts();
    expect(find.text('200.00'), findsOneWidget);

    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    expect(find.text('Robin'), findsNothing);
    expect(find.text('Record a debt'), findsNothing);

    turnOn(app);
    await app.waitFor(find.text('Robin'));
    expect(find.text('200.00'), findsOneWidget);

    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Accounts'));
    await app.settle();
    expect(find.byType(DebtsScreen), findsNothing);
    expect(find.text('Debts'), findsNothing);
  });

  testApp('a form keeps what was typed, and a late record is refused', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addDebt(app.server.addPerson('Robin'), DebtKind.lent, 20000);
    await app.openDebts();
    await app.tap(find.text('Record a debt'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();
    await tester.enterText(app.field('Amount'), '45');
    await app.tap(find.text('Robin'));
    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    turnOn(app);
    await app.waitFor(find.text('45'));

    // The server knows it before this device.
    app.server.commandRefusal = ('moduleDisabled', const {});
    await app.submit();
    await app.waitFor(find.text('The module “Debts” is off'));
    expect(
      find.text(
        'It was turned off on another device. '
        'Nothing is deleted: turn it on in the settings to go on.',
      ),
      findsOneWidget,
    );
    expect(app.server.debtRecords, hasLength(1));
  });

  for (final wasInReview in [true, false]) {
    testApp('a transaction keeps its debt, '
        '${wasInReview ? 'of the review' : 'entered as one'}', (
      tester,
      app,
    ) async {
      await openLoan(app, wasInReview: wasInReview);
      final undo = wasInReview ? 'Back to review' : 'Cancel assignment';
      await app.waitFor(find.text('Change what it was'));
      await app.waitFor(find.text(undo));

      app.turnOffDebts();
      await app.waitFor(find.text(moduleOff));
      expect(find.text('debt or loan'), findsOneWidget);
      expect(find.text('Change what it was'), findsNothing);
      expect(find.text(undo), findsNothing);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);

      expect(find.textContaining('Robin'), findsNothing);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.textContaining('debt or loan'), findsOneWidget);
      expect(find.textContaining('Robin'), findsNothing);
      await app.tap(find.text('Bistro'));
      await app.waitFor(find.text(moduleOff));

      turnOn(app);
      await app.waitFor(find.text('Change what it was'));
      expect(find.text(undo), findsOneWidget);
      expect(find.text('Robin owes you 240.00'), findsOneWidget);
    });
  }

  testApp('nothing offers to restore what does not help', (tester, app) async {
    final (:card, :robin) = await openLoan(app);
    app.server.archivePerson(robin);
    await app.waitFor(find.text('Restore'));
    app.server.archiveAccount(card);
    await app.waitFor(find.textContaining('The account of this transaction'));

    app.turnOffDebts();
    await app.waitFor(find.text(moduleOff));
    expect(find.text('Restore'), findsNothing);
    expect(find.textContaining('in the archive'), findsNothing);

    turnOn(app);
    await app.waitFor(find.text('Restore'));
    expect(find.textContaining('in the archive'), findsNWidgets(2));
  });

  testApp('an edit or a deletion warns of the record without a name', (
    tester,
    app,
  ) async {
    await openLoan(app);
    app.turnOffDebts();
    await app.waitFor(find.text(moduleOff));

    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.settle();
    const follows = 'The amount of the debt in the module “Debts” changes too.';
    // The amount is the same on another account.
    await app.tap(find.text('Card').last);
    await tester.pumpAndSettle();
    await app.tap(find.text('Cash').last);
    await tester.pumpAndSettle();
    expect(find.text('What will change'), findsOneWidget);
    expect(find.text(follows), findsNothing);
    await tester.enterText(app.field('Amount'), '250');
    await tester.pump();
    expect(find.text(follows), findsOneWidget);
    expect(find.textContaining('Robin'), findsNothing);
    await tester.enterText(app.field('Amount'), '240');
    await tester.pump();
    expect(find.text(follows), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.settle();
    expect(
      find.text('Its debt in the module “Debts” is deleted too.'),
      findsOneWidget,
    );
    expect(find.textContaining('Robin'), findsNothing);
    expect(find.textContaining('can spend'), findsNothing);
    await app.submit();
    await app.waitUntil(() => app.server.debtRecords.isEmpty);
  });

  testApp('the question before "Cancel assignment" cannot be answered', (
    tester,
    app,
  ) async {
    await openLoan(app);
    await app.tap(find.text('Cancel assignment'));
    await app.waitFor(find.byType(CancelAssignmentScreen));
    await app.waitFor(find.text('You lent: Robin, 240.00'));
    expect(app.canSubmit, isTrue);

    app.turnOffDebts();
    await app.waitFor(find.text(moduleOff));
    expect(app.canSubmit, isFalse);
    expect(find.textContaining('Robin'), findsNothing);
    expect(find.textContaining('is deleted'), findsNothing);
  });

  testApp('a decision of the review stays, without "Undo"', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card', minor: 80000);
    app.server.addPerson('Robin');
    addExpense(app, card, -24000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Debt or loan'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.tap(find.text('Robin'));
    await app.submit();
    await app.waitFor(find.text('-240.00: you lent'));
    expect(find.text('Undo'), findsOneWidget);

    app.turnOffDebts();
    await app.waitFor(find.text('-240.00: debt or loan'));
    expect(find.text(moduleOff), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('Robin'), findsNothing);

    turnOn(app);
    await app.waitFor(find.text('-240.00: you lent'));
    expect(find.text('Undo'), findsOneWidget);
  });

  for (final (what, other, staysApart) in [
    ('the same debt', 'Robin', false),
    ('another debt', 'Kim', true),
  ]) {
    testApp('a possible duplicate with $what names nobody', (
      tester,
      app,
    ) async {
      final card = app.server.addAccount('Card', minor: 80000);
      final robin = app.server.addPerson('Robin');
      final person = other == 'Robin' ? robin : app.server.addPerson(other);
      final [first, later] = [
        for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
      ];
      app.server.addDebt(robin, DebtKind.lent, 24000, transactionId: first);
      final record = app.server.addDebt(
        person,
        DebtKind.lent,
        24000,
        transactionId: later,
      );
      app.server.addDuplicate(later, first, purpose: Debt(record));
      await openReview(app);
      await app.waitFor(find.text('by hand, you lent: Robin'));

      app.turnOffDebts();
      await app.waitFor(find.text('What it was for stays: debt or loan.'));
      expect(find.text('by hand, debt or loan'), findsNWidgets(2));
      expect(find.textContaining('Robin'), findsNothing);
      expect(find.textContaining('Kim'), findsNothing);
      expect(
        find.text(
          'The debt of the second one stays in the module “Debts”, '
          'but without it.',
        ),
        staysApart ? findsOneWidget : findsNothing,
      );
      expect(find.text('Merge'), findsOneWidget);
    });
  }

  testApp('a possible duplicate keeps the debt of the second one', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card', minor: 80000);
    final [first, later] = [
      for (final _ in [0, 1]) app.server.addTransaction(card, -24000),
    ];
    final record = app.server.addDebt(
      app.server.addPerson('Robin'),
      DebtKind.lent,
      24000,
      transactionId: later,
    );
    app.server.addDuplicate(later, first, purpose: Debt(record));
    await openReview(app);
    await app.waitFor(find.text('The record “you lent” (Robin) stays.'));

    app.turnOffDebts();
    await app.waitFor(find.text('What it was for stays: debt or loan.'));
    expect(find.textContaining('Robin'), findsNothing);
  });

  testApp('the settings are one press away', (tester, app) async {
    Future<void> turnOnThere(Finder back) async {
      await app.tap(find.text('Open the settings'));
      await app.waitFor(find.byType(SettingsScreen));
      await app.tap(find.text('Debts'));
      await app.waitUntil(
        () => (app.server.settings['modules']! as List).isNotEmpty,
      );
      await app.settle();
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(back);
    }

    await openLoan(app);
    app.turnOffDebts();
    await app.waitFor(find.text(moduleOff));
    // Right under what the transaction is.
    expect(
      tester.getTopLeft(find.byType(WarningBlock)).dy -
          tester
              .getBottomLeft(
                find.ancestor(
                  of: find.text('Source'),
                  matching: find.byType(AppCard),
                ),
              )
              .dy,
      AppSpace.betweenCards,
    );
    await turnOnThere(find.text('Change what it was'));

    await app.tap(find.text('You lent: Robin'));
    await app.waitFor(find.text('Record a repayment'));
    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    await turnOnThere(find.text('Record a repayment'));
  });

  testApp('"What was it?" says it before an answer', (tester, app) async {
    await openLoan(app, wasInReview: true);
    await app.tap(find.text('Change what it was'));
    await app.waitFor(find.byType(AssignScreen));
    await app.waitFor(find.text('You lent: Robin, 240.00'));
    await app.tap(find.text('Other large'));
    await tester.pump();
    expect(app.canSubmit, isTrue);

    app.turnOffDebts();
    await app.waitFor(find.text(moduleOff));
    expect(app.canSubmit, isFalse);
    expect(find.textContaining('Robin'), findsNothing);
    expect(find.textContaining('is deleted'), findsNothing);
    // Every answer would be refused.
    expect(find.text('Other large'), findsNothing);

    turnOn(app);
    await app.waitFor(find.text('You lent: Robin, 240.00'));
    expect(app.canSubmit, isTrue);
  });

  testApp('"What was it?" does not offer a debt any more', (tester, app) async {
    addExpense(app, app.server.addAccount('Card', minor: 80000), -24000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.text('Debt or loan'));

    app.turnOffDebts();
    await app.waitUntil(() => find.text('Debt or loan').evaluate().isEmpty);
    expect(find.text('Other large'), findsOneWidget);
  });

  testApp('an entry that was a debt does not become everyday by itself', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    app.turnOnDebts();
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '45');
    await app.waitFor(find.text('Debt or loan'));
    await app.tap(find.text('Debt or loan'));
    await tester.pump();
    expect(find.text('Continue'), findsOneWidget);

    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose what it was.'), findsOneWidget);
    expect(
      tester
          .widgetList<kinds.Chip>(find.byType(kinds.Chip))
          .where((chip) => chip.isSelected),
      isEmpty,
    );
    // Not by the keyboard either.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await app.settle();
    expect(app.server.applied, isEmpty);

    turnOn(app);
    await app.waitFor(find.text('Continue'));
    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));

    await app.tap(find.text('Everyday'));
    await tester.pump();
    expect(find.text('The module “Debts” is off'), findsNothing);
    expect(find.text('45'), findsOneWidget);
    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    expect(app.lastPayload, containsPair('intent', 'everyday'));
    await tester.pumpAndSettle();
    expect(find.byType(EntryScreen), findsNothing);
  });

  testApp('the breakdown does not speak of what others owe', (
    tester,
    app,
  ) async {
    app.turnOnDebts();
    await openFeed(app);
    await app.tap(find.text('What it is made of'));
    await app.waitFor(find.byType(BreakdownScreen));
    await app.waitFor(
      find.text('The next payout and money that others owe you.'),
    );

    app.turnOffDebts();
    await app.waitFor(find.text('The next payout.'));
    expect(find.textContaining('owe you'), findsNothing);
  });

  /// Loses the answer to what [open] has filled in, with the module off since.
  /// Returns the ids of all commands. [wasRefused]: it did not get to the server.
  Future<Set<String>> loseAnswer(
    AppHarness app, {
    String off = 'The module “Debts” is off',
    bool wasRefused = false,
  }) async {
    final ids = <String>{};
    app.server
      ..onCommand = ids.add
      ..commandRefusal = wasRefused ? ('moduleDisabled', const {}) : null
      ..losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitUntil(() => app.server.losesAnswerTo == null);
    await app.waitUntil(() => app.canSubmit);
    app.server.commandRefusal = null;

    app.turnOffDebts();
    await app.waitFor(find.text(off));
    expect(find.textContaining('Robin'), findsNothing);
    // Not "Delete": what it deletes is not on the screen.
    expect(find.text('Try again'), findsOneWidget);

    return ids;
  }

  Future<void> openForm(AppHarness app, String button) async {
    await app.tap(find.text(button));
    await app.waitFor(find.byType(CommandForm));
    await app.settle();
  }

  Future<void> openPersonForm(
    AppHarness app,
    String button, {
    bool hasRecord = false,
  }) async {
    final robin = app.server.addPerson('Robin');
    if (hasRecord) app.server.addDebt(robin, DebtKind.lent, 20000);
    await app.openDebts();
    await app.tap(find.text('Robin'));
    await app.waitFor(find.byType(CounterpartyScreen));
    await app.settle();
    await openForm(app, button);
  }

  Future<void> openRecord(AppHarness app) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addPerson('Robin');
    await app.openDebts();
    await openForm(app, 'Record a debt');
    await app.tester.enterText(app.field('Amount'), '45');
    await app.tap(find.text('Robin'));
  }

  final forms = <String, Future<void> Function(AppHarness app)>{
    'recordDebt': openRecord,
    'editDebtRecord': (app) async {
      await openPersonForm(app, 'Edit', hasRecord: true);
      await app.tester.enterText(app.field('Amount'), '45');
      await app.tester.pump();
    },
    'deleteDebtRecord': (app) async {
      await openPersonForm(app, 'Edit', hasRecord: true);
      await app.tap(find.text('Delete the record'));
      await app.waitFor(find.byType(DeleteDebtScreen));
      await app.settle();
    },
    'archiveCounterparty': (app) =>
        openPersonForm(app, 'Archive', hasRecord: true),
    'deleteCounterparty': (app) => openPersonForm(app, 'Delete'),
    'saveCounterparty': (app) async {
      await openPersonForm(app, 'Change the name');
      await app.tester.enterText(app.field('Name or nickname'), 'Robin K.');
      await app.tester.pump();
    },
    'saveCounterparty of a new one': (app) async {
      await app.openDebts();
      await openForm(app, 'Add a counterparty');
      await app.tester.enterText(app.field('Name or nickname'), 'Robin');
      await app.tester.pump();
    },
  };

  for (final MapEntry(key: name, value: open) in forms.entries) {
    final type = name.split(' ').first;

    for (final isBackOn in [true, false]) {
      testApp('$name is sent once after a lost answer, '
          'the module is on again: $isBackOn', (tester, app) async {
        await open(app);
        final ids = await loseAnswer(app);
        expect(app.canSubmit, isTrue);

        if (isBackOn) {
          turnOn(app);
          await app.waitUntil(
            () => find.text('The module “Debts” is off').evaluate().isEmpty,
          );
        }
        // A new person is followed by the form of the first debt.
        final form = tester.state(find.byType(CommandForm));
        await app.submit();
        await app.waitUntil(() => !form.mounted);

        expect(ids, hasLength(1));
        expect(app.server.applied.single['type'], type);
        expect(
          app.server.debtRecords,
          hasLength(
            {
                  'deleteDebtRecord',
                  'deleteCounterparty',
                  'saveCounterparty',
                }.contains(type)
                ? 0
                : 1,
          ),
        );
      });
    }

    testApp('$name cannot be sent while the module is off', (
      tester,
      app,
    ) async {
      await open(app);
      app.turnOffDebts();
      await app.waitFor(find.text('The module “Debts” is off'));

      expect(app.canSubmit, isFalse);
      expect(find.textContaining('Robin'), findsNothing);
      expect(find.textContaining('200.00'), findsNothing);
      expect(find.textContaining('45'), findsNothing);
      expect(find.text('Open the settings'), findsOneWidget);
    });
  }

  testApp('a record that may be there is not left without a question', (
    tester,
    app,
  ) async {
    await openRecord(app);
    final ids = await loseAnswer(app, wasRefused: true);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The record may have been saved already'));
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text('The module “Debts” is off'));

    // It works, whatever is locked.
    await app.tap(find.text('Open the settings'));
    await app.waitFor(find.byType(SettingsScreen));
    await app.settle();
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.byType(DebtFormScreen));
    await app.settle();

    // Now it is known that nothing was saved, and that is said once.
    app.server.commandRefusal = ('moduleDisabled', const {});
    await app.submit();
    await app.waitUntil(() => !app.canSubmit);
    await app.settle();
    expect(find.text('The module “Debts” is off'), findsNWidgets(2));
    expect(find.byType(WarningBlock), findsOneWidget);

    app.server.commandRefusal = null;
    turnOn(app);
    await app.waitFor(find.text('45'));
    expect(find.text('The module “Debts” is off'), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(ids, hasLength(1));
    expect(app.server.debtRecords, hasLength(1));
  });

  testApp('another answer to "What was it?" is sent once', (tester, app) async {
    await openLoan(app, wasInReview: true);
    await app.tap(find.text('Change what it was'));
    await app.waitFor(find.text('Other large'));
    await app.tap(find.text('Other large'));
    await tester.pump();
    final ids = await loseAnswer(app, off: moduleOff);

    await app.submit();
    await app.waitUntil(() => find.byType(AssignScreen).evaluate().isEmpty);
    expect(ids, hasLength(1));
    expect(app.server.applied, hasLength(1));
  });

  testApp('"Cancel assignment" is sent with the same id', (tester, app) async {
    await openLoan(app);
    await app.tap(find.text('Cancel assignment'));
    await app.waitFor(find.byType(CancelAssignmentScreen));
    await app.waitFor(find.text('You lent: Robin, 240.00'));
    final ids = await loseAnswer(app, off: moduleOff, wasRefused: true);
    expect(app.canSubmit, isTrue);

    turnOn(app);
    await app.waitFor(find.text('You lent: Robin, 240.00'));
    await app.submit();
    await app.waitUntil(
      () => find.byType(CancelAssignmentScreen).evaluate().isEmpty,
    );
    expect(ids, hasLength(1));
    expect(app.server.applied, hasLength(1));
  });

  testApp('a form that was never shown closes', (tester, app) async {
    app.server
      ..addAccount('Card', minor: 80000)
      ..addDebt(app.server.addPerson('Robin'), DebtKind.lent, 20000);
    await app.openDebts();
    final DebtsScreen(:data, :currency, :timeZone) = tester.widget(
      find.byType(DebtsScreen),
    );
    app.turnOffDebts();
    await app.waitFor(find.text('The module “Debts” is off'));
    final [record] = (await tester.runAsync(() => data.debtRecords.first))!;
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => DebtFormScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
              record: record,
            ),
          ),
        );
    await tester.pumpAndSettle();
    await app.waitFor(
      find.descendant(
        of: find.byType(DebtFormScreen),
        matching: find.text('The module “Debts” is off'),
      ),
    );
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(DebtFormScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
