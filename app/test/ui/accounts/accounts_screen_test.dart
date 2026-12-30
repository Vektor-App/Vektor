import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/accounts/delete_account_screen.dart';
import 'package:vektor_app/src/ui/savings/rules_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';

const _command = 'POST /v1/commands';

void main() {
  Future<void> openAccounts(AppHarness app) async {
    await app.show();
    await app.signIn();
    await app.tap(find.text('More'));
    await app.waitFor(find.text('Accounts'));
    await app.tap(find.text('Accounts'));
    await app.waitFor(find.byType(AccountsScreen));
  }

  Future<void> openForm(AppHarness app) async {
    await openAccounts(app);
    await app.tap(find.text('Add an account'));
    await app.waitFor(find.byType(AccountFormScreen));
  }

  Future<void> fill(
    WidgetTester tester,
    AppHarness app, {
    String balance = '500',
    String name = 'Card',
  }) async {
    await tester.enterText(app.field('On it right now'), balance);
    await tester.enterText(app.field('Name'), name);
    await tester.pump();
  }

  Future<void> openDelete(AppHarness app, String name) async {
    await openAccounts(app);
    await app.waitFor(find.byTooltip('Delete $name'));
    await app.tap(find.byTooltip('Delete $name'));
    await app.waitFor(find.byType(DeleteAccountScreen));
  }

  testApp('the list has the balances of the server, by type', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Travel card', minor: -4500)
      ..addAccount('Pillow', type: 'savings', minor: 370000)
      ..addAccount('cash', minor: 12000);
    final archived = app.server.addAccount('Old card', minor: 100);
    app.server.accounts[archived]!['status'] = 'archived';
    await openAccounts(app);
    await app.waitFor(find.text('120.00'));

    final texts = ['Everyday', 'cash', 'Travel card', 'Savings', 'Pillow'];
    final tops = [
      for (final text in texts)
        tester.getTopLeft(find.text(text).hitTestable()).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('-45.00'), findsOneWidget);
    expect(find.text('3,700.00'), findsOneWidget);
    expect(find.text('Old card'), findsNothing);
  });

  testApp('a balance that the server cannot give is not shown', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash', minor: 12000);
    await openAccounts(app);
    await app.waitFor(find.text('120.00'));

    // Not the last one that is known.
    app.server
      ..hasFeed = false
      ..change();
    await app.waitUntil(() => find.text('120.00').evaluate().isEmpty);

    expect(find.text('Cash'), findsOneWidget);
    expect(find.textContaining('0.00'), findsNothing);
  });

  testApp('a new account: a negative balance, a savings one', (
    tester,
    app,
  ) async {
    await openForm(app);
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter what is on it, 0 is fine.'), findsOneWidget);
    await fill(tester, app, balance: '-', name: 'Loan');
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter what is on it, 0 is fine.'), findsOneWidget);
    await fill(tester, app, balance: '-1 200.5', name: '  ');
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter a name.'), findsOneWidget);
    await fill(tester, app, balance: '-1 200.5', name: 'Loan');
    await app.tap(find.text('Savings').last);
    await app.tap(find.byType(TextField).last);
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );

    await app.waitFor(find.text('-1,200.50'));
    expect(find.byType(AccountFormScreen), findsNothing);
    expect(app.server.applied.single['payload'], {
      'name': 'Loan',
      'type': 'savings',
      'currencyRole': 'primary',
      'balance': {'minor': -120050, 'currency': 'EUR'},
    });
  });

  testApp('the form stays until the list has the new account', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    final sync = Completer<void>();
    app.server.syncHeld = sync.future;

    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    // Longer than an answer needs.
    await tester.runAsync(() => pumpEventQueue(times: 200));
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(find.text('Adding'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    sync.complete();

    await app.waitUntil(
      () => find.byType(AccountFormScreen).evaluate().isEmpty,
    );
    expect(find.text('500.00'), findsOneWidget);
  });

  testApp('a lost answer: the fields are locked, one account is created', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    app.server.losesAnswerTo = _command;
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(
      find.text(
        'The account may have been added already. '
        'Try again to find out: it will not be added twice.',
      ),
      findsOneWidget,
    );

    // Another name would be another account.
    for (final field in tester.widgetList<TextField>(find.byType(TextField))) {
      expect(field.enabled, isFalse);
    }
    for (final chip in ['Everyday', 'Savings']) {
      final button = find.ancestor(
        of: find.text(chip),
        matching: find.byType(TextButton),
      );
      expect(tester.widget<TextButton>(button).enabled, isFalse);
    }
    await tester.tap(find.text('Card'), warnIfMissed: false);
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    await tester.tap(find.text('Savings').last, warnIfMissed: false);

    await app.goOffline();
    await app.submit();
    await app.waitFor(find.text('Server connection needed'));
    expect(find.textContaining('will not be added twice'), findsOneWidget);

    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );
    expect(find.textContaining('will not be added twice'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.byType(AccountsScreen));
    expect(find.byType(AccountFormScreen), findsNothing);
    expect(app.server.accounts.values.single['name'], 'Card');
    expect(app.server.accounts.values.single['type'], 'everyday');
  });

  testApp('a refused name or amount says so, and can be corrected', (
    tester,
    app,
  ) async {
    await openForm(app);
    final longName = 'a' * 201;
    await fill(tester, app, name: longName);
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.name'},
    );
    await app.submit();
    await app.waitFor(find.text('A name has at most 200 characters.'));
    expect(find.text(longName), findsOneWidget);
    expect(find.text('500'), findsOneWidget);

    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.balance.minor'},
    );
    await fill(tester, app);
    expect(find.text('A name has at most 200 characters.'), findsNothing);
    await app.submit();
    await app.waitFor(find.text('The server has not accepted this amount.'));

    app.server.commandRefusal = null;
    await fill(tester, app, balance: '7');
    await app.submit();
    await app.waitFor(find.text('7.00'));
  });

  testApp('without a connection no account is added', (tester, app) async {
    await openForm(app);
    await fill(tester, app);
    await app.goOffline();

    await app.submit();

    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.requests, isNot(contains(_command)));
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
    // Nothing was sent, so it can still be changed.
    await fill(tester, app, name: 'Cash');
    expect(find.text('Cash'), findsOneWidget);
    expect(find.textContaining('will not be added twice'), findsNothing);
  });

  testApp('an account is deleted only after the question', (tester, app) async {
    app.server
      ..addAccount('Cash', minor: 1)
      ..addAccount('Card', minor: 2);
    await openDelete(app, 'Cash');
    expect(find.text('Delete the account?'), findsOneWidget);
    await app.tap(find.text('Keep'));
    await app.waitFor(find.byTooltip('Delete Cash'));
    expect(app.server.accounts, hasLength(2));

    await app.tap(find.byTooltip('Delete Cash'));
    await app.waitFor(find.byType(DeleteAccountScreen));
    await app.submit();
    await app.waitUntil(() => find.text('Cash').evaluate().isEmpty);

    expect(find.byType(AccountsScreen), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(app.server.accounts.values.single['name'], 'Card');
  });

  testApp('an account with transactions stays', (tester, app) async {
    app.server
      ..addAccount('Cash')
      ..commandRefusal = ('accountHasTransactions', const {});
    await openDelete(app, 'Cash');

    await app.submit();

    await app.waitFor(find.text('This account has transactions'));
    expect(
      find.textContaining('It cannot be deleted: its history'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    await app.tap(find.text('Keep'));
    await app.waitFor(find.text('Cash'));
  });

  for (final code in ['accountInUse', 'accountHasSavings']) {
    testApp('$code: the refusal names what holds the account', (
      tester,
      app,
    ) async {
      final card = app.server.addAccount('Card');
      final items = [
        for (final data in [
          IncomeSchedule(day: 15, accountId: card),
          MandatoryPayment(
            name: 'Rent',
            amount: euros(780),
            frequency: const EveryPeriod(5),
            accountId: card,
          ),
          Goal(
            name: 'Summer trip',
            accountId: card,
            kind: GoalKind.asap,
            target: euros(1200),
            contribution: euros(100),
          ),
          Cushion(accountId: card, size: euros(3000), contribution: euros(100)),
          ReserveAccount(card),
        ])
          app.server.addPlanVersion(data),
      ];
      final names = [
        'payout schedule',
        'Rent',
        'Summer trip',
        'emergency cushion',
        'contingency reserve',
      ];
      await openDelete(app, 'Card');

      // Only those that the server has named.
      app.server.commandRefusal = (code, {'list': items.sublist(1)});
      await app.submit();
      await app.waitFor(find.text('This account is used in the plan'));
      expect(
        find.text(
          'First choose another account in "Plan" for: '
          '${names.sublist(1).join(', ')}.',
        ),
        findsOneWidget,
      );
      expect(app.canSubmit, isFalse);

      await app.tap(find.text('Keep'));
      await app.waitFor(find.byTooltip('Delete Card'));
      app.server.commandRefusal = (code, {'list': items.sublist(0, 1)});
      await app.tap(find.byTooltip('Delete Card'));
      await app.waitFor(find.byType(DeleteAccountScreen));
      await app.submit();
      await app.waitFor(
        find.text(
          'First choose another account in "Plan" for: payout schedule.',
        ),
      );
    });
  }

  testApp('the refusal names the transfer rules of the account', (
    tester,
    app,
  ) async {
    final pillow = app.server.addAccount('Pillow', type: 'savings');
    app.server.commandRefusal = (
      'accountInUse',
      {
        'list': [
          app.server.addRule(pillow, 10000, SavingsTarget.cushion),
          app.server.addRule(pillow, 5000, SavingsTarget.cushion),
        ],
      },
    );
    await openDelete(app, 'Pillow');
    await app.submit();

    await app.waitFor(
      find.text(
        'First delete these transfer rules in "Savings": 50.00 for Emergency '
        'cushion, 100.00 for Emergency cushion.',
      ),
    );
    await app.tap(find.text('Open the rules'));
    await app.waitFor(find.byType(RulesScreen));
  });

  testApp('an item that this device does not have yet has no name', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..commandRefusal = (
        'accountInUse',
        const {
          'list': ['00000000-0000-4000-a000-000000000009'],
        },
      );
    await openDelete(app, 'Card');

    await app.submit();

    await app.waitFor(find.text('This account is used in the plan'));
    expect(find.textContaining('First choose'), findsNothing);
  });

  testApp('an account that another device has deleted is no error', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Cash')
      ..commandRefusal = ('notFound', const {});
    await openDelete(app, 'Cash');

    await app.submit();
    await app.waitFor(find.byType(AccountsScreen));

    expect(find.byType(DeleteAccountScreen), findsNothing);
  });

  testApp('the feed without accounts asks for one', (tester, app) async {
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Add an account and the current balance'));

    await app.submit();
    await app.waitFor(find.byType(AccountFormScreen));
    await fill(tester, app);
    await app.submit();

    await app.waitUntil(
      () =>
          find.byType(AccountFormScreen).evaluate().isEmpty &&
          find
              .text('Add an account and the current balance')
              .evaluate()
              .isEmpty,
    );
  });

  testApp('an account that was added, but the list does not come', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    final ids = <String>[];
    app.server
      ..onCommand = ids.add
      ..losesSync = true;

    await app.submit();
    await app.waitFor(find.textContaining('will not be added twice'));
    expect(app.canSubmit, isTrue);

    app.server.losesSync = false;
    await app.goOnline();
    await app.submit();
    await app.waitUntil(
      () => find.byType(AccountFormScreen).evaluate().isEmpty,
    );
    expect(ids, hasLength(2));
    expect(ids.toSet(), hasLength(1));
    expect(app.server.accounts, hasLength(1));
  });

  testApp('a busy server does not free an account that may be there', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    final ids = <String>[];
    app.server
      ..onCommand = ids.add
      ..losesAnswerTo = _command;
    await app.submit();
    await app.waitFor(find.textContaining('will not be added twice'));

    for (final (code, params) in [
      ('loginBusy', const <String, Object?>{}),
      ('loginLocked', const {'until': '2026-12-24T13:00:00.000Z'}),
    ]) {
      app.server.busy = (code, params);
      await app.submit();
      await app.waitFor(find.textContaining('will not be added twice'));
      expect(find.text('Try again'), findsOneWidget, reason: code);
      await tester.tap(find.text('Card'), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse, reason: code);
    }

    app.server.busy = null;
    await app.submit();
    await app.waitUntil(
      () => find.byType(AccountFormScreen).evaluate().isEmpty,
    );
    expect(ids, hasLength(4));
    expect(ids.toSet(), hasLength(1));
    expect(app.server.accounts, hasLength(1));
  });

  testApp('leaving an account that may be there warns first', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    app.server.losesAnswerTo = _command;
    await app.submit();
    await app.waitFor(find.textContaining('will not be added twice'));

    for (final leave in [
      () => app.tap(find.byTooltip('Back')),
      () => app.act(tester.binding.handlePopRoute),
      () => app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
    ]) {
      await leave();
      await tester.pumpAndSettle();
      expect(
        find.text('The account may have been added already'),
        findsOneWidget,
      );
      expect(
        find.text('Check the list when there is a connection.'),
        findsOneWidget,
      );
      await app.tap(find.text('Stay'));
      await tester.pumpAndSettle();
      expect(find.byType(AccountFormScreen), findsOneWidget);
    }

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(find.byType(AccountFormScreen), findsNothing);
    expect(find.byType(AccountsScreen), findsOneWidget);
  });

  testApp('leaving while the account is being added', (tester, app) async {
    await openForm(app);
    await fill(tester, app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _command) await answer.future;
    };
    await app.submit();

    await app.tap(find.byTooltip('Back'));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('The account may have been added already'),
      findsOneWidget,
    );
    answer.complete();
    await app.waitUntil(() => app.server.accounts.isNotEmpty);
    await app.waitUntil(
      () => find.text('Adding', skipOffstage: false).evaluate().isEmpty,
    );
    await tester.pumpAndSettle();
    // Added meanwhile, so there is no form to stay in.
    await app.tap(find.text('Stay'));

    await app.waitUntil(
      () => find.byType(AccountFormScreen).evaluate().isEmpty,
    );
    expect(find.text('Card'), findsOneWidget);
  });

  testApp('an untouched or refused form closes without a question', (
    tester,
    app,
  ) async {
    await openForm(app);
    await fill(tester, app);
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.name'},
    );
    await app.submit();
    await app.waitFor(find.text('A name has at most 200 characters.'));

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(AccountsScreen), findsOneWidget);
  });

  testApp('"Keep" is disabled when the account may be deleted already', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash');
    await openDelete(app, 'Cash');
    bool canKeep() => tester
        .widget<TextButton>(find.widgetWithText(TextButton, 'Keep'))
        .enabled;
    expect(canKeep(), isTrue);
    final answer = Completer<void>();
    app.server
      ..losesAnswerTo = _command
      ..before = (request) async {
        if (request == _command) await answer.future;
      };

    await app.submit();
    expect(find.text('Deleting'), findsOneWidget);
    expect(canKeep(), isFalse);

    answer.complete();
    await app.waitFor(find.text('Server unavailable'));
    expect(canKeep(), isFalse);
    await app.submit();
    await app.waitFor(find.byType(AccountsScreen));
  });

  testApp('a deletion that ends while its screen closes leaves the list open', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash');
    await openDelete(app, 'Cash');
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _command) await answer.future;
    };

    await app.submit();
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    answer.complete();
    // Within the transition: the screen is still there.
    await app.waitUntil(() => app.server.accounts.isEmpty, step: Duration.zero);
    await tester.runAsync(() => pumpEventQueue(times: 200));
    await app.act(() async {});
    await tester.pumpAndSettle();

    expect(find.byType(AccountsScreen), findsOneWidget);
  });

  testApp('without accounts the list says so', (tester, app) async {
    await openAccounts(app);

    await app.waitFor(find.text('No accounts yet'));
    app.server
      ..addAccount('Cash')
      ..change();
    await app.waitFor(find.text('Cash'));
    expect(find.text('No accounts yet'), findsNothing);
  });
}
