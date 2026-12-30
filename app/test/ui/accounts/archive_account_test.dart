import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/accounts/archive_account_screen.dart';
import 'package:vektor_app/src/ui/accounts/archived_accounts_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';

const _title = 'Archive the account?';
const _history =
    'The history stays, and so does what waits in the review. The account can '
    'be restored.';

void main() {
  Future<void> openAccounts(
    AppHarness app, {
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    final isRussian = locale.languageCode == 'ru';
    await app.show(locale: locale, size: size, textScale: textScale);
    await app.signIn();
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    final accounts = find.text(isRussian ? 'Счета' : 'Accounts');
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
    expect(find.textContaining('There is no other account'), findsOneWidget);
    expect(find.text('Add an account'), findsOneWidget);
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

  for (final locale in const [Locale('en'), Locale('ru')]) {
    testApp('the archive of accounts fits a small phone with large letters: '
        '$locale', (tester, app) async {
      await loadNunito(tester);
      final isRussian = locale.languageCode == 'ru';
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
      await app.waitFor(find.textContaining(isRussian ? '567,00' : '567.00'));
      await check('the question');
      await app.tap(find.byTooltip(isRussian ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();
      await app.tap(find.text(isRussian ? 'Архив' : 'Archived'));
      await app.waitFor(find.byType(ArchivedAccountsScreen));
      await check('the archive');
      await app.tap(find.text('Old card'));
      await app.waitFor(find.byType(HistoryScreen));
      await check('the history');
    });
  }
}
