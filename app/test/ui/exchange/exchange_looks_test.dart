import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/exchange/assign_exchange_screen.dart';
import 'package:vektor_app/src/ui/exchange/exchange_form_screen.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import 'exchange_support.dart';

/// Walks through every screen of the second currency and calls [check] on each.
Future<void> _walk(
  AppHarness app, {
  required String language,
  required double textScale,
  required Brightness brightness,
  required Future<void> Function(String screen) check,
}) async {
  final tester = app.tester;
  final texts = lookupAppLocalizations(Locale(language));
  final money = app.addMoney();
  app.addTrade(money);
  final waiting = app.server.addTransaction(
    money.crowns,
    123456789,
    columns: {'kind': 'large'},
  );
  app.server
    ..addToReview(waiting)
    ..addTransaction(money.card, -5000000);

  Future<void> isShown(Type screen, [String? state]) async {
    await app.waitFor(find.byType(screen));
    await app.settle();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$screen $state');
    await check('$screen ${state ?? ''}');
  }

  Future<void> back() async {
    await app.tap(find.byTooltip(texts.back));
    await tester.pumpAndSettle();
  }

  await app.openFeedTab(
    locale: Locale(language),
    size: const Size(320, 568),
    textScale: textScale,
    brightness: brightness,
  );
  await app.waitFor(find.text(texts.exchangeInto));
  await tester.ensureVisible(find.text(texts.feedSecondNote));
  await tester.pumpAndSettle();
  await check('the feed');

  await app.tap(find.byIcon(Icons.inbox_outlined).last);
  await isShown(ReviewSection);
  await app.tap(find.text(texts.assignElse));
  await isShown(AssignScreen);
  await app.tap(find.text(texts.exchange));
  await isShown(AssignExchangeScreen, 'candidates');
  await app.tap(find.text(texts.exchangeNotRecorded));
  await tester.pump();
  await tester.enterText(find.byType(TextField), '999999');
  await isShown(AssignExchangeScreen, 'an amount');
  await back();
  await back();

  await app.tap(find.byIcon(Icons.more_horiz_rounded).last);
  await app.waitFor(find.text(texts.exchange));
  await app.tap(find.text(texts.accounts));
  await isShown(AccountsScreen);
  await back();
  await app.tap(find.text(texts.exchange));
  await isShown(ExchangeFormScreen, 'empty');
  await tester.enterText(find.byType(TextField).at(0), '123456');
  await tester.pump();
  await isShown(ExchangeFormScreen, 'one amount');
  await tester.enterText(find.byType(TextField).at(1), '7654321');
  await tester.pump();
  await isShown(ExchangeFormScreen, 'both');
  await back();
  await app.tap(find.text(texts.settings));
  await isShown(SettingsScreen);
  await back();

  await app.tap(find.byIcon(Icons.notes_rounded).last);
  await tester.pumpAndSettle();
  await app.tap(find.text('Card').last);
  await app.waitFor(find.byType(HistoryScreen));
  await app.settle();
  await tester.pumpAndSettle();
  final trade = find.text(texts.exchangeTo('Crowns'));
  await tester.scrollUntilVisible(
    trade,
    200,
    scrollable: find
        .descendant(
          of: find.byType(HistoryScreen),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await app.tap(trade);
  await isShown(TransactionScreen);
  await app.tap(find.text(texts.transactionEdit));
  await isShown(ExchangeFormScreen, 'edit');
  await tester.enterText(find.byType(TextField).at(1), '7654321');
  await isShown(ExchangeFormScreen, 'a correction');
  await back();
  await app.tap(find.text(texts.deleteAction));
  await isShown(DeleteTransactionScreen);
  await back();
  await app.tap(find.text(texts.byRuleUndo));
  await isShown(CancelAssignmentScreen);
  await back();
  app.server.turnOffSecond();
  await app.waitFor(find.text(texts.exchangeModuleOff));
  await isShown(TransactionScreen, 'module off');
}

void main() {
  for (final language in ['en', 'ru', 'uk']) {
    testApp('the exchanges in $language with a large font on a narrow phone', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final broken = <String, Set<String>>{};
      await _walk(
        app,
        language: language,
        textScale: 2,
        brightness: Brightness.light,
        check: (screen) async {
          if (brokenWords(tester) case final words when words.isNotEmpty) {
            broken[screen] = words;
          }
        },
      );

      expect(broken, isEmpty);
    });
  }

  for (final brightness in Brightness.values) {
    testApp('the texts of the exchanges are readable, ${brightness.name}', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await _walk(
        app,
        language: 'ru',
        textScale: 1,
        brightness: brightness,
        check: (screen) => expectTextsReadable(tester, reason: screen),
      );
    });
  }
}
