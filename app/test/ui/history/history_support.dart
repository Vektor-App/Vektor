import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/history/transfer_route.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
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
  final isRu = language == 'ru';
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
  final line = find.text(isRu ? 'Расход' : 'Expense');
  await tester.scrollUntilVisible(
    line,
    100,
    scrollable: find.byType(Scrollable).last,
  );
  await app.tap(line);
  // Read after the rest: it moves the buttons down.
  await app.waitFor(find.text(isRu ? 'Сумма исправлена' : 'Amount corrected'));
  await app.waitFor(find.text(isRu ? 'Вернуть в разбор' : 'Back to review'));
  await isShown(TransactionScreen);
  await app.tap(find.text(isRu ? 'Вернуть в разбор' : 'Back to review'));
  await app.waitFor(find.text(isRu ? 'Ждёт разбора' : 'Waits for review'));
  await isShown(TransactionScreen);

  await app.tap(find.text(isRu ? 'Изменить' : 'Edit'));
  await app.waitFor(find.byType(TextField));
  await tester.enterText(find.byType(TextField), '7');
  await isShown(EditTransactionScreen);

  await app.tap(find.byTooltip(isRu ? 'Назад' : 'Back'));
  await app.waitFor(find.byType(TransactionScreen));
  await app.tap(find.text(isRu ? 'Удалить' : 'Delete'));
  await isShown(DeleteTransactionScreen);
}
