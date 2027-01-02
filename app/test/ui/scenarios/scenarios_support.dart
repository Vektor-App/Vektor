import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// From "More".
Future<void> openScenarios(AppHarness app) async {
  await app.tap(find.text('More'));
  await app.waitFor(find.text('Scenarios'));
  await app.tap(find.text('Scenarios'));
  await app.waitFor(find.text('Scenarios do not change the plan'));
}

/// The form of the scenario with this [name].
Future<void> openScenario(AppHarness app, String name) async {
  await openScenarios(app);
  await app.tap(find.bySemanticsLabel('Open “$name”'));
  await app.waitFor(find.text('Scenario'));
}

/// The button can be pressed.
bool canPress(WidgetTester tester, String label) => tester
    .widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text(label),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    )
    .enabled;
