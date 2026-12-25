import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/pill.dart';
import 'package:vektor_app/src/ui/plan/plan_history_screen.dart';
import 'package:vektor_app/src/ui/savings/pot_screen.dart';
import 'package:vektor_app/src/ui/savings/savings_section.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' hide pickDay;
import 'savings_support.dart';

void main() {
  /// The views of [viewsOf] with 'Laptop' as [laptop].
  SavingsIds add(
    AppHarness app, {
    SavingsView Function(SavingsIds ids)? laptop,
  }) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(withForecast(feed), [
      ...viewsOf(ids).take(laptop == null ? 3 : 2),
      ?laptop?.call(ids),
    ]);

    return ids;
  }

  /// A transfer of 100 from the card: 60 for the laptop, 40 for the cushion.
  String transfer(AppHarness app, SavingsIds ids) {
    final server = app.server;
    final id = server.addTransaction(
      ids.card,
      -10000,
      at: '2026-12-20T10:00:00.000Z',
      on: '2026-12-20',
    );
    server.addTransfer(
      id,
      ToSavings([
        Split(SavingsTarget.goal(ids.laptop), euros(60)),
        Split(SavingsTarget.cushion, euros(40)),
      ]),
      otherAccountId: ids.pillow,
    );

    return id;
  }

  for (final (status, label, isCushion) in [
    (SavingsStatus.recovering, 'recovering', true),
    (SavingsStatus.full, 'full', true),
    (SavingsStatus.building, 'building', true),
    (SavingsStatus.notOnTrack, 'not on track', false),
    (SavingsStatus.reached, 'reached', false),
    (SavingsStatus.deadlinePassed, 'deadline passed', false),
    (SavingsStatus.building, null, false),
  ]) {
    testApp('S-12 the screen has the status of the list: $label', (
      tester,
      app,
    ) async {
      final ids = addSavings(app);
      final id = isCushion ? ids.cushion : ids.laptop;
      app.server.editFeed = (feed) => withSavings(withForecast(feed), [
        savingsOf(
          id,
          ids.pillow,
          isCushion: isCushion,
          accumulated: 400,
          status: status,
        ),
      ]);
      await openSavings(app);
      await openPot(app, isCushion ? 'Emergency cushion' : 'Laptop');

      final pill = find.descendant(
        of: find.byType(PotScreen),
        matching: find.byType(Pill),
      );
      expect(pill, label == null ? findsNothing : findsOneWidget);
      if (label != null) expect(tester.widget<Pill>(pill).label, label);
    });
  }

  testApp('S-7 the history has the transfers and the opening amount', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    app.server.addOpening(SavingsTarget.goal(ids.laptop), 24000);
    await openSavings(app);
    await openPot(app, 'Laptop');

    expect(find.text('As early as possible'), findsOneWidget);
    expect(find.text('Transfer from Card'), findsOneWidget);
    expect(find.text('Dec 20'), findsOneWidget);
    expect(find.text('+60.00'), findsOneWidget);
    expect(find.text('Opening amount'), findsOneWidget);
    expect(find.text('Dec 2'), findsOneWidget);
    expect(find.text('+240.00'), findsOneWidget);
    // Of the cushion.
    expect(find.text('+40.00'), findsNothing);
  });

  testApp('S-7c a pot that is not on track says why and what to change', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app);
    await openPot(app, 'Summer trip');

    expect(find.text('Not on track for Jul 1, 2027'), findsOneWidget);
    expect(
      find.text(
        'If income is cautious, 70.00 of the Mar 15, 2027 payout is left for '
        'this pot, and it needs 75.00.',
      ),
      findsOneWidget,
    );
    expect(find.text('Payouts left'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    // The day is asked first.
    await app.tap(find.text('Move the date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15').last);
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.waitFor(find.text('Edit the savings pot'));
    expect(find.text('Jul 15, 2027'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Reduce the amount'));
    await app.tap(find.text('Reduce the amount'));
    await app.waitFor(find.text('Edit the savings pot'));
    expect(
      tester
          .state<EditableTextState>(find.byType(EditableText).first)
          .widget
          .focusNode
          .hasFocus,
      isTrue,
    );
  });

  testApp('S-7d a passed deadline asks what to do next', (tester, app) async {
    final ids = addSavings(app);
    app.server
      ..addPlanVersion(
        Goal(
          name: 'Summer trip',
          accountId: ids.pillow,
          kind: GoalKind.byDate,
          target: euros(1200),
          date: LocalDate(2026, 12, 20),
        ),
        itemId: ids.trip,
      )
      ..editFeed = (feed) => withSavings(withForecast(feed), [
        savingsOf(
          ids.trip,
          ids.pillow,
          accumulated: 800,
          size: 1200,
          date: LocalDate(2026, 12, 20),
          payoutsLeft: 0,
          status: SavingsStatus.deadlinePassed,
        ),
      ]);
    await openSavings(app);
    await openPot(app, 'Summer trip');

    expect(
      find.text('Deadline passed, 800.00 of 1,200.00 reached'),
      findsOneWidget,
    );
    await app.tap(find.text('Continue as early as possible'));
    await app.waitFor(find.text('Edit the savings pot'));
    await type(app, {'With each payout': '100', 'Reason': 'No hurry'});
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    expect(payloadOf(app)['reason'], 'No hurry');
    expect(payloadOf(app)['data'], {
      'type': 'goal',
      'name': 'Summer trip',
      'accountId': ids.pillow,
      'kind': 'asap',
      'target': euros(1200).toJson(),
      'contribution': euros(100).toJson(),
    });
  });

  testApp('S-7b a reached goal and S-7f a full cushion say what goes on', (
    tester,
    app,
  ) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(withForecast(feed), [
      savingsOf(
        ids.cushion,
        ids.pillow,
        isCushion: true,
        accumulated: 3150,
        size: 3000,
        contribution: 250,
        deposited: 250,
        status: SavingsStatus.full,
      ),
      savingsOf(
        ids.laptop,
        ids.pillow,
        accumulated: 900,
        status: SavingsStatus.reached,
      ),
    ]);
    await openSavings(app);
    await openPot(app, 'Laptop');
    expect(
      find.text(
        'Contributions have stopped. The money waits for the purchase.',
      ),
      findsOneWidget,
    );
    expect(find.text('This period'), findsNothing);
    await app.tap(find.byIcon(Icons.chevron_left_rounded));
    await tester.pumpAndSettle();

    await openPot(app, 'Emergency cushion');
    expect(find.text('The cushion is full'), findsOneWidget);
    expect(find.text('250.00, set aside'), findsOneWidget);
  });

  testApp('S-7h a transfer is shared out again', (tester, app) async {
    final ids = add(app);
    final id = transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));

    expect(
      tester.widget<TextField>(app.field('Laptop')).controller!.text,
      '60.00',
    );
    await type(app, {'Laptop': '100'});
    expect(find.text('It is 40.00 more than the transfer.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await type(app, {'Emergency cushion': ''});
    await app.submit();
    await app.waitFor(find.text('The transfer is saved'));

    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': ToSavings([
        Split(SavingsTarget.goal(ids.laptop), euros(100)),
      ]).toJson(),
    });
    await app.waitFor(find.text('+100.00'));
  });

  testApp('a transfer is not for the savings after all', (tester, app) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    await app.tap(find.text('Just a transfer, not for savings'));
    await app.waitUntil(() => find.text('+60.00').evaluate().isEmpty);

    expect(payloadOf(app)['assignment'], const OwnTransfer().toJson());
    expect(payloadOf(app)['otherAccountId'], ids.pillow);
    await app.waitFor(find.text('Nothing has been set aside yet.'));
  });

  testApp('after a lost answer "just a transfer" is what is sent again', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    await type(app, {'Laptop': '70', 'Emergency cushion': '30'});
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Just a transfer, not for savings'));
    await app.waitFor(find.text('Try again'));
    app.clock.advance(const Duration(minutes: 7));
    app.server.change();
    await app.settle();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('The transfer is saved'));

    expect(app.server.applied, hasLength(1));
    expect(payloadOf(app)['assignment'], const OwnTransfer().toJson());
  });

  testApp('a transfer stays on its account when the pot has moved', (
    tester,
    app,
  ) async {
    late final String vault;
    final ids = add(
      app,
      laptop: (ids) => savingsOf(ids.laptop, vault, accumulated: 60),
    );
    vault = app.server.addAccount('Vault', type: 'savings');
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    await app.tap(find.text('Just a transfer, not for savings'));
    await app.waitUntil(() => find.text('+60.00').evaluate().isEmpty);

    expect(payloadOf(app)['otherAccountId'], ids.pillow);
  });

  testApp('money that is spent already cannot be shared out again', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    app.server.commandRefusal = (
      'savingsUsed',
      {
        'list': [ids.laptop],
      },
    );
    await type(app, {'Laptop': '20', 'Emergency cushion': '80'});
    await app.submit();

    await app.waitFor(
      find.text(
        'Laptop: the money has been spent already. First cancel that '
        'spending: it is in the history of the savings pot.',
      ),
    );
  });

  testApp('S-7h a refused split can be corrected and saved', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    app.server.commandRefusal = (
      'savingsUsed',
      {
        'list': [ids.laptop],
      },
    );
    await type(app, {'Laptop': '20', 'Emergency cushion': '80'});
    await app.submit();
    const refusal = 'These savings cannot be changed any more';
    await app.waitFor(find.text(refusal));
    expect(app.canSubmit, isFalse);

    app.server.commandRefusal = null;
    await type(app, {'Laptop': '60', 'Emergency cushion': '40'});

    expect(find.text(refusal), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Accumulated'));
    expect(payloadOf(app)['assignment'], {
      'type': 'toSavings',
      'splits': anything,
    });
  });

  testApp('a refusal of "just a transfer" stays until the parts change', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    app.server.commandRefusal = ('savingsUsed', const {});
    await app.tap(find.text('Just a transfer, not for savings'));
    const refusal = 'These savings cannot be changed any more';
    await app.waitFor(find.text(refusal));

    await type(app, {'Laptop': '20', 'Emergency cushion': '80'});

    expect(find.text(refusal), findsNothing);
  });

  testApp('a transfer is shared out on the account it went to', (
    tester,
    app,
  ) async {
    late final String vault;
    final ids = add(
      app,
      laptop: (ids) => savingsOf(ids.laptop, vault, accumulated: 60),
    );
    vault = app.server.addAccount('Vault', type: 'savings');
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));

    expect(find.text('Transfer to Pillow'), findsOneWidget);
    expect(app.field('Summer trip'), findsOneWidget);
  });

  for (final opening in [0, 24000]) {
    testApp('a pot without transfers is deleted, opening amount $opening', (
      tester,
      app,
    ) async {
      final ids = add(app);
      if (opening > 0) {
        app.server.addOpening(SavingsTarget.goal(ids.laptop), opening);
      }
      await openSavings(app);
      await openPot(app, 'Laptop');

      expect(
        find.text(
          'To correct the opening amount, delete this and add it again. That '
          'is possible until there is a change, a transfer or a new period.',
        ),
        opening > 0 ? findsOneWidget : findsNothing,
      );
      await app.tap(find.text('Delete the savings pot'));
      await app.waitFor(find.text('Delete the savings pot?'));
      expect(find.text('Undo'), findsNothing);
      expect(find.text('Undo the change?'), findsNothing);
      expect(
        find.text('240.00 stays on the account and is not set aside any more.'),
        opening > 0 ? findsOneWidget : findsNothing,
      );
      expect(find.widgetWithText(FilledButton, 'Delete'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.text('The savings pot is deleted'));
      await tester.pumpAndSettle();

      expect(payloadOf(app)['itemId'], ids.laptop);
      expect(find.byType(PotScreen), findsNothing);
      expect(find.byType(SavingsSection), findsOneWidget);
    });
  }

  testApp('a lost answer to the deletion of a pot leads back to the list', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Delete the savings pot'));
    await app.waitFor(find.text('Delete the savings pot?'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('The savings pot is deleted'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(PotScreen), findsNothing);
  });

  testApp('the cushion is deleted under its own name', (tester, app) async {
    add(app);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Delete the cushion'));

    await app.waitFor(find.text('Delete the cushion?'));
  });

  testApp('a pot that was changed says to undo the changes first', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.addPlanVersion(
      Goal(
        name: 'Laptop',
        accountId: ids.pillow,
        kind: GoalKind.asap,
        target: euros(1000),
        contribution: euros(100),
      ),
      itemId: ids.laptop,
      reason: 'Dearer',
    );
    await openSavings(app);
    await openPot(app, 'Laptop');

    expect(find.text('Delete the savings pot'), findsNothing);
    expect(find.textContaining('cannot be deleted'), findsNothing);
    expect(
      find.text('To delete this, first undo its changes in the plan history.'),
      findsOneWidget,
    );
    await app.tap(find.text('Plan history'));
    await app.waitFor(find.byType(PlanHistoryScreen));
  });

  testApp('a pot with transfers says that it cannot be deleted yet', (
    tester,
    app,
  ) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);

    for (final name in ['Laptop', 'Emergency cushion']) {
      await openPot(app, name);
      expect(
        find.text(
          'This cannot be deleted yet, and its opening amount cannot be '
          'corrected. It will come later.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('Only an empty savings pot can be closed for now.'),
        name == 'Laptop' ? findsOneWidget : findsNothing,
      );
      expect(find.text('Close the savings pot'), findsNothing);
      expect(find.textContaining('Delete the'), findsNothing);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
  });

  testApp('an empty cushion cannot be closed', (tester, app) async {
    final ids = add(app);
    transfer(app, ids);
    app.server.editFeed = (feed) => withSavings(withForecast(feed), [
      savingsOf(ids.cushion, ids.pillow, isCushion: true, accumulated: 0),
    ]);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.waitFor(find.textContaining('This cannot be deleted yet'));

    expect(find.text('Close the savings pot'), findsNothing);
  });

  testApp('the refusal of a change says why', (tester, app) async {
    final ids = add(app);
    transfer(app, ids);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    app.server.commandRefusal = ('notFound', const {});
    await type(app, {'Laptop': '100', 'Emergency cushion': ''});
    await app.submit();

    await app.waitFor(find.text('It is not in the plan any more'));
  });

  for (final locale in const [Locale('en'), Locale('ru')]) {
    testApp('a pot fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final ids = add(app);
      transfer(app, ids);
      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );
      await app.tap(find.text('Summer trip'));
      await app.waitFor(find.byIcon(Icons.chevron_left_rounded));
      await app.settle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });
  }
}
