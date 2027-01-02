import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';
import 'scenarios_support.dart';

void main() {
  const add = 'Add the change';

  /// A new scenario with a name, and the form of this [kind] of a change.
  Future<void> openKind(AppHarness app, String kind) async {
    await app.show();
    await app.signIn();
    await openScenarios(app);
    await app.tap(find.text('New scenario'));
    await app.waitFor(find.text('Save and show in the feed'));
    await app.tester.enterText(app.field('Name'), 'Move');
    await app.tester.pump();
    expect(find.text('Add a change.'), findsOneWidget);
    await app.tap(find.text('Add a change'));
    await app.waitFor(find.text('What changes?'));
    await app.tap(find.text(kind));
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text(add));
    expect(canPress(app.tester, add), isFalse);
  }

  Future<void> type(AppHarness app, String label, String text) async {
    await app.tester.enterText(app.field(label), text);
    await app.tester.pump();
  }

  /// Adds the change and saves the scenario: [change] is sent.
  Future<void> saves(AppHarness app, ScenarioChange change) async {
    await app.tap(find.text(add));
    await app.waitFor(find.text('Save'));
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('The scenario is saved'));

    // It is not turned on.
    expect(app.server.applied.single['payload'], {
      'name': 'Move',
      'changes': [change.toJson()],
    });
  }

  final next = LocalDate(2027, 1, 15);

  testApp('a change of the income begins with that of the plan', (
    tester,
    app,
  ) async {
    addPlan(app);
    await openKind(app, 'Expected income');
    expect(find.text('2800.00'), findsOneWidget);
    expect(find.text('2400.00'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await type(app, 'Usual income', '2500');
    await type(app, 'Cautious income', '2000');

    await saves(
      app,
      IncomeChange(
        next,
        usual: IncomeAmount(euros(2500)),
        cautious: IncomeAmount(euros(2000)),
      ),
    );
  });

  testApp('a change to no income at all', (tester, app) async {
    addPlan(app);
    await openKind(app, 'Expected income');
    await app.tap(find.text('No income'));
    expect(find.byType(TextField), findsNothing);

    await saves(
      app,
      IncomeChange(
        next,
        usual: IncomeAmount(euros(0)),
        cautious: IncomeAmount(euros(0)),
      ),
    );
  });

  testApp('an extra expense needs an amount and a name', (tester, app) async {
    addPlan(app);
    await openKind(app, 'Extra expense');
    await type(app, 'Amount', '0');
    expect(find.text('Enter the amount.'), findsOneWidget);
    await type(app, 'Amount', '300');
    expect(canPress(tester, add), isFalse);
    await type(app, 'Name', 'Movers');
    await app.tap(find.text('Only once'));

    await saves(
      app,
      ExtraExpense(
        next,
        name: 'Movers',
        amount: euros(300),
        repeat: ExpenseRepeat.once,
      ),
    );
  });

  testApp('a contribution can become 0, but not what it is', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    await openKind(app, 'Contribution');
    await type(app, 'With each payout', '100');
    expect(find.text('Choose what to set it aside for.'), findsOneWidget);
    await app.tap(find.text('Laptop'));
    expect(find.text('100.00 in the plan'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    await type(app, 'With each payout', '0');

    await saves(
      app,
      ContributionChange(
        next,
        target: SavingsTarget.goal(ids.laptop),
        amount: euros(0),
      ),
    );
  });

  testApp('another amount of a payment of the plan', (tester, app) async {
    final ids = addPlan(app);
    await openKind(app, 'Something in the plan');
    expect(find.text('Choose what changes.'), findsOneWidget);
    await app.tap(find.text('Choose'));
    await app.waitFor(find.text('Rent'));
    // It is deleted from the plan.
    expect(find.text('Gym'), findsNothing);
    await app.tap(find.text('Rent'));
    await app.waitFor(find.text('Rent, 780.00'));
    await type(app, 'Becomes', '950');

    await saves(
      app,
      PlanAmountChange(next, itemId: ids.rent, amount: euros(950)),
    );
  });

  testApp('a change is edited and deleted', (tester, app) async {
    final ids = addPlan(app);
    final rent = PlanAmountChange(next, itemId: ids.rent, amount: euros(950));
    final id = app.server.addScenario('Move', [lessIncome(), rent]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');

    await app.tap(find.text('Rent, from Jan 15, 2027'));
    await app.waitFor(find.text('Save the change'));
    await type(app, 'Becomes', '990');
    await app.tap(find.text('Save the change'));
    await app.waitFor(find.textContaining('990.00'));
    await app.tap(find.text('Expected income, from Feb 15, 2027'));
    await app.waitFor(find.text('Delete the change'));
    await app.tap(find.text('Delete the change'));
    await app.waitUntil(
      () => find.textContaining('Expected income').evaluate().isEmpty,
    );
    await app.waitFor(find.text('Save'));
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('The scenario is saved'));

    expect(app.server.applied.single['payload'], {
      'id': id,
      'name': 'Move',
      'changes': [
        PlanAmountChange(next, itemId: ids.rent, amount: euros(990)).toJson(),
      ],
    });
  });

  testApp('leaving with unsaved changes asks first', (tester, app) async {
    addPlan(app);
    app.server.addScenario('Move', [lessIncome()]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');
    Future<void> back() => app.tap(find.byTooltip('Back'));

    // Nothing is lost.
    await back();
    await app.waitFor(find.text('Scenarios do not change the plan'));
    await app.tap(find.bySemanticsLabel('Open “Move”'));
    await app.waitFor(find.text('Scenario'));

    await type(app, 'Name', 'Move on');
    await back();
    await app.waitFor(find.text('Your changes will not be saved'));
    expect(find.text('The scenario stays as it was.'), findsOneWidget);
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text('Move on'));
    await back();
    await app.tap(find.text('Leave'));
    await app.waitFor(find.text('Scenarios do not change the plan'));

    expect(find.text('Move'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });

  testApp('a scenario has at most 20 changes', (tester, app) async {
    addPlan(app);
    app.server.addScenario('Move', [
      for (var i = 0; i < maxScenarioChanges; i++)
        ExtraExpense(
          next,
          name: 'Thing $i',
          amount: euros(1),
          repeat: ExpenseRepeat.once,
        ),
    ]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');

    expect(find.text('A scenario has at most 20 changes.'), findsOneWidget);
    expect(find.text('Add a change'), findsNothing);
  });

  testApp('the server has as many scenarios as it takes', (tester, app) async {
    addPlan(app);
    await openKind(app, 'Expected income');
    await app.tap(find.text('No income'));
    await app.tap(find.text(add));
    await app.waitFor(find.text('Save'));
    app.server.commandRefusal = ('invalidPayload', const {'field': 'payload'});
    await app.tap(find.text('Save'));

    await app.waitFor(find.text('There are too many scenarios'));
  });

  testApp('a change that is not applicable says so', (tester, app) async {
    final ids = addPlan(app);
    final server = app.server;
    final id = server.addScenario('Move', [
      lessIncome(),
      PlanAmountChange(next, itemId: ids.gym, amount: euros(0)),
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

    expect(find.text('not applicable'), findsOneWidget);
    expect(find.text('deleted from the plan'), findsOneWidget);
    expect(find.text('One change is ignored'), findsOneWidget);
  });
}
