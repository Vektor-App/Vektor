import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/payout/closed_period_screen.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_app/src/ui/settings/threshold_form.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart' show choose, openEntry;
import 'exchange_support.dart';

/// Outside of an exchange only an amount in the second currency has its code
/// (UC-21).
void main() {
  Future<void> openScreen(AppHarness app, Type screen) async {
    await app.waitFor(find.byType(screen));
    await app.settle();
    await app.tester.pumpAndSettle();
  }

  Future<void> openReview(AppHarness app) async {
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await openScreen(app, ReviewSection);
  }

  testApp('the amount of an entry follows the account', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await openEntry(app);
    expect(app.field('Amount'), findsOneWidget);

    await tester.enterText(app.field('Amount'), '45');
    await choose(app, 'Card', 'Crowns');
    expect(app.typedIn('Amount, CZK'), '45');
    expect(app.field('Amount'), findsNothing);

    await app.tap(find.text('Transfer'));
    await tester.pump();
    expect(find.text('Purse'), findsOneWidget);
    expect(app.typedIn('Amount, CZK'), '45');

    await choose(app, 'Crowns', 'Card');
    expect(app.typedIn('Amount'), '45');
  });

  testApp('the amount of a correction', (tester, app) async {
    final money = app.addMoney();
    app.server
      ..addTransaction(money.card, -5000)
      ..addTransaction(money.crowns, -7000);
    await app.openFeedTab();

    for (final (name, amount, label) in [
      ('Card', '-50.00', 'Amount'),
      ('Crowns', '-70.00', 'Amount, CZK'),
    ]) {
      await app.openSide(name, amount);
      await app.tap(find.text('Edit'));
      await openScreen(app, EditTransactionScreen);
      expect(app.field(label), findsOneWidget, reason: name);
      for (var i = 0; i < 3; i++) {
        await app.back();
      }
    }
  });

  testApp('the balance of an account', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await app.tap(find.widgetWithText(AccountLink, 'Crowns'));
    await openScreen(app, HistoryScreen);
    await app.tap(find.text('Enter a balance'));
    await openScreen(app, BalanceScreen);
    expect(app.field('In the account now, CZK'), findsOneWidget);

    await choose(app, 'Crowns', 'Card');
    expect(app.field('In the account now'), findsOneWidget);
  });

  testApp('the first balance of a new account', (tester, app) async {
    app.server
      ..turnOnSecond()
      ..addAccount('Card', minor: 100000);
    await app.openFeedTab();
    await app.openMoreTab();
    await app.tap(find.text('Accounts'));
    await app.tap(find.text('Add an account'));
    await openScreen(app, AccountFormScreen);
    expect(app.field('On it right now'), findsOneWidget);

    await app.tap(find.textContaining('CZK'));
    await tester.pump();
    expect(app.field('On it right now, CZK'), findsOneWidget);
  });

  testApp('the threshold of the second currency', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await app.openMoreTab();
    await app.tap(find.text('Settings'));
    await openScreen(app, SettingsScreen);
    expect(find.text('Large expense from'), findsOneWidget);

    await app.tap(find.text('Large in the second currency, CZK'));
    await openScreen(app, ThresholdForm);
    expect(app.field('From this amount'), findsOneWidget);
    expect(app.typedIn('Large in the second currency, CZK'), '5000.00');
  });

  testApp('the cards of the review', (tester, app) async {
    final money = app.addMoney();

    for (final (account, minor) in [
      (money.card, -30000),
      (money.crowns, -600000),
    ]) {
      app.server.addToReview(
        app.server.addTransaction(account, minor, columns: {'kind': 'large'}),
      );
    }

    await app.openFeedTab();
    await openReview(app);
    expect(find.textContaining('Card · '), findsOneWidget);
    expect(find.textContaining('Crowns, CZK · '), findsOneWidget);
    expect(
      find.bySemanticsLabel('Other large, -6,000.00\u00A0CZK'),
      findsOneWidget,
    );

    for (final (amount, title) in [
      ('-300.00', '-300.00: other large'),
      ('-6,000.00\u00A0CZK', '-6,000.00\u00A0CZK: other large'),
    ]) {
      await app.tap(find.bySemanticsLabel('Other large, $amount'));
      await app.waitFor(find.text(title));
      await app.settle();
    }
  });

  testApp('a possible duplicate', (tester, app) async {
    final money = app.addMoney();
    final [first, later] = [
      for (var i = 0; i < 2; i++)
        app.server.addTransaction(money.crowns, -7000),
    ];
    app.server.addDuplicate(later, first);
    await app.openFeedTab();
    await openReview(app);
    expect(find.textContaining('Crowns, CZK · '), findsNWidgets(2));

    await app.tap(find.bySemanticsLabel('Merge, -70.00\u00A0CZK'));
    await app.waitFor(find.text('-70.00\u00A0CZK: one transaction'));
  });

  testApp('a possible duplicate with another amount', (tester, app) async {
    final money = app.addMoney();
    final [first, later] = [
      for (final minor in [-7000, -7100])
        app.server.addTransaction(money.crowns, minor),
    ];
    app.server.addDuplicate(later, first);
    await app.openFeedTab();
    await openReview(app);
    expect(find.textContaining('-70.00\u00A0CZK'), findsOneWidget);
  });

  for (final isDeletion in [false, true]) {
    testApp('joined records are taken apart '
        '${isDeletion ? 'instead of a deletion' : 'on the page'}', (
      tester,
      app,
    ) async {
      final money = app.addMoney();
      final first = app.server.addTransaction(money.crowns, -7000);
      final later = app.server.addTransaction(
        money.crowns,
        -7000,
        columns: {'merged_into': first},
      );
      final item = app.server.addDuplicate(later, first);
      app.server.reviewItems[item]!['status'] = 'reviewed';
      await app.openFeedTab();
      await app.openSide('Crowns', '-70.00');

      if (isDeletion) {
        await app.tap(find.text('Delete'));
        await openScreen(app, DeleteTransactionScreen);
      }

      await app.tap(find.text('Take apart').last);
      await app.waitFor(find.text('-70.00\u00A0CZK: two transactions'));
    });
  }

  testApp('another device has decided about it since', (tester, app) async {
    final id = app.server.addTransaction(
      app.addMoney().crowns,
      -600000,
      columns: {'kind': 'large'},
    );
    app.server
      ..addToReview(id)
      ..review(id, const LargeOther());
    await app.openFeedTab();
    await app.openSide('Crowns', '-6,000.00');
    app.server.review(id, const Everyday());
    await app.tap(find.text('Back to review'));
    await app.settle();
    app.server.change();
    await app.waitFor(find.text('-6,000.00\u00A0CZK: already reviewed'));
  });

  testApp('a transfer of the review between two accounts of it', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final from = app.server.addTransaction(money.crowns, -600000);
    final to = app.server.addTransaction(money.purse, 600000);
    final id = app.server.addTransfer(from, const OwnTransfer());
    app.server.transfers[id] = {
      ...app.server.transfers[id]!,
      'credit_tx': to,
      'assignment': null,
    };
    app.server.transactions[to]!['transfer_id'] = id;
    app.server.addToReview(from);
    await app.openFeedTab();
    await openReview(app);
    expect(find.textContaining(', CZK'), findsOneWidget);
  });

  testApp('a closed period without an exchange has no gap', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 100000)
      ..addClosedPeriod('2026-11-15', '2026-12-15')
      ..addOpenPeriod('2026-12-15');
    await app.openFeedTab();
    await app.tap(find.text('Closed periods'));
    await app.settle();
    await tester.pumpAndSettle();
    await app.tap(find.textContaining('Nov 15'));
    await openScreen(app, ClosedPeriodScreen);

    final card = tester.getRect(find.byType(AppCard).last);
    final note = tester.getRect(find.byType(ButtonNote).last);
    expect(note.top - card.bottom, AppSpace.betweenCards);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('they fit in $language with a large font on a narrow phone', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(Locale(language));
      final money = app.addMoney();
      final spent = app.server.addTransaction(
        money.crowns,
        -123456789,
        columns: {'kind': 'large'},
      );
      app.server.addToReview(spent);
      final broken = <String, Set<String>>{};
      Future<void> check(Type screen) async {
        await openScreen(app, screen);
        expect(tester.takeException(), isNull, reason: '$screen');

        if (brokenWords(tester) case final words when words.isNotEmpty) {
          broken['$screen'] = words;
        }
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await app.openFeedTab(
        locale: Locale(language),
        size: const Size(320, 568),
        textScale: 2,
      );
      await app.tap(find.widgetWithText(AccountLink, 'Crowns'));
      await openScreen(app, HistoryScreen);
      await app.tap(find.text(texts.balanceTitle));
      await check(BalanceScreen);
      expect(find.text('${texts.balanceNow}, CZK'), findsOneWidget);
      await back();
      await app.tap(find.text(texts.historyAdd));
      await check(EntryScreen);
      expect(find.text('${texts.entryAmount}, CZK'), findsOneWidget);
      await back();
      await back();

      await app.tap(find.byIcon(Icons.inbox_outlined).last);
      await check(ReviewSection);
      await app.tap(find.text(texts.transactionEdit));
      await check(EditTransactionScreen);
      expect(find.text('${texts.entryAmount}, CZK'), findsOneWidget);
      await back();
      await app.tap(find.text(texts.reviewKeepLarge));
      await app.waitFor(find.textContaining('CZK: '));
      await check(ReviewSection);

      await app.tap(find.byIcon(Icons.more_horiz_rounded).last);
      await app.tap(find.text(texts.settings));
      await check(SettingsScreen);
      await app.tap(find.text('${texts.secondThreshold}, CZK'));
      await check(ThresholdForm);
      await back();
      await back();
      await app.tap(find.text(texts.accounts));
      await app.tap(find.text(texts.addAccount));
      await openScreen(app, AccountFormScreen);
      await app.tap(find.textContaining('CZK'));
      await check(AccountFormScreen);
      expect(find.text('${texts.accountBalance}, CZK'), findsOneWidget);

      expect(broken, isEmpty);
    });
  }
}
