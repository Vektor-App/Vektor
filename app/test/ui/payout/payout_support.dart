import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/payout.dart';

/// Signs in and opens the dialog of the payout of today from the feed.
Future<({PayoutItems ids, String card})> openDialog(
  AppHarness app, {
  bool open = false,
  bool isInitial = false,
  bool hasForecast = true,
  num? inflow,
}) async {
  final plan = addPayoutPlan(
    app.server,
    open: open,
    isInitial: isInitial,
    hasForecast: hasForecast,
    inflow: inflow,
  );
  await app.show();
  await app.signIn();
  await app.tap(find.text('Confirm the payout'));
  await app.waitFor(find.text('Received'));

  return plan;
}

Future<void> next(AppHarness app, String title) async {
  await app.tap(find.text('Continue'));
  await app.waitFor(find.text(title));
}

/// The chip or the button [label] in the card of [name].
Finder inCard(String name, String label) => find.descendant(
  of: find
      .ancestor(
        of: find.text(name),
        matching: find.byWidgetPredicate(
          (widget) => widget.key is ValueKey<Object?>,
        ),
      )
      .first,
  matching: find.text(label),
);
