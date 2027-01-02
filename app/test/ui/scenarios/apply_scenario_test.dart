import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';
import 'scenarios_support.dart';

void main() {
  const apply = 'Apply scenario';

  /// "Move" is on, its second change is not applicable.
  Future<String> openApply(AppHarness app) async {
    final ids = addPlan(app);
    final server = app.server;
    final id = server.addScenario('Move', [
      lessIncome(),
      PlanAmountChange(
        LocalDate(2027, 1, 15),
        itemId: ids.gym,
        amount: euros(0),
      ),
    ], isOn: true);
    server.editFeed = withScenarios(
      app,
      notApplicable: {
        id: [1],
      },
    );
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');
    await app.tap(find.text(apply));
    await app.waitFor(find.text('Apply scenario?'));

    return id;
  }

  Future<void> giveReason(AppHarness app) async {
    await app.tester.enterText(app.field('Reason'), ' Less work ');
    await app.tester.pump();
  }

  testApp('a scenario is applied with a reason, and is off after that', (
    tester,
    app,
  ) async {
    final id = await openApply(app);
    expect(find.text('Expected income, from Feb 15, 2027'), findsOneWidget);
    expect(find.textContaining('Gym'), findsNothing);
    expect(find.text('One change is ignored'), findsOneWidget);
    expect(find.text('Write the reason.'), findsOneWidget);
    expect(canPress(tester, apply), isFalse);

    await giveReason(app);
    await app.tap(find.text(apply));
    await app.waitFor(find.text('Scenarios do not change the plan'));

    expect(app.server.applied.single, containsPair('type', 'applyScenario'));
    expect(app.server.applied.single['payload'], {
      'id': id,
      'reason': 'Less work',
    });
    await app.waitUntil(
      () => !tester.widget<Switch>(find.byType(Switch)).value,
      reason: 'the scenario is off',
    );
    expect(find.text('Move'), findsOneWidget);
  });

  for (final (name, refusal, title) in [
    (
      'a scenario that is off',
      ('invalidPayload', const {'field': 'payload.id'}),
      'The scenario is off',
    ),
    (
      'a deleted scenario',
      ('notFound', const <String, Object?>{}),
      'The scenario is not there any more',
    ),
  ]) {
    testApp('$name is refused', (tester, app) async {
      await openApply(app);
      await giveReason(app);
      app.server.commandRefusal = refusal;
      await app.tap(find.text(apply));
      await app.waitFor(find.text(title));

      expect(find.text('Apply scenario?'), findsOneWidget);
      expect(app.server.scenarios.values.single['enabled'], isTrue);
    });
  }

  for (final isKnown in [true, false]) {
    testApp('a closed period: the change is named and can be corrected, '
        '${isKnown ? 'before a try' : 'after the refusal'}', (
      tester,
      app,
    ) async {
      addPlan(app);
      final from = LocalDate.parse(isKnown ? '2026-11-01' : '2026-12-01');
      final move = ExtraExpense(
        from,
        name: 'Movers',
        amount: euros(300),
        repeat: ExpenseRepeat.once,
      );
      final id = app.server.addScenario('Move', [
        lessIncome(),
        move,
      ], isOn: true);
      await app.show();
      await app.signIn();
      await openScenario(app, 'Move');
      await app.tap(find.text(apply));
      await app.waitFor(find.text('Apply scenario?'));
      await giveReason(app);
      expect(canPress(tester, apply), !isKnown);

      if (!isKnown) {
        // The next period has begun, and this device does not know of it.
        app.server.commandRefusal = ('closedPeriodsNotRewritten', const {});
        await app.tap(find.text(apply));
      }
      await app.waitFor(find.text('Closed periods are not rewritten'));
      expect(
        find.text(
          '“Movers, ${isKnown ? 'Nov 1' : 'Dec 1'}” begins in a closed '
          'period. Change or delete it in the scenario.',
        ),
        findsOneWidget,
      );
      expect(canPress(tester, apply), isFalse);
      // Another reason does not help.
      await tester.enterText(app.field('Reason'), 'Less work and a move');
      await tester.pump();
      expect(canPress(tester, apply), isFalse);

      app.server.commandRefusal = null;
      await app.tap(find.text('Open the change'));
      await app.waitFor(find.text('Delete the change'));
      expect(find.text('Movers'), findsOneWidget);
      await app.tap(find.text('Delete the change'));
      await app.waitFor(find.text('Save your changes first.'));
      await app.tap(find.text('Save'));
      await app.waitUntil(() => canPress(tester, apply));
      // It is saved: nothing is lost.
      expect(find.text('The scenario is saved'), findsOneWidget);

      await app.tap(find.text(apply));
      await app.waitFor(find.text('Apply scenario?'));
      expect(find.textContaining('Movers'), findsNothing);
      await app.tap(find.text(apply));
      await app.waitFor(find.text('Scenarios do not change the plan'));
      expect(app.server.applied.last['payload'], {
        'id': id,
        'reason': 'Less work and a move',
      });
    });
  }

  testApp('what another device has changed is looked at first', (
    tester,
    app,
  ) async {
    final id = await openApply(app);
    await giveReason(app);
    expect(canPress(tester, apply), isTrue);

    app.server
      ..addScenario('Move', [lessIncome(from: '2027-03-15')], id: id)
      ..editFeed = withScenarios(app)
      ..change();
    await app.waitFor(find.text('The scenario has changed, check the list'));
    expect(find.text('Expected income, from Mar 15, 2027'), findsOneWidget);
    expect(canPress(tester, apply), isFalse);

    await app.tap(find.text('The list is right'));
    expect(find.text('The scenario has changed, check the list'), findsNothing);
    expect(canPress(tester, apply), isTrue);

    app.server
      ..scenarios[id]!['enabled'] = false
      ..change();
    await app.waitFor(find.text('The scenario is off'));
    expect(find.textContaining('Expected income'), findsNothing);
    expect(canPress(tester, apply), isFalse);

    app.server.deleteScenario(id);
    await app.waitFor(find.textContaining('It was deleted on another'));
    expect(canPress(tester, apply), isFalse);
    expect(app.server.applied, isEmpty);
  });

  testApp('after a lost answer the same command is sent again', (
    tester,
    app,
  ) async {
    final id = await openApply(app);
    await giveReason(app);
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text(apply));
    await app.waitFor(find.byType(RefusalBlock));
    // It is applied, and this device gets to know that it is off.
    await app.settle();
    expect(app.server.scenarios[id]!['enabled'], isFalse);
    expect(canPress(tester, apply), isTrue);

    await app.tap(find.text(apply));
    await app.waitFor(find.text('Scenarios do not change the plan'));
    final sent = app.server.requests.where(
      (request) => request == 'POST /v1/commands',
    );
    expect(sent, hasLength(2));
    // With the same id: it is applied once.
    expect(app.server.applied, hasLength(1));
  });

  for (final isLost in [true, false]) {
    testApp('${isLost ? 'a lost answer' : 'a refusal'} after the screen was '
        'left changes nothing', (tester, app) async {
      await openApply(app);
      await giveReason(app);
      const command = 'POST /v1/commands';
      final answer = Completer<void>();
      var isAnswered = false;
      app.server
        ..commandRefusal = isLost ? null : ('notFound', const {})
        ..losesAnswerTo = isLost ? command : null
        ..beforeAnswer = (request) async {
          if (request != command) return;

          await answer.future;
          isAnswered = true;
        };
      await app.tap(find.text(apply));
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('Scenario'));
      expect(find.text('Apply scenario?'), findsNothing);

      answer.complete();
      await app.waitUntil(() => isAnswered);
      await app.settle();
      expect(tester.takeException(), isNull);
      expect(find.text('Scenario'), findsOneWidget);
    });
  }

  /// A scenario with a change in a closed period, which the screen has led to.
  Future<void> openClosed(AppHarness app) async {
    addPlan(app);
    app.server.addScenario('Move', [
      lessIncome(from: '2026-11-01'),
    ], isOn: true);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');
    await app.tap(find.text(apply));
    await app.tap(find.text('Open the change'));
    await app.waitFor(find.text('Delete the change'));
  }

  Future<void> savesAndCloses(AppHarness app) async {
    await app.tester.enterText(app.field('Name'), 'Move on');
    await app.tester.pump();
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('Scenarios do not change the plan'));
    await app.waitFor(find.text('Move on'));
  }

  testApp('the form closes when it is saved after the screen was left', (
    tester,
    app,
  ) async {
    await openClosed(app);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Scenario'));
    await app.tap(find.text(apply));
    await app.waitFor(find.text('Apply scenario?'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Scenario'));

    await savesAndCloses(app);
  });

  testApp('the form stays open only once for a corrected change', (
    tester,
    app,
  ) async {
    await openClosed(app);
    await app.tester.enterText(app.field('Usual income'), '2100');
    await app.tester.pump();
    await app.tap(find.text('Save the change'));
    await app.waitFor(find.text('Save your changes first.'));
    await app.tap(find.text('Save'));
    await app.waitUntil(() => canPress(tester, apply));
    expect(find.text('The scenario is saved'), findsOneWidget);

    await savesAndCloses(app);
  });

  testApp('only what is saved and on can be applied', (tester, app) async {
    addPlan(app);
    app.server
      ..addScenario('Move', [lessIncome()], isOn: true)
      ..addScenario('Rest', [lessIncome()]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Rest');
    expect(canPress(tester, apply), isFalse);
    expect(find.text('Turn the scenario on first.'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Scenarios do not change the plan'));

    await app.tap(find.bySemanticsLabel('Open “Move”'));
    await app.waitFor(find.text('Scenario'));
    expect(canPress(tester, apply), isTrue);
    await tester.enterText(app.field('Name'), 'Move on');
    await tester.pump();
    expect(canPress(tester, apply), isFalse);
    expect(find.text('Save your changes first.'), findsOneWidget);
  });

  testApp('a scenario is deleted after a question', (tester, app) async {
    addPlan(app);
    final id = app.server.addScenario('Move', [lessIncome()]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');
    await app.tap(find.text('Delete the scenario'));
    await app.waitFor(find.text('Delete the scenario?'));
    expect(find.text('The plan stays as it is'), findsOneWidget);
    expect(app.server.applied, isEmpty);

    await app.tap(find.text('Delete'));
    await app.waitFor(find.text('What happens if you work less?'));
    expect(app.server.applied.single['payload'], {'id': id});
  });
}
