import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/ledger/break_link_screen.dart';
import 'package:vektor_app/src/ui/ledger/delete_record_screen.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_app/src/ui/ledger/shares_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import 'ledger_support.dart';

/// Walks through every screen of the shared ledger and calls [check] on each.
Future<void> _walk(
  AppHarness app, {
  required String language,
  required double textScale,
  required Future<void> Function(String screen) check,
  Size size = const Size(320, 568),
  Brightness brightness = Brightness.light,
}) async {
  final tester = app.tester;
  final locale = Locale(language);
  final texts = lookupAppLocalizations(locale);
  final server = app.server;
  final card = server.addAccount('Card', minor: 80000);
  final sam = server.addPair('sam', PairStatus.active);
  final groceries = server.addShared(
    sam,
    12345678,
    whatFor: 'Groceries',
    transactionId: server.addTransaction(card, -12345678),
  );
  server
    ..addShared(sam, 9000, payer: Payer.partner, date: '2026-12-08')
    ..addShared(sam, 4500, shares: null, date: '2026-12-09')
    ..changeShared(groceries, {
      'amount': {'minor': 12000, 'currency': 'EUR'},
      'whatFor': 'Dinner',
      'shares': const PercentShares(25).toJson(),
    }, isOwn: false)
    ..changeShared(server.addShared(sam, 2000), {
      'deleted': true,
    }, isOwn: false);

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

  await app.openPairs(locale: locale, size: size, textScale: textScale);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  await tester.pumpAndSettle();
  expect(Theme.of(tester.element(find.text('sam'))).brightness, brightness);
  await isShown(PairsScreen);
  await app.tap(find.text('sam'));
  await isShown(LedgerScreen);

  await app.tap(find.text(texts.ledgerRecordExpense));
  await app.waitFor(find.byType(RecordFormScreen));
  await tester.enterText(find.byType(TextField).first, '100');
  await tester.pump();
  await isShown(RecordFormScreen, 'equal');
  await app.tap(find.text(texts.ledgerPercent));
  await isShown(RecordFormScreen, 'percent');
  await app.tap(find.text(texts.ledgerAmounts));
  await tester.pump();
  await tester.enterText(find.byType(TextField).last, '10');
  await tester.pump();
  await isShown(RecordFormScreen, 'mismatch');
  await back();
  await app.tap(find.text(texts.ledgerSettleUp));
  await isShown(RecordFormScreen, 'settlement');
  await back();

  await app.tap(find.text(texts.ledgerSharesAndLink));
  await isShown(SharesScreen);
  await app.tap(find.text(texts.ledgerBreak));
  await isShown(BreakLinkScreen);
  await back();
  await back();

  // On one day the one that was made last comes first.
  await app.tap(find.text(texts.transferOpen).at(1));
  await isShown(RecordScreen);
  await app.tap(find.text(texts.transactionEdit));
  await app.waitFor(find.byType(RecordFormScreen));
  await tester.enterText(find.byType(TextField).first, '64');
  await tester.pump();
  await isShown(RecordFormScreen, 'edit');
  await back();
  await app.tap(find.text(texts.deleteAction));
  await isShown(DeleteRecordScreen);
  await back();
  await back();

  server.setPairStatus(sam, PairStatus.broken);
  await app.waitFor(find.text(texts.ledgerReadOnly));
  await isShown(LedgerScreen, 'broken');
  app.turnOffPairs();
  await app.waitFor(find.text(texts.moduleOff(texts.sharedExpenses)));
  await isShown(LedgerScreen, 'module off');
}

void main() {
  for (final language in ['en', 'ru', 'uk']) {
    testApp('the shared ledger in $language with a large font on a narrow '
        'phone', (tester, app) async {
      await loadNunito(tester);
      final broken = <String, Set<String>>{};
      await _walk(
        app,
        language: language,
        textScale: 2,
        check: (screen) async {
          if (brokenWords(tester) case final words when words.isNotEmpty) {
            broken[screen] = words;
          }
        },
      );

      expect(broken, isEmpty);
    });
  }

  testApp('a long login goes on in the next line, its letters stay large', (
    tester,
    app,
  ) async {
    const login = 'maximilianalexandrovich';
    app.server
      ..addAccount('Card', minor: 80000)
      ..addPair(login, PairStatus.active);
    await app.openLedger(login, size: const Size(320, 568), textScale: 2);
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount', '45');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    double lettersOf(String label) {
      final text = tester.widget<RichText>(
        find.descendant(
          of: find.widgetWithText(Chip, label),
          matching: find.byType(RichText),
        ),
      );

      return text.textScaler.scale(text.text.style!.fontSize!);
    }

    expect(lettersOf(login), lettersOf('You'));
  });

  for (final brightness in Brightness.values) {
    testApp('the texts of the shared ledger are readable, ${brightness.name}', (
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

  testApp(
    'the shared ledger in a wide window',
    (tester, app) => _walk(
      app,
      language: 'en',
      textScale: 1,
      size: const Size(1280, 800),
      check: (_) async {},
    ),
  );
}
