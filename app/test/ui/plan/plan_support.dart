import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/day_grid.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';

/// With what the plan adds to the numbers of [feed]: the terms after the
/// balances and the deductions of the first payout.
FeedView withPlan(
  FeedView feed, {
  ReserveView? reserve,
  Hint line = const Hint(),
  List<Warning> warnings = const [],
  List<CanSpendTerm> terms = const [],
  List<PayoutDeduction> deductions = const [],
}) {
  final FeedView(:current, :canSpend, :payouts) = feed;

  return FeedView(
    rev: feed.rev,
    computedFor: feed.computedFor,
    current: CurrentPeriodView(
      kind: current.kind,
      start: current.start,
      balances: current.balances,
      everydayLeft: current.everydayLeft,
      payments: current.payments,
      reserve: reserve,
    ),
    canSpend: CanSpendView(
      untilPayout: canSpend.untilPayout,
      terms: [...canSpend.terms, ...terms],
      nextExpectedPayout: canSpend.nextExpectedPayout,
      delayed: canSpend.delayed,
    ),
    payouts: [
      for (final (i, payout) in payouts.indexed)
        PayoutView(
          expectedDate: payout.expectedDate,
          income: payout.income,
          deductions: [...payout.deductions, if (i == 0) ...deductions],
          freeBalance: payout.freeBalance,
          marks: payout.marks,
        ),
    ],
    warnings: warnings,
    hints: HintsView(line: line),
  );
}

/// The Plan section of a user with 'Card', who is paid on the 15th; the next
/// payout is on January 15. [plan] adds more and gets the id of the card.
Future<String> openPlan(
  AppHarness app, {
  void Function(String card)? plan,
  FeedView Function(FeedView feed) edit = withForecast,
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final card = app.server.addAccount('Card');
  app.server
    ..editFeed = edit
    ..addPlanVersion(IncomeSchedule(day: 15, accountId: card))
    ..addPlanVersion(
      ExpectedIncome(
        usual: IncomeAmount(euros(2800)),
        cautious: IncomeAmount(euros(2400)),
      ),
    );
  plan?.call(card);

  await app.show(
    locale: locale,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.signIn();
  await app.tap(find.byIcon(Icons.article_outlined));
  await app.waitFor(find.byIcon(Icons.chevron_right_rounded));

  return card;
}

Map<String, Object?> payloadOf(AppHarness app, {int last = 0}) {
  final applied = app.server.applied;

  return applied[applied.length - 1 - last]['payload']! as Map<String, Object?>;
}

/// The field with a list or a calendar.
Finder choiceOf(String label) => find.descendant(
  of: find.ancestor(
    of: find.text(label),
    matching: find.byType(MergeSemantics),
  ),
  matching: find.byType(InkWell),
);

Future<void> choose(AppHarness app, String label, String value) async {
  await app.tap(choiceOf(label));
  await app.tester.pumpAndSettle();
  await app.tester.enterText(app.field('Search'), value);
  await app.tester.pump();
  await app.tap(find.text(value).last);
  await app.tester.pumpAndSettle();
}

/// A number of the grid.
Finder dayOf(int day) =>
    find.descendant(of: find.byType(DayGrid), matching: find.text('$day'));

Future<void> chooseDay(AppHarness app, String label, int day) async {
  await app.tap(choiceOf(label));
  await app.tester.pumpAndSettle();
  await app.tap(dayOf(day));
  await app.tester.pumpAndSettle();
}

/// A day of the month that the calendar shows first.
Future<void> pickDay(
  AppHarness app,
  String label,
  String day, {
  String ok = 'OK',
}) async {
  await app.tap(choiceOf(label));
  await app.tester.pumpAndSettle();
  await app.tester.tap(find.text(day).last);
  await app.tester.pump();
  await app.tester.tap(find.text(ok));
  await app.tester.pumpAndSettle();
  await app.settle();
}

Future<void> type(AppHarness app, Map<String, String> values) async {
  for (final MapEntry(key: label, :value) in values.entries) {
    // The form can still read the database.
    await app.waitUntil(
      () => app.field(label).evaluate().isNotEmpty,
      reason: label,
    );
    await app.tester.enterText(app.field(label), value);
  }
  await app.tester.pump();
}

/// The answer to the next command is lost, and every sync after it.
void loseAnswer(AppHarness app) => app.server
  ..losesSync = true
  ..losesAnswerTo = 'POST /v1/commands';
