import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/fake_server.dart';

/// 1,000 on the card, 200 in cash and 5,000 in the savings; the payout is on
/// January 15. The regular period began on December 15, today is the 24th.
Future<({String card, String cash, String savings})> openFeed(
  AppHarness app,
) async {
  final server = app.server;
  final ids = (
    card: server.addAccount('Card', minor: 100000),
    cash: server.addAccount('Cash', minor: 20000),
    savings: server.addAccount('Pillow', type: 'savings', minor: 500000),
  );
  server.editFeed = regular;
  await app.show();
  await app.signIn();
  await app.waitFor(find.byType(AccountRow));

  return ids;
}

FeedView regular(FeedView feed) => FeedView(
  rev: feed.rev,
  computedFor: feed.computedFor,
  current: CurrentPeriodView(
    kind: PeriodKind.regular,
    start: LocalDate(2026, 12, 15),
    balances: feed.current.balances,
  ),
  canSpend: canSpendOf(feed.canSpend.terms, payout: LocalDate(2027, 1, 15)),
);

Future<void> openEntry(AppHarness app) async {
  await app.tap(find.byTooltip('Add an expense or income'));
  await app.waitFor(find.byType(EntryScreen));
  await app.waitFor(find.byType(TextField));
}

Future<void> openBalance(AppHarness app) async {
  await openEntry(app);
  await app.tap(find.text('Enter a balance instead'));
  await app.waitFor(find.byType(BalanceScreen));
  await app.waitFor(find.byType(TextField));
}

/// Types into the field that has the focus, without a tap.
Future<void> type(WidgetTester tester, String text) async {
  tester.testTextInput.enterText(text);
  await tester.pump();
}

/// Chooses [name] in the list that the field [label] opens.
Future<void> choose(AppHarness app, String value, String name) async {
  await app.tap(find.text(value).last);
  await app.waitFor(find.text('Search'));
  await app.tap(find.text(name).last);
  await app.tester.pumpAndSettle();
}

/// Another device archives the account [id].
Future<void> archive(AppHarness app, String id) async {
  final db = app.session.db;
  final before = db.rev;
  app.server.accounts[id]!['status'] = 'archived';
  app.server.change();
  await app.waitUntil(() => db.rev > before);
  await app.settle();
}

/// Looks for broken words in every state of a [walk], in [language], 320 wide,
/// with the largest and bold letters. Not in the calendar, which is of Material.
Future<void> expectWholeWords(
  AppHarness app,
  String language,
  Future<void> Function(Future<void> Function(String state) check) walk,
) async {
  final tester = app.tester;
  await loadNunito(tester);
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(boldText: true);
  await app.show(
    locale: Locale(language),
    size: const Size(320, 2400),
    textScale: 2,
  );
  final broken = <String>{};

  await walk((state) async {
    if (state == 'the calendar') return;

    for (final RenderParagraph paragraph
        in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      final text = paragraph.text.toPlainText();

      for (final word in RegExp('[\u0400-\u04FFʼ’]+').allMatches(text)) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        );
        if ({for (final box in boxes) box.top}.length > 1) {
          broken.add('$state: ${word[0]}');
        }
      }
    }
  });

  expect(broken, isEmpty);
}
