import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/history/transfer_route.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../entry/entry_support.dart';

/// `was → became`.
Finder became(String was, String became) => find.byWidgetPredicate(
  (widget) =>
      widget is BecameText && widget.was == was && widget.became == became,
);

/// `from → to`, with a day after it.
Finder route(String from, String to, [String? day]) => find.byWidgetPredicate(
  (widget) =>
      widget is TransferRoute &&
      widget.route == (from: from, to: to) &&
      widget.day == day,
);

const historyLooks = [
  ('a small phone', 'ru', Size(320, 568), 1.0, Brightness.light),
  ('a large font', 'ru', Size(320, 640), 2.0, Brightness.dark),
  ('Ukrainian', 'uk', Size(320, 640), 2.0, Brightness.dark),
  ('English, dark', 'en', Size(390, 844), 1.0, Brightness.dark),
  ('a wide window', 'ru', Size(1440, 900), 1.0, Brightness.light),
];

/// Calls [check] on every screen of the history, with long amounts in it.
Future<void> walkHistory(
  AppHarness app, {
  required String language,
  required Size size,
  required double textScale,
  required Brightness brightness,
  required Future<void> Function(Type screen) check,
}) async {
  final tester = app.tester;
  final texts = lookupAppLocalizations(Locale(language));
  final (:card, :cash, savings: _) = await openFeed(app);
  final id = app.server.addTransaction(
    card,
    -12345678,
    columns: {'kind': 'large'},
  );
  app.server
    ..addToReview(id)
    ..review(id, const LargeOther())
    ..correct(id, 'accountId', cash, card)
    ..correct(
      id,
      'amount',
      {'minor': -99999999, 'currency': 'EUR'},
      {'minor': -12345678, 'currency': 'EUR'},
    )
    ..addTransaction(
      card,
      260000,
      at: '2026-12-24T08:00:00.000Z',
      columns: {'kind': 'large', 'merchant': 'Wohnungsgenossenschaft'},
    )
    ..change();
  await app.show(
    locale: Locale(language),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );

  Future<void> isShown(Type screen) async {
    await app.waitFor(find.byType(screen));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$screen');
    await check(screen);
  }

  await app.waitFor(find.byType(AccountLink));
  await app.tap(find.widgetWithText(AccountLink, 'Card'));
  await app.waitFor(find.text('Wohnungsgenossenschaft', skipOffstage: false));
  await isShown(HistoryScreen);
  // Below the edge of a small phone it is not built yet.
  final line = find.text(texts.entryExpense);
  await tester.scrollUntilVisible(
    line,
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await app.tap(line);
  // Read after the rest: it moves the buttons down.
  await app.waitFor(find.text(texts.transactionAmountChanged));
  await app.waitFor(find.text(texts.backToReview));
  await isShown(TransactionScreen);
  await app.tap(find.text(texts.backToReview));
  await app.waitFor(find.text(texts.reviewWaits));
  await isShown(TransactionScreen);

  await app.tap(find.text(texts.transactionEdit));
  await app.waitFor(find.byType(TextField));
  await tester.enterText(find.byType(TextField), '7');
  await isShown(EditTransactionScreen);

  await app.tap(find.byTooltip(texts.back));
  await app.waitFor(find.byType(TransactionScreen));
  await app.tap(find.text(texts.deleteAction));
  await isShown(DeleteTransactionScreen);
}

typedef PlanIds = ({
  String card,
  String cash,
  String savings,
  String trip,
  String bike,
  String cushion,
});

/// The trip, the bike and the cushion are on the savings account.
Future<PlanIds> openPlan(AppHarness app, {ReserveView? reserve}) async {
  final (:card, :cash, :savings) = await openFeed(app);
  final server = app.server;
  Goal goal(String name) => Goal(
    name: name,
    accountId: savings,
    kind: GoalKind.asap,
    target: euros(900),
    contribution: euros(100),
  );
  final trip = server.addPlanVersion(goal('Trip'));
  final bike = server.addPlanVersion(goal('Bike'));
  final cushion = server.addPlanVersion(
    Cushion(accountId: savings, size: euros(3000), contribution: euros(250)),
  );

  server.editFeed = (feed) => withSavings(regular(feed), [
    for (final (id, target) in [
      (trip, SavingsTarget.goal(trip)),
      (bike, SavingsTarget.goal(bike)),
      (cushion, SavingsTarget.cushion),
    ])
      savingsOf(
        id,
        savings,
        isCushion: id == cushion,
        accumulated: server.savedIn(target) / 100,
      ),
  ], reserve: reserve);

  return (
    card: card,
    cash: cash,
    savings: savings,
    trip: trip,
    bike: bike,
    cushion: cushion,
  );
}

/// A transfer of [minor] from the card to the savings for [assignment].
(String, String) addSaved(
  AppHarness app,
  PlanIds ids,
  Assignment? assignment, {
  int minor = 10000,
  Map<String, Object?> debit = const {},
  Map<String, Object?> credit = const {},
}) {
  final server = app.server;
  final from = server.addTransaction(ids.card, -minor, columns: debit);
  final to = server.addTransaction(ids.savings, minor, columns: credit);
  final transfer = server.addTransfer(from, assignment ?? const OwnTransfer());
  server.transfers[transfer]!
    ..['credit_tx'] = to
    ..['assignment'] = assignment?.toJson();
  server.transactions[to]!['transfer_id'] = transfer;
  server.change();

  return (from, to);
}

/// 100 of the trip, or shared out between it and the bike.
ToSavings savedFor(PlanIds ids, [num trip = 100, num bike = 0]) => ToSavings([
  Split(SavingsTarget.goal(ids.trip), euros(trip)),
  if (bike > 0) Split(SavingsTarget.goal(ids.bike), euros(bike)),
], from: MoneyOrigin.own);

/// The balances of the feed are of 10:00, the clock shows 13:00.
const beforeBalances = '2026-12-24T08:00:00.000Z';

/// Of the last command.
Map<String, Object?> payload(AppHarness app) =>
    app.server.applied.last['payload']! as Map<String, Object?>;

Future<void> openPage(
  AppHarness app,
  String amount, {
  String account = 'Card',
}) async {
  app.server.change();
  await app.tap(find.widgetWithText(AccountLink, account));
  await app.waitFor(find.widgetWithText(TransactionLine, amount));
  await app.tap(find.widgetWithText(TransactionLine, amount));
  await app.waitFor(find.byType(TransactionScreen));
  await app.waitFor(find.text('Recorded', skipOffstage: false));
  await app.tester.pumpAndSettle();
}

Future<void> openEdit(
  AppHarness app,
  String amount, {
  String account = 'Card',
}) async {
  await openPage(app, amount, account: account);
  await app.tap(find.text('Edit'));
  await app.waitFor(find.byType(EditTransactionScreen));
  await app.waitFor(find.text('Save'));
  await app.tester.pumpAndSettle();
}

Future<void> openDelete(
  AppHarness app,
  String amount, {
  String account = 'Card',
}) async {
  await openPage(app, amount, account: account);
  await app.tap(find.text('Delete'));
  await app.waitFor(find.byType(DeleteTransactionScreen));
  await app.waitFor(find.text('Keep'));
  await app.tester.pumpAndSettle();
}

Future<void> enter(AppHarness app, String amount) async {
  await app.tester.enterText(find.byType(TextField).first, amount);
  await app.tester.pumpAndSettle();
}
