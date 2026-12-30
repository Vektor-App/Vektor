import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/assign/status_line.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../savings/savings_support.dart';

/// [addSavings] with 2,400 in the cushion of [cushionSize], 750 for the trip and
/// 300 for the laptop, which the spends lower.
SavingsIds addFilled(
  AppHarness app, {
  num cushionSize = 3000,
  int laptop = 30000,
}) {
  final server = app.server;
  final ids = addSavings(app);
  server
    ..addOpening(SavingsTarget.cushion, 240000)
    ..addOpening(SavingsTarget.goal(ids.trip), 75000)
    ..addOpening(SavingsTarget.goal(ids.laptop), laptop)
    ..editFeed = (feed) => withSavings(withForecast(feed), [
      for (final view in viewsOf(ids))
        if (!server.closedGoals.contains(view.itemId))
          if (server.savedIn(view.target) / 100 case final saved)
            savingsOf(
              view.itemId,
              view.accountId,
              isCushion: view.target.itemId == null,
              accumulated: saved,
              size: view.target.itemId == null
                  ? cushionSize
                  : view.size.minor / 100,
              date: view.date,
              payoutsLeft: view.payoutsLeft,
              contribution: view.target.itemId == null ? 250 : 0,
              deposited: view.target.itemId == null ? 250 : 0,
              forecast: view.forecast,
              status: view.target.itemId != null
                  ? saved >= view.size.minor / 100
                        ? SavingsStatus.reached
                        : SavingsStatus.building
                  : saved >= cushionSize
                  ? SavingsStatus.full
                  : SavingsStatus.recovering,
            ),
    ]);

  return ids;
}

/// An expense that waits in the review. Gives its id.
String addExpense(
  AppHarness app,
  String account,
  int minor, {
  String day = '2026-12-24',
  String? merchant = 'Electronics store',
}) {
  final id = app.server.addTransaction(
    account,
    minor,
    at: '${day}T10:00:00.000Z',
    on: day,
    columns: {'kind': 'large', 'merchant': merchant},
  );
  app.server.addToReview(id);

  return id;
}

/// `was → became`.
Finder became(String was, String became) => find.byWidgetPredicate(
  (widget) =>
      widget is BecameText && widget.was == was && widget.became == became,
);

Finder statusBecame(String was, String became) => find.byWidgetPredicate(
  (widget) =>
      widget is StatusLine && widget.was == was && widget.became == became,
);

Future<void> openReviewTab(AppHarness app) async {
  await openSavings(app, isFeed: true);
  await app.tap(find.byIcon(Icons.inbox_outlined).last);
  await app.waitFor(find.byType(ReviewSection));
  await app.tester.pumpAndSettle();
}

/// The type and the payload of what was applied.
List<List<Object?>> sentOf(AppHarness app) => [
  for (final command in app.server.applied)
    [command['type'], command['payload']],
];
