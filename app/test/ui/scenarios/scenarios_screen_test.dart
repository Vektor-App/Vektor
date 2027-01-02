import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';
import 'scenarios_support.dart';

void main() {
  bool isOn(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch)).value;

  testApp('S-20b without scenarios there is an example that can be tried', (
    tester,
    app,
  ) async {
    addPlan(app);
    await app.show();
    await app.signIn();
    await openScenarios(app);

    expect(find.text('What happens if you work less?'), findsOneWidget);
    expect(
      find.text(
        'For example: an expected income of 2,100.00 instead of 2,800.00 '
        'from Jan 15, 2027. '
        'You will see it over your forecast, and the plan stays as it is.',
      ),
      findsOneWidget,
    );
    expect(find.byType(Switch), findsNothing);

    await app.tap(find.text('Try this example'));
    await app.waitFor(find.text('Save and show in the feed'));
    await app.tap(find.text('Save and show in the feed'));
    await app.waitFor(find.byType(PayoutRoad));

    final [save, toggle] = app.server.applied;
    expect(save['payload'], {
      'name': 'Working less',
      'changes': [
        IncomeChange(
          LocalDate(2027, 1, 15),
          usual: IncomeAmount(euros(2100)),
          cautious: IncomeAmount(euros(1800)),
        ).toJson(),
      ],
    });
    expect(toggle['payload'], {
      'id': app.server.scenarios.keys.single,
      'enabled': true,
    });
    await app.waitFor(find.text('Working less'));
  });

  testApp('S-20b without an income in the plan there is no example', (
    tester,
    app,
  ) async {
    app.server
      ..settings['modules'] = ['scenarios']
      ..addAccount('Card');
    await app.show();
    await app.signIn();
    await openScenarios(app);

    expect(find.text('What happens if you work less?'), findsOneWidget);
    expect(find.text('Try this example'), findsNothing);
    expect(canPress(tester, 'New scenario'), isTrue);
  });

  testApp('a scenario says what it changes, and a tap turns it on', (
    tester,
    app,
  ) async {
    final ids = addPlan(app);
    final server = app.server;
    final day = LocalDate(2027, 2, 15);
    final id = server.addScenario('Move', [
      lessIncome(),
      ExtraExpense(
        day,
        name: 'Movers',
        amount: euros(300),
        repeat: ExpenseRepeat.once,
      ),
      PlanAmountChange(day, itemId: ids.rent, amount: euros(950)),
    ]);
    await app.show();
    await app.signIn();
    await app.tap(find.text('More'));
    await app.waitFor(find.text('Scenarios'));
    expect(find.text('1 scenario is on'), findsNothing);
    await app.tap(find.text('Scenarios'));
    await app.waitFor(find.byType(Switch));

    expect(
      find.text(
        'Expected income: usual 2,000.00, cautious 1,700.00, '
        'from Feb 15, 2027\n'
        'Movers: 300.00, Feb 15, 2027\n'
        '1 more change',
      ),
      findsOneWidget,
    );
    expect(isOn(tester), isFalse);
    expect(find.textContaining('short by'), findsNothing);
    expect(find.text('Show in the feed'), findsNothing);
    expect(find.bySemanticsLabel('Shown in the feed: “Move”'), findsOneWidget);

    server.commandRefusal = ('busy', const {});
    await app.tap(find.byType(Switch));
    await app.waitFor(find.byType(RefusalBlock));
    expect(isOn(tester), isFalse);

    server.commandRefusal = null;
    await app.tap(find.byType(Switch));
    await app.waitUntil(() => isOn(tester));
    expect(server.applied.single['payload'], {'id': id, 'enabled': true});
    await app.waitFor(find.text('Move: short by 69.80 on Feb 15'));
    expect(find.byType(RefusalBlock), findsNothing);

    await app.tap(find.text('Show in the feed'));
    await app.waitFor(find.byType(PayoutRoad));
    await app.tap(find.text('More'));
    await app.waitFor(find.text('1 scenario is on'));
  });

  testApp('the scenarios are hidden while their module is off', (
    tester,
    app,
  ) async {
    addPlan(app);
    app.server
      ..addScenario('Move', [lessIncome()])
      ..settings['modules'] = <String>[];
    await app.show();
    await app.signIn();
    await app.tap(find.text('More'));
    await app.waitFor(find.text('Settings'));
    expect(find.text('Scenarios'), findsNothing);
  });

  testApp('the module is turned off on another device', (tester, app) async {
    addPlan(app);
    final server = app.server..addScenario('Move', [lessIncome()]);
    await app.show();
    await app.signIn();
    await openScenario(app, 'Move');
    await tester.enterText(app.field('Name'), 'Another name');
    await tester.pump();

    server
      ..settings['modules'] = <String>[]
      ..change();
    await app.waitFor(find.text('The module “Scenarios” is off'));
    expect(canPress(tester, 'Save and show in the feed'), isFalse);
    expect(find.text('Delete the scenario'), findsNothing);

    server
      ..settings['modules'] = ['scenarios']
      ..change();
    await app.waitFor(find.text('Delete the scenario'));
    // What was typed is still there.
    expect(find.text('Another name'), findsOneWidget);

    server
      ..settings['modules'] = <String>[]
      ..change();
    await app.waitFor(find.text('The module “Scenarios” is off'));
    await app.tap(find.byTooltip('Back'));
    // What was typed is lost.
    await app.waitFor(find.text('Leave the form?'));
    await app.tap(find.text('Leave'));
    await app.waitFor(find.text('Scenarios do not change the plan'));
    expect(find.text('New scenario'), findsNothing);
    expect(find.byType(Switch), findsNothing);
  });
}
