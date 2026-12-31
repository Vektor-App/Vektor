import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';

/// The rows of what waits, the last one first: an unknown difference of −500, an
/// inflow of 320 and an expense of 240 that was entered by hand.
typedef Waiting = ({
  String card,
  String missing,
  String inflow,
  String expense,
  String expenseItem,
  String missingItem,
});

Waiting addWaiting(AppHarness app, String card) {
  final server = app.server;
  final expense = server.addTransaction(
    card,
    -24000,
    at: '2026-12-22T16:40:00.000Z',
    on: '2026-12-22',
    columns: {'kind': 'large'},
  );
  final inflow = server.addTransaction(
    card,
    32000,
    at: '2026-12-23T10:05:00.000Z',
    on: '2026-12-23',
    columns: {'kind': 'large'},
  );
  final missing = server.addTransaction(
    card,
    -80000,
    columns: {'kind': 'discrepancy', 'remaining': -50000},
  );
  final expenseItem = server.addToReview(expense);
  server.addToReview(inflow);
  final missingItem = server.addToReview(missing, kind: 'discrepancy');

  return (
    card: card,
    missing: missing,
    inflow: inflow,
    expense: expense,
    expenseItem: expenseItem,
    missingItem: missingItem,
  );
}

/// The section with [addWaiting].
Future<Waiting> openReview(AppHarness app) async {
  final (:card, cash: _, savings: _) = await openFeed(app);
  final waiting = addWaiting(app, card);
  app.server.change();
  await openReviewTab(app);
  await app.waitFor(find.text('3 things to review'));

  return waiting;
}

Future<void> openReviewTab(AppHarness app) async {
  await app.tap(find.byIcon(Icons.inbox_outlined).last);
  await app.waitFor(find.byType(ReviewSection));
  await app.tester.pumpAndSettle();
}

/// Every state of the section.
Future<void> walkReview(
  AppHarness app, {
  required Future<void> Function(String state) check,
  required Size size,
  String language = 'en',
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final server = app.server;
  final isRussian = language == 'ru';
  final texts = lookupAppLocalizations(Locale(language));
  final card = server.addAccount(
    isRussian ? 'Карта' : 'Everyday card',
    minor: 100000,
  );
  final waiting = addWaiting(app, card);
  await app.show(
    locale: Locale(language),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.signIn();
  await openReviewTab(app);
  final everyday = find.text(texts.reviewEveryday);
  await app.waitFor(everyday);
  await check('the cards');

  await app.tap(everyday.first);
  await app.waitFor(find.textContaining(around(texts.reviewDoneEveryday)));
  await app.settle();
  await check('decided');

  await app.tap(find.text(texts.undo));
  await app.waitFor(find.text(texts.reviewAgain));
  await app.settle();
  await check('undone');

  server.losesAnswerTo = 'POST /v1/commands';
  server.commandRefusal = ('splitMismatch', const {});
  await app.tap(everyday.first);
  await app.settle();
  await app.waitUntil(() => server.losesAnswerTo == null);
  await app.settle();
  await check('refused');

  await app.goOffline();
  await app.waitFor(find.text(texts.connectionNeeded));
  await check('offline');

  server.commandRefusal = null;
  await app.goOnline();
  server
    ..review(waiting.inflow, const OtherIncome())
    ..review(waiting.expense, const LargeOther())
    ..review(waiting.missing, const Everyday())
    ..change();
  await app.waitFor(find.text(texts.reviewEmpty));
  await check('empty');
}
