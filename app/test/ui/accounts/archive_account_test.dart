import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/accounts/archive_account_screen.dart';
import 'package:vektor_app/src/ui/accounts/archived_accounts_screen.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import '../../support/broken_words.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';

const _title = 'Archive the account?';
const _history =
    'The history stays. You can still answer what waits in the review, but the '
    'answers count only when the account is restored.';

void main() {
  Future<void> openAccounts(
    AppHarness app, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final texts = lookupAppLocalizations(locale);
    await app.show(locale: locale, size: size, textScale: textScale);
    await app.signIn();
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    final accounts = find.text(texts.accounts);
    await app.waitFor(accounts);
    await app.tap(accounts);
    await app.waitFor(find.byType(AccountsScreen));
  }

  Future<void> openArchiving(AppHarness app, String name) async {
    await openAccounts(app);
    await app.tap(find.byTooltip('Archive $name'));
    await app.waitFor(find.byType(ArchiveAccountScreen));
    await app.waitFor(find.text(_title));
    await app.settle();
  }

  /// With one transaction, so it cannot be deleted.
  String addUsed(AppHarness app, String name, int minor) {
    final id = app.server.addAccount(name, minor: minor);
    app.server.addTransaction(id, -500);

    return id;
  }

  Object? payload(AppHarness app) => app.server.applied.last['payload'];

  testApp(
    'S-26: archiving says what changes, the account goes to the archive',
    (tester, app) async {
      app.server.addAccount('Card', minor: 80000);
      final second = addUsed(app, 'Second card', 12000);
      app.server.addSource(
        'com.bank',
        deviceId: annaDevice,
        appLabel: 'My bank',
        accountId: second,
      );
      await openArchiving(app, 'Second card');

      expect(find.text('120.00'), findsOneWidget);
      expect(
        find.text('The balance 120.00 will no longer be counted'),
        findsOneWidget,
      );
      await expectTogether(
        tester,
        '120.00',
        'The balance 120.00 will no longer be counted',
      );
      expect(
        find.text('“Can spend” and the forecast become lower by 120.00.'),
        findsOneWidget,
      );
      expect(find.text(_history), findsOneWidget);
      expect(
        find.text(
          'New notifications of My bank will wait in the review until you '
          'choose another account for them.',
        ),
        findsOneWidget,
      );

      await app.tap(find.text('Keep'));
      await app.waitFor(find.byTooltip('Archive Second card'));
      expect(app.server.applied, isEmpty);
      await app.tap(find.byTooltip('Archive Second card'));
      await app.waitFor(find.text(_history));
      await app.submit();
      await app.waitFor(find.text('The account is in the archive'));

      expect(payload(app), {'accountId': second, 'balanceConfirmed': true});
      await tester.pumpAndSettle();
      expect(find.text('Second card'), findsNothing);
      expect(find.text('1 account'), findsOneWidget);
    },
  );

  testApp('S-26g: an account without transactions is deleted, one with them is '
      'archived', (tester, app) async {
    app.server.addAccount('Card', minor: 100);
    addUsed(app, 'Cash', 0);
    await openAccounts(app);
    await app.waitFor(find.byTooltip('Archive Cash'));

    expect(find.byTooltip('Delete Cash'), findsNothing);
    expect(find.byTooltip('Archive Card'), findsNothing);

    // Another device has recorded something on it.
    await app.tap(find.byTooltip('Delete Card'));
    await tester.pumpAndSettle();
    app.server.commandRefusal = ('accountHasTransactions', const {});
    await app.submit();
    await app.tap(find.text('Archive the account'));
    await app.waitFor(find.byType(ArchiveAccountScreen));
    await tester.pumpAndSettle();
    app.server.commandRefusal = null;
    await app.submit();
    await app.waitFor(find.byType(AccountsScreen));
  });

  testApp('AC-161: what to change first is there before a try, and opens', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final cash = addUsed(app, 'Cash', 12000);
    final pillow = app.server.addAccount('Pillow', type: 'savings');
    final rent = app.server.addPlanVersion(
      MandatoryPayment(
        name: 'Rent',
        amount: euros(300),
        frequency: EveryPeriod(28),
        accountId: cash,
      ),
    );
    app.server
      ..addPlanVersion(IncomeSchedule(day: 15, accountId: cash))
      ..addPlanVersion(ReserveAccount(cash))
      ..addRule(pillow, 5000, SavingsTarget.cushion, fromId: cash);
    await openArchiving(app, 'Cash');

    expect(find.text('This account cannot be archived yet'), findsOneWidget);
    for (final use in [
      'Rent',
      'Payout day',
      'Contingency reserve',
      'Transfer rules',
    ]) {
      expect(find.text(use), findsOneWidget, reason: use);
    }
    expect(find.text('50.00 for Emergency cushion'), findsOneWidget);
    expect(find.text('Archive'), findsNothing);

    await app.tap(find.text('Rent'));
    await app.waitFor(find.text('Cash'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Moved to the card one by one: the question comes by itself.
    final card = app.server.accounts.keys.first;
    app.server
      ..addPlanVersion(
        MandatoryPayment(
          name: 'Rent',
          amount: euros(300),
          frequency: EveryPeriod(28),
          accountId: card,
        ),
        itemId: rent,
      )
      ..change();
    await app.waitUntil(() => find.text('Rent').evaluate().isEmpty);
    expect(find.text('Payout day'), findsOneWidget);
    await app.tap(find.text('Back to the account'));
    await app.waitFor(find.byTooltip('Archive Cash'));
  });

  testApp('S-26a: pots of the only savings account ask for another one', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final pillow = app.server.addAccount('Pillow', type: 'savings');
    app.server
      ..addTransaction(pillow, 500)
      ..addPlanVersion(
        Goal(
          name: 'Laptop',
          accountId: pillow,
          kind: GoalKind.asap,
          target: euros(900),
          contribution: euros(100),
        ),
      );
    await openArchiving(app, 'Pillow');

    expect(find.text('Laptop'), findsOneWidget);
    expect(
      find.text(
        'Change these first. There is no other account of this type to choose '
        'for them: add one. Transfer rules can also be deleted, and savings '
        'pots archived.',
      ),
      findsOneWidget,
    );
    expect(find.text('Add an account'), findsOneWidget);
  });

  for (final isCushion in [false, true]) {
    testApp(
      'a ${isCushion ? 'cushion' : 'pot'} leaves the account at once, and one '
      'that is to leave later says so',
      (tester, app) async {
        app.server.addAccount('Card', minor: 80000);
        final pillow = app.server.addAccount('Pillow', type: 'savings');
        final vault = app.server.addAccount('Vault', type: 'savings');
        app.server.addTransaction(pillow, 500);
        PlanItemData pot(String accountId, num size) => isCushion
            ? Cushion(
                accountId: accountId,
                size: euros(size),
                contribution: euros(100),
              )
            : Goal(
                name: 'Laptop',
                accountId: accountId,
                kind: GoalKind.asap,
                target: euros(size),
                contribution: euros(100),
              );
        final id = app.server.addPlanVersion(pot(pillow, 900));
        app.server
          ..addPlanVersion(pot(vault, 1000), from: '2027-01-15', itemId: id)
          ..editFeed = (feed) => withSavings(withForecast(feed), [
            savingsOf(id, pillow, isCushion: isCushion, accumulated: 300),
          ]);
        await openArchiving(app, 'Pillow');

        expect(
          find.textContaining('moves to another account on Jan 15'),
          findsOneWidget,
        );
        await app.tap(find.text(isCushion ? 'Emergency cushion' : 'Laptop'));
        await app.waitFor(find.text('Accumulated'));
        await app.settle();
        await app.tap(find.text('Edit'));
        await app.waitFor(find.byType(AmountField));
        // What is planned for later stays later.
        expect(find.text('900.00'), findsOneWidget);
        await app.tap(find.text('Pillow'));
        await app.tap(find.text('Vault'));
        await tester.enterText(app.field('Reason'), 'Another bank');
        await tester.pump();
        await app.submit();
        await app.waitFor(find.text('The plan is saved'));

        final {'effectiveFrom': from, 'data': data as Map} =
            payload(app)! as Map;
        expect(from, '2026-12-24');
        expect(data['accountId'], vault);
        await app.tap(find.byTooltip('Back'));
        await app.waitFor(find.text(_history));
      },
    );
  }

  testApp('while a payout is late, the plan before it holds the account', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card', minor: 80000);
    final cash = addUsed(app, 'Cash', 12000);
    MandatoryPayment rent(String accountId) => MandatoryPayment(
      name: 'Rent',
      amount: euros(300),
      frequency: EveryPeriod(28),
      accountId: accountId,
    );
    final id = app.server.addPlanVersion(rent(cash));
    app.server
      ..addPlanVersion(rent(card), from: '2026-12-15', itemId: id)
      ..editFeed = (feed) => withForecast(feed, delayed: true);
    await openArchiving(app, 'Cash');

    expect(
      find.text('mandatory payment\nmoves to another account on Dec 15'),
      findsOneWidget,
    );
  });

  testApp('what the holds change is said before archiving and restoring', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final cash = addUsed(app, 'Cash', 8000);
    final empty = addUsed(app, 'Empty', 0);
    app.server.besides
      ..[cash] = -4000
      ..[empty] = 1500;
    await openArchiving(app, 'Cash');

    expect(
      find.text(
        'Together with the holds on this account: “Can spend” and the forecast '
        'become lower by 120.00.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Keep'));
    await app.tap(find.byTooltip('Archive Empty'));
    await app.waitFor(
      find.text('Holds on this account will no longer be counted'),
    );
    expect(
      find.text('“Can spend” and the forecast become higher by 15.00.'),
      findsOneWidget,
    );
    await app.tap(find.text('Keep'));
    app.server.archiveAccount(cash);
    await app.tap(find.text('Archived'));
    await app.waitFor(find.byType(ArchivedAccountsScreen));
    await app.settle();

    expect(
      find.text(
        'If you restore it: “Can spend” and the forecast become higher by '
        '40.00.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('This also counts its holds'), findsOneWidget);
  });

  for (final (besides, archived, restored) in [
    (-8000, 'become lower by 160.00.', 'does not change.'),
    (3000, 'become lower by 50.00.', 'become higher by 110.00.'),
    (8000, 'does not change.', 'become higher by 160.00.'),
    (12000, 'become higher by 40.00.', 'become higher by 200.00.'),
    (-20000, 'become lower by 280.00.', 'become lower by 120.00.'),
  ]) {
    testApp('holds of $besides on 80.00: the text has the sign of all', (
      tester,
      app,
    ) async {
      String effect(String end) => end.startsWith('does')
          ? '“Can spend” $end'
          : '“Can spend” and the forecast $end';
      app.server.addAccount('Card', minor: 80000);
      final cash = addUsed(app, 'Cash', 8000);
      app.server.besides[cash] = besides;
      await openArchiving(app, 'Cash');
      expect(
        find.text(
          'Together with the holds on this account: ${effect(archived)}',
        ),
        findsOneWidget,
      );
      await app.tap(find.text('Keep'));

      app.server.archiveAccount(cash);
      await app.tap(find.text('Archived'));
      await app.waitFor(find.byType(ArchivedAccountsScreen));
      await app.settle();
      final lines = [
        find.text('If you restore it: ${effect(restored)}'),
        find.text(
          'This also counts its holds and your answers since it was archived.',
        ),
      ];
      expect(lines[0], findsOneWidget);
      expect(lines[1], findsOneWidget);

      // The history says the same.
      await app.tap(find.text('Cash'));
      await app.waitFor(find.byType(HistoryScreen));
      await app.settle();
      expect(lines[0], findsOneWidget);
      expect(lines[1], findsOneWidget);
    });
  }

  testApp('an account in the second currency is not in the plan', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final dollars = addUsed(app, 'Dollars', 12000);
    app.server.accounts[dollars]!['currency_role'] = 'second';
    app.server.turnOnSecond(currency: 'USD');
    await openArchiving(app, 'Dollars');

    expect(find.text('“Can spend” does not change.'), findsOneWidget);
    await app.tap(find.text('Keep'));
    // The only one that the plan counts.
    await app.waitFor(find.byTooltip('Delete Card'));
    app.server.addTransaction(app.server.accounts.keys.first, -100);
    app.server.change();
    await app.waitFor(find.byTooltip('Archive Card'));
    await app.tap(find.byTooltip('Archive Card'));
    await app.waitFor(find.byType(ArchiveAccountScreen));
    expect(
      find.textContaining('There is no other everyday account'),
      findsOneWidget,
    );
  });

  testApp('an archived pot does not keep its account', (tester, app) async {
    app.server.addAccount('Card', minor: 80000);
    final pillow = app.server.addAccount('Pillow', type: 'savings', minor: 700);
    app.server.addTransaction(pillow, 500);
    final laptop = app.server.addPlanVersion(
      Goal(
        name: 'Laptop',
        accountId: pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    );
    app.server.archiveGoal(laptop);
    await openArchiving(app, 'Pillow');

    expect(find.text('Laptop'), findsNothing);
    expect(find.text('“Can spend” does not change.'), findsOneWidget);
    expect(app.canSubmit, isTrue);
  });

  testApp('the last everyday account with a debt', (tester, app) async {
    addUsed(app, 'Card', -4500);
    await openArchiving(app, 'Card');

    expect(
      find.text('“Can spend” and the forecast become higher by 45.00.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('There is no other everyday account'),
      findsOneWidget,
    );
  });

  testApp('a balance that only the server knows is asked about', (
    tester,
    app,
  ) async {
    addUsed(app, 'Card', 80000);
    app.server.hasFeed = false;
    await openArchiving(app, 'Card');
    expect(find.textContaining('no longer be counted'), findsNothing);

    app.server.commandRefusal = (
      'balanceNotZero',
      {
        'amount': {'minor': 7000, 'currency': 'EUR'},
      },
    );
    await app.submit();
    await app.waitFor(find.text('The balance 70.00 will no longer be counted'));
    expect(app.canSubmit, isTrue);
    app.server.commandRefusal = null;
    await app.submit();
    await app.waitFor(find.text('The account is in the archive'));

    expect(payload(app), containsPair('balanceConfirmed', true));
  });

  testApp('after a refusal a newer balance is shown', (tester, app) async {
    final card = addUsed(app, 'Card', 0);
    await openArchiving(app, 'Card');
    app.server.commandRefusal = (
      'balanceNotZero',
      {
        'amount': {'minor': 7000, 'currency': 'EUR'},
      },
    );
    await app.submit();
    await app.waitFor(find.text('The balance 70.00 will no longer be counted'));

    app.server
      ..balances[card] = 9000
      ..change();
    await app.waitFor(find.text('The balance 90.00 will no longer be counted'));
    expect(find.textContaining('70.00'), findsNothing);
  });

  testApp('without a connection archiving waits for it', (tester, app) async {
    addUsed(app, 'Card', 80000);
    await openArchiving(app, 'Card');
    await app.goOffline();
    await app.submit();
    await app.waitFor(find.text('Server connection needed'));
    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );

    await app.submit();
    await app.waitFor(find.text('The account is in the archive'));
  });

  testApp('S-26e: an archived account is restored with one press', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final old = addUsed(app, 'Old card', 12000);
    app.server.archiveAccount(old);
    await openAccounts(app);
    await app.tap(find.text('Archived'));
    await app.waitFor(find.byType(ArchivedAccountsScreen));
    await app.settle();

    expect(find.text('Archived on Dec 24'), findsOneWidget);
    expect(find.text('120.00'), findsOneWidget);
    expect(
      find.text(
        'If you restore it: “Can spend” and the forecast become higher by '
        '120.00.',
      ),
      findsOneWidget,
    );
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Restore'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.waitFor(find.text('The archive is empty'));

    expect(payload(app), {'kind': 'account', 'id': old});
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Old card'));
  });

  testApp('AC-47: the history of an archived account and the way back', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    final old = addUsed(app, 'Old card', 12000);
    app.server.archiveAccount(old);
    await openAccounts(app);
    await app.tap(find.text('Archived'));
    await app.tap(find.text('Old card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.settle();

    expect(find.text('-5.00'), findsOneWidget);
    expect(find.text('Archived on Dec 24'), findsOneWidget);
    expect(find.text('Not part of any calculation'), findsOneWidget);
    expect(
      find.text(
        'The history stays. The last balance was 120.00, it counts again when '
        'you restore the account.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Restore the account'));
    await app.waitFor(find.text('The account is back. Check its balance'));
    await app.waitFor(find.text('Enter a balance'));

    expect(find.text('Not part of any calculation'), findsNothing);
    expect(find.text('everyday'), findsOneWidget);
  });

  testApp('a refused restoring says so and can be tried again', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    app.server.archiveAccount(addUsed(app, 'Old card', 0));
    await openAccounts(app);
    await app.tap(find.text('Archived'));
    app.server.commandRefusal = ('serverUnavailable', const {});
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('Server unavailable'));
    app.server.commandRefusal = null;
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The account is back. Check its balance'));

    expect(find.text('The archive is empty'), findsOneWidget);
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('the archive of accounts fits a small phone with large letters: '
        '$locale', (tester, app) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(locale);
      Future<void> check(String place) async {
        await app.settle();
        expect(tester.takeException(), isNull, reason: place);
        expect(brokenWords(tester), isEmpty, reason: place);
      }

      final card = app.server.addAccount('Card', minor: 80000);
      final cash = addUsed(app, 'Cash', 123456700);
      final old = addUsed(app, 'Old card', 12000);
      app.server.archiveAccount(old);
      final reserve = app.server.addPlanVersion(ReserveAccount(cash));
      await openAccounts(
        app,
        locale: locale,
        size: const Size(320, 640),
        textScale: 2,
      );
      final open = find.byIcon(Icons.archive_outlined);
      await app.tap(open);
      await app.waitFor(find.byType(ArchiveAccountScreen));
      await check('what to change first');
      app.server
        ..addPlanVersion(ReserveAccount(card), itemId: reserve)
        ..change();
      await app.waitFor(find.textContaining(RegExp('567[.,]00')));
      await check('the question');
      await app.tap(find.byTooltip(texts.back));
      await tester.pumpAndSettle();
      await app.tap(find.text(texts.archive));
      await app.waitFor(find.byType(ArchivedAccountsScreen));
      await check('the archive');
      await app.tap(find.text('Old card'));
      await app.waitFor(find.byType(HistoryScreen));
      await check('the history');
    });
  }
}
