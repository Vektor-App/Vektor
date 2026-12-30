import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip, Split;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/savings/archived_pots_screen.dart';
import 'package:vektor_app/src/ui/savings/pot_screen.dart';
import 'package:vektor_app/src/ui/savings/savings_section.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import 'savings_support.dart';

const _archive = 'Archive the savings pot';
const _delete = 'Delete the savings pot';
const _comesBackEmpty =
    'It can be restored later, but it starts from 0.00: the money does not '
    'come back.';

const _elsewhere =
    'Another device has restored this savings pot already. Its page says which '
    'account it is on';

void main() {
  /// The views of [viewsOf], also [more], without the goals that are out of the
  /// plan.
  SavingsIds add(
    AppHarness app, {
    List<SavingsView> Function(SavingsIds ids)? more,
  }) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(withForecast(feed), [
      for (final view in [...viewsOf(ids), ...?more?.call(ids)])
        if (!app.server.closedGoals.contains(view.itemId)) view,
    ]);

    return ids;
  }

  /// A transfer of 60 that came to the laptop.
  void deposit(AppHarness app, SavingsIds ids) => app.server.addTransfer(
    app.server.addTransaction(ids.card, -6000),
    ToSavings([Split(SavingsTarget.goal(ids.laptop), euros(60))]),
    otherAccountId: ids.pillow,
  );

  /// The two sides of a move, as the server writes them.
  void move(AppHarness app, String goalId, SavingsTarget? to, int minor) {
    for (final (target, amount) in [
      (SavingsTarget.goal(goalId), -minor),
      if (to != null) (to, minor),
    ]) {
      app.server.savingsEvents.add({
        'id':
            '00000000-0000-4000-a004-${'${app.server.savingsEvents.length}'.padLeft(12, '0')}',
        'target': target.toJson(),
        'kind': 'move',
        'amount': amount,
        'was': amount < 0 ? minor : 240000,
        'became': amount < 0 ? 0 : 240000 + minor,
        'reason': null,
        'recovery_date': null,
        'transaction_id': null,
        'at': '2026-12-24T11:59:59.990Z',
      });
    }
  }

  Object? payload(AppHarness app) => app.server.applied.last['payload'];

  Future<void> openArchive(AppHarness app) async {
    await app.tap(find.text('Archived'));
    await app.waitFor(find.byType(ArchivedPotsScreen));
    await app.settle();
  }

  testApp('S-26d: an archived pot asks where its money goes', (
    tester,
    app,
  ) async {
    final ids = add(app);
    deposit(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_archive));
    await app.waitFor(find.text('Archive the savings pot?'));

    expect(find.text('300.00 is in it'), findsOneWidget);
    expect(find.text('Where does the money go?'), findsOneWidget);
    expect(find.text('Choose where the money goes.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text(_comesBackEmpty), findsOneWidget);
    expect(find.widgetWithText(Chip, 'Laptop'), findsNothing);
    expect(find.widgetWithText(Chip, 'Summer trip'), findsOneWidget);

    await app.tap(find.widgetWithText(Chip, 'Release'));
    expect(
      find.text(
        'The money stays on its savings account and is not set aside for '
        'anything any more. “Can spend” does not change.',
      ),
      findsOneWidget,
    );
    await app.tap(find.widgetWithText(Chip, 'Emergency cushion'));
    expect(
      find.bySemanticsLabel('was 2,400.00, now 2,700.00'),
      findsOneWidget,
      reason: 'the cushion gets it',
    );
    await app.submit();
    await app.waitFor(find.text('The savings pot is in the archive'));
    await tester.pumpAndSettle();

    expect(payload(app), {
      'goalId': ids.laptop,
      'moveTo': {'kind': 'cushion'},
    });
    expect(find.byType(PotScreen), findsNothing);
    expect(find.byType(SavingsSection), findsOneWidget);
  });

  testApp('S-26d: a deleted pot asks for the place and the reason', (
    tester,
    app,
  ) async {
    final ids = add(app);
    deposit(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_delete));
    await app.waitFor(find.text('Delete the savings pot?'));
    await app.tap(find.widgetWithText(Chip, 'Summer trip'));
    expect(app.canSubmit, isFalse);
    expect(
      find.text(
        'Closed periods still show this savings pot. Its transactions stay in '
        'the history of the account, but can no longer be cancelled, edited or '
        'deleted.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'It cannot be restored. The deletion can only be undone in the plan '
        'history until the next period begins, and the money does not come '
        'back. If you may need the savings pot again, archive it instead.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Transfer rules'), findsNothing);
    expect(find.text(_comesBackEmpty), findsNothing);

    await tester.enterText(app.field('Reason'), 'Bought by the company');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('The savings pot is deleted'));

    expect(payload(app), {
      'itemId': ids.laptop,
      'effectiveFrom': '2026-12-24',
      'reason': 'Bought by the company',
      'moveTo': {'kind': 'goal', 'goalId': ids.trip},
    });
  });

  testApp('S-26e: a pot with a transfer rule says what becomes of it', (
    tester,
    app,
  ) async {
    final ids = add(app);
    deposit(app, ids);
    app.server.addRule(
      ids.pillow,
      5000,
      SavingsTarget.goal(ids.laptop),
      fromId: ids.card,
    );
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_archive));
    await app.waitFor(
      find.text('Transfer rules for it do nothing while it is in the archive.'),
    );
    expect(
      find.text(
        'Its transactions stay in the history of the account. While it is in '
        'the archive, they cannot be cancelled, edited or deleted. After it is '
        'restored, a transfer to it can be cancelled only when there is enough '
        'money in it.',
      ),
      findsOneWidget,
    );
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.text(_delete));
    await app.waitFor(find.text('Transfer rules for it stop working.'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await openPot(app, 'Summer trip');
    await app.tap(find.text(_archive));
    await app.waitFor(find.text('Archive the savings pot?'));

    expect(find.textContaining('Transfer rules'), findsNothing);
  });

  testApp('money that goes to another account has to be moved in the bank', (
    tester,
    app,
  ) async {
    late final String vault;
    final ids = add(
      app,
      more: (_) => [
        savingsOf(
          app.server.planVersions.last['item_id']! as String,
          vault,
          accumulated: 20,
        ),
      ],
    );
    vault = app.server.addAccount('Vault', type: 'savings');
    app.server.addPlanVersion(
      Goal(
        name: 'Bike',
        accountId: vault,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(0),
      ),
    );
    deposit(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_archive));
    const hint =
        'The money itself is still on Pillow. Transfer it to Vault in your '
        'bank.';
    await app.tap(find.widgetWithText(Chip, 'Summer trip'));
    expect(find.text(hint), findsNothing);
    await app.tap(find.widgetWithText(Chip, 'Bike'));

    expect(find.text(hint), findsOneWidget);
  });

  testApp('a lost answer to the archiving shows that it is done', (
    tester,
    app,
  ) async {
    final ids = add(app);
    deposit(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text(_archive));
    await app.tap(find.widgetWithText(Chip, 'Release'));
    await tester.pumpAndSettle();
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('The savings pot is in the archive'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(PotScreen), findsNothing);
  });

  testApp('AC-111: both histories say where the money went', (
    tester,
    app,
  ) async {
    final ids = add(app);
    move(app, ids.laptop, SavingsTarget.cushion, 30000);
    move(app, ids.trip, null, 10000);
    app.server.savingsEvents.last['at'] = '2026-12-23T12:00:00.000Z';
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    const moved =
        'Transfer of the accumulated amount: Laptop to Emergency cushion';

    expect(find.text(moved), findsOneWidget);
    expect(find.text('+300.00'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await openPot(app, 'Laptop');
    expect(find.text(moved), findsOneWidget);
    expect(find.text('-300.00'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await openPot(app, 'Summer trip');
    expect(find.text('Not set aside any more'), findsOneWidget);
  });

  testApp('S-26e: an archived pot says where its money is, and comes back', (
    tester,
    app,
  ) async {
    final ids = add(app);
    move(app, ids.laptop, SavingsTarget.cushion, 30000);
    app.server.archiveGoal(ids.laptop);
    await openSavings(app);
    expect(find.text('Laptop'), findsNothing);
    expect(find.text('1 savings pot'), findsOneWidget);
    await openArchive(app);

    expect(
      find.text('Archived on Dec 24\n300.00 went to Emergency cushion'),
      findsOneWidget,
    );
    expect(find.textContaining('starts from 0.00'), findsOneWidget);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Restore'));
    expect(app.server.applied, isEmpty);
    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );

    app.server.commandRefusal = ('notFound', const {});
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text(_elsewhere));
    app.server.commandRefusal = null;
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('The savings pot is back, with 0.00 in it'));
    expect(payload(app), {'kind': 'goal', 'id': ids.laptop});
    await app.waitFor(find.text('The archive is empty'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Laptop'));
    expect(find.text('Archived'), findsNothing);
  });

  testApp('a pot of an account that is gone is restored on another one', (
    tester,
    app,
  ) async {
    final ids = add(app);
    final vault = app.server.addAccount('Vault', type: 'savings');
    app.server
      ..archiveGoal(ids.laptop)
      ..archiveAccount(ids.pillow);
    await openSavings(app);
    await openArchive(app);
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('Restore the savings pot?'));
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Choose'));
    await app.tap(find.text('Vault'));
    await app.submit();
    await app.waitFor(find.byType(ArchivedPotsScreen));

    expect(payload(app), {
      'kind': 'goal',
      'id': ids.laptop,
      'accountId': vault,
    });
  });

  testApp('a pot that another device has restored says on which account', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.addAccount('Vault', type: 'savings');
    final safe = app.server.addAccount('Safe', type: 'savings');
    app.server
      ..archiveGoal(ids.laptop)
      ..archiveAccount(ids.pillow);
    await openSavings(app);
    await openArchive(app);
    await app.tap(find.text('Restore'));
    await app.tap(find.text('Choose'));
    await app.tap(find.text('Vault'));
    app.server.commandRefusal = ('notFound', const {});
    await app.submit();
    await app.waitFor(find.text(_elsewhere));
    app.server
      ..closedGoals.remove(ids.laptop)
      ..archivedGoals.remove(ids.laptop)
      ..addPlanVersion(
        Goal(
          name: 'Laptop',
          accountId: safe,
          kind: GoalKind.asap,
          target: euros(900),
          contribution: euros(100),
        ),
        from: '2026-12-24',
        itemId: ids.laptop,
      )
      ..change();

    await app.waitFor(
      find.text('The savings pot is back, on the account Safe'),
    );
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.byType(ArchivedPotsScreen));
  });

  testApp('without a savings account the archive offers to add one', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server
      ..archiveGoal(ids.laptop)
      ..archiveGoal(ids.trip)
      ..archiveAccount(ids.pillow);
    await openSavings(app);
    await openArchive(app);

    expect(find.text('Restore'), findsNothing);
    expect(find.text('Create a savings account'), findsNWidgets(2));
  });

  for (final locale in const [Locale('en'), Locale('ru')]) {
    testApp('the archive of pots fits a small phone with large letters: '
        '$locale', (tester, app) async {
      await loadNunito(tester);
      final ids = add(app);
      move(app, ids.laptop, SavingsTarget.cushion, 30000);
      deposit(app, ids);
      final isRussian = locale.languageCode == 'ru';
      Future<void> check(String place) async {
        await app.settle();
        expect(tester.takeException(), isNull, reason: place);
        expect(brokenWords(tester), isEmpty, reason: place);
      }

      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 640),
        textScale: 2,
      );
      await app.tap(find.text('Laptop'));
      await app.tap(
        find.text(isRussian ? 'Удалить копилку' : 'Delete the savings pot'),
      );
      await app.waitFor(find.byType(Chip));
      await app.tap(
        find.widgetWithText(
          Chip,
          isRussian ? 'Подушка безопасности' : 'Emergency cushion',
        ),
      );
      await check('the deletion');
      await app.tap(find.byTooltip(isRussian ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip(isRussian ? 'Назад' : 'Back'));
      await tester.pumpAndSettle();
      app.server.archiveGoal(ids.laptop);
      await app.tap(find.text(isRussian ? 'Архив' : 'Archived'));
      await app.waitFor(find.byType(ArchivedPotsScreen));
      await check('the archive');
    });
  }
}
