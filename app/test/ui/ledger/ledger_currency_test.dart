import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/ledger/break_link_screen.dart';
import 'package:vektor_app/src/ui/ledger/delete_record_screen.dart';
import 'package:vektor_app/src/ui/ledger/ledger_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_app/src/ui/ledger/shares_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart' show openEntry;
import 'ledger_support.dart';

/// Ledgers in the second currency: the main one is EUR, that one CZK.
void main() {
  const apart =
      'Not part of your everyday spending, the forecast or “can spend”.';
  const hidden =
      'This ledger is in your second currency: turn the module on to see it';
  const off = 'The module “Second currency” is off';

  late String card;
  late String crowns;
  late String sam;

  void prepare(AppHarness app, {String currency = 'CZK'}) {
    final server = app.server..turnOnSecond();
    card = server.addAccount('Card', minor: 80000);
    crowns = server.addAccount('Crowns', minor: 800000, isSecond: true);
    sam = server.addPair('sam', PairStatus.active, currency: currency);
    app.turnOnPairs();
  }

  Object money(int minor) => {'minor': minor, 'currency': 'CZK'};

  Future<void> back(AppHarness app) async {
    await app.tap(find.byTooltip('Back'));
    await app.tester.pumpAndSettle();
  }

  testApp('AC-205: a ledger in the second currency: its amounts, its accounts '
      'and the line that it is apart', (tester, app) async {
    prepare(app);
    app.server.addShared(sam, 10000);
    await app.openLedger('sam');
    expect(find.text('sam owes you, CZK'), findsOneWidget);
    expect(find.text(apart), findsOneWidget);
    expect(find.text('Not part of “can spend”'), findsNothing);

    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount, CZK', '200');
    expect(became('50.00', '150.00'), findsOneWidget);
    await app.tap(find.text('Crowns'));
    await tester.pumpAndSettle();
    expect(find.text('Card'), findsNothing);
    expect(find.text('Cash, or before the app: no balance changes'), findsOne);
    await app.tap(find.text('Crowns').last);
    await tester.pumpAndSettle();
    await app.tap(find.text('Amounts'));
    await tester.pump();
    expect(app.field('You, CZK'), findsOneWidget);
    await app.tap(find.text('Equal'));
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastSent, [
      'recordSharedExpense',
      {
        'pairId': sam,
        'amount': money(20000),
        'date': '2026-12-24',
        'payer': 'me',
        'shares': {'type': 'equal'},
        'accountId': crowns,
      },
    ]);

    await app.open(find.text('Open').first, RecordScreen);
    expect(find.text('You paid, CZK'), findsOneWidget);
    await app.open(find.text('Your transaction'), TransactionScreen);
    expect(find.text('sam owes you 150.00\u00A0CZK'), findsOneWidget);
    await back(app);
    await app.open(find.text('Delete'), DeleteRecordScreen);
    expect(find.textContaining('200.00\u00A0CZK'), findsOneWidget);
  });

  testApp('without an account nothing is said of the everyday spending there', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(sam, 10000);
    await app.openLedger('sam');
    await app.open(find.text('Settle up'), RecordFormScreen);
    expect(find.text('sam gave you, CZK'), findsOneWidget);
    await app.tap(find.text('Crowns'));
    await tester.pumpAndSettle();
    await app.tap(find.text('No account'));
    await tester.pumpAndSettle();

    expect(find.textContaining('everyday spending'), findsNothing);
    expect(
      find.textContaining('It only settles the shared balance.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Settled, CZK'));
    expect(app.lastSent, [
      'recordSettlement',
      {
        'pairId': sam,
        'amount': money(5000),
        'date': '2026-12-24',
        'payer': 'partner',
      },
    ]);
  });

  for (final hasSecond in [true, false]) {
    testApp('a ledger in the main currency says the code only to a user with '
        'two: $hasSecond', (tester, app) async {
      prepare(app, currency: 'EUR');
      if (!hasSecond) app.server.turnOffSecond();
      app.server.addShared(sam, 10000);
      await app.openLedger('sam');

      expect(
        find.text(hasSecond ? 'sam owes you, EUR' : 'sam owes you'),
        findsOneWidget,
      );
      expect(find.text('Not part of “can spend”'), findsOneWidget);
      await app.open(find.text('Record an expense'), RecordFormScreen);
      expect(app.field(hasSecond ? 'Amount, EUR' : 'Amount'), findsOneWidget);
      await app.tap(find.text('Card'));
      await tester.pumpAndSettle();
      expect(find.text('Crowns'), findsNothing);
    });
  }

  testApp(
    'AC-206: while the module is off there are no records and no balance, '
    'and the link can be broken',
    (tester, app) async {
      prepare(app);
      app.server
        ..addShared(sam, 14000)
        ..turnOffSecond();
      await app.openPairs();
      await app.open(find.text('sam'), LedgerScreen);
      expect(find.text(off), findsOneWidget);
      expect(find.text(hidden), findsOneWidget);
      expect(find.textContaining('140.00'), findsNothing);
      expect(find.textContaining('70.00'), findsNothing);
      expect(find.text('Record an expense'), findsNothing);

      await app.open(find.text('Break the link'), BreakLinkScreen);
      expect(find.text('Break the link with sam?'), findsOneWidget);
      expect(find.textContaining('owes you'), findsNothing);
      expect(find.text('Settled'), findsNothing);
      await app.submit();
      await app.waitFor(find.text('Read-only'));
      expect(app.lastSent, [
        'breakPair',
        {'pairId': sam},
      ]);
      expect(find.text('The link is broken'), findsWidgets);
      expect(find.text('Break the link'), findsNothing);
      expect(find.text(hidden), findsOneWidget);

      // What was recorded meanwhile is there with the module.
      app.server
        ..addShared(sam, 2000)
        ..turnOnSecond()
        ..change();
      await app.waitFor(find.text('sam owes you, CZK'));
      expect(find.text('80.00'), findsOneWidget);
    },
  );

  for (final hasSecond in [true, false]) {
    testApp('AC-206: a broken ledger in a currency that the user does not have '
        'any more can be read, the module is on: $hasSecond', (
      tester,
      app,
    ) async {
      prepare(app, currency: 'PLN');
      app.server
        ..addShared(sam, 14000)
        ..setPairStatus(sam, PairStatus.broken);
      if (!hasSecond) app.server.turnOffSecond();
      await app.openLedger('sam');

      expect(find.text('sam owes you, PLN'), findsOneWidget);
      expect(find.text('70.00'), findsOneWidget);
      expect(find.text('The final balance'), findsOneWidget);
      expect(find.text('Record an expense'), findsNothing);
      await app.open(find.text('Open'), RecordScreen);
      expect(find.text('You paid, PLN'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
    });
  }

  testApp('AC-206: the module goes while a screen of the ledger is open', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(sam, 14000, whatFor: 'Dinner');

    /// Takes the module away and gives it back.
    Future<void> check(Finder content) async {
      expect(content, findsWidgets);
      app.server.turnOffSecond();
      await app.waitFor(find.text(hidden));
      expect(content, findsNothing);
      app.server
        ..turnOnSecond()
        ..change();
      await app.waitFor(content);
    }

    await app.openLedger('sam');
    await check(find.text('Dinner, Dec 10, shared equally'));
    await app.open(find.text('Open'), RecordScreen);
    await check(find.text('You paid, CZK'));
    await app.open(find.text('Edit'), RecordFormScreen);
    await app.type('Amount, CZK', '150');
    await check(find.text('150'));
    await back(app);
    await app.open(find.text('Delete'), DeleteRecordScreen);
    await check(find.text('It cannot be brought back.'));
    await back(app);
    await back(app);
    await app.open(find.text('Shares and the link'), SharesScreen);
    await check(find.text('Usual shares'));
  });

  testApp('the threshold of its own currency says what becomes of a deleted '
      'record', (tester, app) async {
    prepare(app);
    // Large in euros, not in crowns.
    app.server.addShared(
      sam,
      100000,
      transactionId: app.server.addTransaction(crowns, -100000),
    );
    await app.openLedger('sam');
    await app.open(find.text('Open'), RecordScreen);
    await app.open(find.text('Delete'), DeleteRecordScreen);
    expect(find.textContaining('as everyday spending'), findsOneWidget);
  });

  /// "What was it?" of the transaction on the account [name].
  Future<void> openAssign(AppHarness app, String name) async {
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.tap(find.widgetWithText(AccountLink, name));
    await app.waitFor(find.byType(HistoryScreen));
    await app.open(find.text('Bistro'), TransactionScreen);
    await app.open(find.text('Change what it was'), AssignScreen);
  }

  String addLarge(AppHarness app, String account) => app.server.addTransaction(
    account,
    -900000,
    columns: {
      'kind': 'large',
      'merchant': 'Bistro',
      'assignment': const LargeOther().toJson(),
    },
  );

  testApp(
    'AC-205: a transaction is only for the ledgers in the currency of its '
    'account',
    (tester, app) async {
      prepare(app);
      final kim = app.server.addPair('kim', PairStatus.active);
      for (final (pair, whatFor) in [(kim, 'Euros'), (sam, 'Koruny')]) {
        app.server.addShared(
          pair,
          900000,
          whatFor: whatFor,
          date: '2026-12-24',
        );
      }
      final id = addLarge(app, crowns);
      await openAssign(app, 'Crowns');
      await app.open(find.text('Shared expense'), RecordFormScreen);
      expect(find.textContaining('Koruny'), findsOneWidget);
      expect(find.textContaining('Euros'), findsNothing);

      await app.tap(find.text('New record'));
      await tester.pump();
      expect(find.text('kim'), findsNothing);
      await app.submit();
      await app.waitUntil(() => app.server.applied.isNotEmpty);
      expect(app.lastSent, [
        'recordSharedExpense',
        {
          'pairId': sam,
          'amount': money(900000),
          'date': '2026-12-24',
          'payer': 'me',
          'shares': {'type': 'equal'},
          'transactionId': id,
        },
      ]);
    },
  );

  testApp('the module goes before a joint payer is chosen', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addPair('kim', PairStatus.active, currency: 'CZK');
    addLarge(app, crowns);
    await openAssign(app, 'Crowns');
    await app.open(find.text('Shared expense'), RecordFormScreen);
    expect(find.text('kim'), findsOneWidget);

    app.server.turnOffSecond();
    await app.waitFor(find.text(off));
    expect(find.text('kim'), findsNothing);
  });

  testApp('AC-205: without a ledger in the currency of the account there is '
      'nothing of it to choose', (tester, app) async {
    prepare(app);
    addLarge(app, card);
    await openAssign(app, 'Card');
    expect(find.text('Other large'), findsWidgets);
    expect(find.text('Shared expense'), findsNothing);
    expect(find.text('Settlement'), findsNothing);
  });

  testApp('an entry offers the ledgers in the currency of its account', (
    tester,
    app,
  ) async {
    prepare(app);
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await openEntry(app);
    expect(find.text('Shared expense'), findsNothing);

    await app.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Crowns').last);
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Amount, CZK'), '200');
    await app.tap(find.text('Shared expense'));
    await tester.pump();
    await app.open(find.text('Continue'), RecordFormScreen);
    expect(app.field('Amount, CZK'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      allOf([
        containsPair('pairId', sam),
        containsPair('amount', money(20000)),
        containsPair('accountId', crowns),
      ]),
    );
  });

  testApp('an entry on another account forgets the ledger of the first one', (
    tester,
    app,
  ) async {
    prepare(app, currency: 'EUR');
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '20');
    await app.tap(find.text('Shared expense'));
    await tester.pump();
    await app.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Crowns').last);
    await tester.pumpAndSettle();

    // The link is there, only not in this currency.
    expect(find.textContaining('is broken'), findsNothing);
    expect(find.text('Shared expense'), findsNothing);
    expect(app.canSubmit, isTrue);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('a ledger in the second currency in $language with a large font on '
        'a narrow phone', (tester, app) async {
      prepare(app);
      app.server.addShared(sam, 12345678, whatFor: 'Dinner');
      final locale = Locale(language);
      final texts = lookupAppLocalizations(locale);
      await loadNunito(tester);

      Future<void> check(String state) async {
        await app.settle();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
      }

      await app.openLedger(
        'sam',
        locale: locale,
        size: const Size(320, 640),
        textScale: 2,
      );
      await check('ledger');
      await app.open(find.text(texts.ledgerRecordExpense), RecordFormScreen);
      await check('form');
      await app.tap(find.byTooltip(texts.back));
      await tester.pumpAndSettle();
      app.server.turnOffSecond();
      await app.waitFor(find.text(texts.ledgerHidden));
      await check('off');
      await app.tap(find.byTooltip(texts.back));
      await app.waitFor(find.textContaining(texts.ledgerHidden));
      await check('list');
    });
  }
}
