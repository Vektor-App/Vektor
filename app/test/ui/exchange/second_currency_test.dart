import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, Switch;
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/plan/payment_form_screen.dart';
import 'package:vektor_app/src/ui/settings/currency_screen.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_app/src/ui/theme.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart' show archive, choose, openEntry, regular;
import 'exchange_support.dart';

const _note =
    'The balances of these accounts are not part of the forecast or '
    '“can spend”: they are in another currency, and nothing is converted.';
const _title = 'Second currency, CZK';

/// Where the money in the second currency is shown, and where it is not (UC-21,
/// UC-24).
void main() {
  double topOf(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testApp('S-22a: the feed has it apart, with the exchanges of the period', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    app
      ..addTrade(money)
      ..addTrade(money, day: '2026-12-15')
      // Of the period before.
      ..addTrade(money, day: '2026-12-14');
    app.server.addExchange(
      app.server.addTransaction(money.purse, -225000, on: '2026-12-21'),
      app.server.addTransaction(money.cash, 10000, on: '2026-12-21'),
    );
    await app.openFeedTab();

    // The euros of two accounts, and no crown.
    expect(find.text('1,200.00 until payout'), findsOneWidget);
    await app.waitFor(find.text('Exchange into the second currency'));
    expect(find.text('800.00\u00A0EUR'), findsOneWidget);
    expect(find.text('Exchange from the second currency'), findsOneWidget);
    expect(find.text('+100.00\u00A0EUR'), findsOneWidget);
    expect(find.text(_note), findsOneWidget);
    // Its accounts are under its title, the others are above it.
    final title = topOf(tester, _title);
    expect(topOf(tester, 'Card'), lessThan(title));
    expect(topOf(tester, 'Crowns'), greaterThan(title));
    // The note is of the accounts, so the exchanges are after it.
    expect(topOf(tester, _note), greaterThan(topOf(tester, 'Purse')));
    expect(
      topOf(tester, _note),
      lessThan(topOf(tester, 'Exchange into the second currency')),
    );

    app.server.turnOffSecond();
    await app.waitUntil(() => find.text('Crowns').evaluate().isEmpty);
    for (final text in ['Purse', _title, _note, '+100.00\u00A0EUR']) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(find.text('1,200.00 until payout'), findsOneWidget);
    await app.openMoreTab();
    expect(find.text('Exchange'), findsNothing);
    expect(find.text('2 accounts'), findsOneWidget);

    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('last on Dec 21'));
    expect(find.text('Exchange'), findsOneWidget);
    expect(find.text('4 accounts'), findsOneWidget);
  });

  testApp('with money only in the second currency the feed asks for more', (
    tester,
    app,
  ) async {
    app.server
      ..turnOnSecond()
      ..addAccount('Crowns', minor: 200000, isSecond: true);
    await app.openFeedTab();

    expect(find.text('Add an account and the current balance'), findsNothing);
    expect(find.text('Add an account in the main currency'), findsOneWidget);
    expect(
      find.text(
        '“Can spend” and the forecast are counted in the main currency only.',
      ),
      findsOneWidget,
    );
    expect(find.text('2,000.00'), findsOneWidget);
    expect(find.text('0.00'), findsOneWidget);
  });

  testApp('its exchanges stay in the feed when its accounts are archived', (
    tester,
    app,
  ) async {
    app.server
      ..turnOnSecond()
      ..editFeed = regular;
    final card = app.server.addAccount('Card', minor: 100000);
    final crowns = app.server.addAccount(
      'Crowns',
      minor: 200000,
      isSecond: true,
    );
    app.addTrade((card: card, cash: card, crowns: crowns, purse: crowns));
    await app.openFeedTab();
    await app.waitFor(find.text('400.00\u00A0EUR'));

    await archive(app, crowns);
    await app.waitUntil(() => find.text('Crowns').evaluate().isEmpty);
    await tester.pumpAndSettle();
    // No amount in crowns is left, so the title has no code.
    expect(find.text('Second currency'), findsOneWidget);
    expect(find.text('Exchange into the second currency'), findsOneWidget);
    expect(find.text('400.00\u00A0EUR'), findsOneWidget);
    // There is no balance to speak of.
    expect(find.text(_note), findsNothing);
    expect(find.text('Neither spending nor income.'), findsOneWidget);

    app.server.turnOffSecond();
    await app.waitUntil(() => find.text('Second currency').evaluate().isEmpty);
    expect(find.text('400.00\u00A0EUR'), findsNothing);
  });

  testApp('with one currency there is no gap and no code in the feed', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card', minor: 100000)
      ..addClosedPeriod('2026-11-15', '2026-12-15')
      ..addOpenPeriod('2026-12-15');
    await app.openFeedTab();
    await app.waitFor(find.text('Closed periods'));

    double gapAfterCard() =>
        tester
            .getTopLeft(
              find
                  .ancestor(
                    of: find.text('Closed periods'),
                    matching: find.byType(AppCard),
                  )
                  .first,
            )
            .dy -
        tester
            .getBottomLeft(
              find
                  .ancestor(
                    of: find.byType(AccountLink),
                    matching: find.byType(AppCard),
                  )
                  .first,
            )
            .dy;

    expect(gapAfterCard(), AppSpace.betweenCards);
    expect(app.texts, isNot(contains('EUR')));
  });

  testApp('the accounts are in a group of their own', (tester, app) async {
    app
      ..addMoney()
      ..server.addAccount('Pillow', type: 'savings', minor: 500000)
      ..server.addAccount(
        'Chest',
        type: 'savings',
        minor: 30000,
        isSecond: true,
      );
    await app.openFeedTab();
    await app.openMoreTab();
    await app.tap(find.text('Accounts'));
    await app.waitFor(find.byType(AccountsScreen));
    await app.settle();

    final tops = [
      for (final text in ['Everyday', 'Card', 'Savings', 'Pillow'])
        topOf(tester, text),
      for (final text in [_title, 'Chest']) topOf(tester, text),
    ];
    expect(tops, [...tops]..sort());
    expect(
      find.descendant(
        of: find.byType(AccountsScreen),
        matching: find.byType(AccountLink),
      ),
      findsNWidgets(6),
    );
  });

  testApp('only what is in two currencies says which one it is', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    app.server
      ..addTransaction(money.card, -5000)
      ..addTransaction(money.crowns, -7000);
    await app.openFeedTab();
    for (final (name, amount, note, summary) in [
      ('Card', '-50.00', 'everyday', 'Card\n'),
      (
        'Crowns',
        '-70.00',
        'everyday, in the second currency, CZK',
        'Crowns, CZK\n',
      ),
    ]) {
      await app.openSide(name, amount);
      expect(find.textContaining(summary), findsOneWidget, reason: name);
      await app.back();
      expect(find.text(note), findsOneWidget, reason: name);
      await app.back();
    }
  });

  testApp('an entry is in the currency of its account', (tester, app) async {
    final money = app.addMoney();
    await app.openFeedTab();
    await openEntry(app);
    await tester.enterText(app.field('Amount'), '45');
    await choose(app, 'Card', 'Crowns');
    // Between the currencies it is an exchange.
    await app.tap(find.text('Transfer'));
    await tester.pump();
    expect(find.text('Purse'), findsOneWidget);
    expect(find.text('Cash'), findsNothing);
    await app.tap(find.text('Purse'));
    await app.waitFor(find.text('Search'));
    expect(find.text('Card'), findsNothing);
    expect(find.text('Cash'), findsNothing);
    await app.back();
    expect(
      find.text(
        'Between two currencies it is an exchange: '
        'open “More”, then “Exchange”.',
      ),
      findsOneWidget,
    );
    await choose(app, 'Crowns', 'Card');
    expect(find.text('Cash'), findsOneWidget);
    await choose(app, 'Card', 'Crowns');
    await app.tap(find.text('Expense'));
    await tester.pump();

    // S-25b: the account is hidden, not deleted.
    app.server.turnOffSecond();
    await app.waitFor(find.text('The module “Second currency” is off'));
    expect(find.textContaining('was deleted'), findsNothing);
    expect(app.canSubmit, isFalse);
    app.server
      ..turnOnSecond()
      ..change();
    await app.waitUntil(() => app.canSubmit);

    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    expect(app.lastPayload, containsPair('accountId', money.crowns));
    expect(
      app.lastPayload,
      containsPair('amount', {'minor': -4500, 'currency': 'CZK'}),
    );
  });

  testApp('a balance is in the currency and by the limit of its account', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    await app.openFeedTab();
    await app.tap(find.widgetWithText(AccountLink, 'Crowns'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.settle();
    await app.tap(find.text('Enter a balance'));
    await app.waitFor(find.byType(BalanceScreen));
    await app.settle();
    // 300 is large for the euros only.
    await tester.enterText(app.field('In the account now, CZK'), '1700');
    await tester.pump();
    expect(find.textContaining('at or above your threshold'), findsNothing);
    expect(find.textContaining('everyday'), findsNothing);
    await tester.enterText(app.field('In the account now, CZK'), '8000');
    await tester.pump();
    expect(
      find.textContaining('at or above your threshold of 5,000.00'),
      findsOneWidget,
    );
    await tester.enterText(app.field('In the account now, CZK'), '1700');
    await tester.pump();
    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    expect(app.lastPayload, containsPair('accountId', money.crowns));
    expect(
      app.lastPayload,
      containsPair('amount', {'minor': 170000, 'currency': 'CZK'}),
    );
  });

  testApp('the plan does not offer its accounts', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.settle();
    await tester.pumpAndSettle();
    await app.tap(find.text('Add a payment'));
    await app.waitFor(find.byType(PaymentFormScreen));
    await app.settle();
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('Search'));
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('Crowns'), findsNothing);
    expect(find.text('Purse'), findsNothing);
  });

  testApp('a closed period has the exchanges of its days', (tester, app) async {
    final money = app.addMoney();
    app
      ..addTrade(money, day: '2026-12-01')
      ..addTrade(money);
    app.server
      ..addClosedPeriod('2026-11-15', '2026-12-15')
      ..addOpenPeriod('2026-12-15');
    await app.openFeedTab();
    await app.tap(find.text('Closed periods'));
    await app.settle();
    await tester.pumpAndSettle();
    await app.tap(find.textContaining('Nov 15'));
    await app.waitFor(find.text('Exchange into the second currency'));
    expect(find.text('400.00\u00A0EUR'), findsOneWidget);
    expect(find.text('Neither spending nor income.'), findsOneWidget);

    app.server.turnOffSecond();
    await app.waitUntil(
      () => find.text('Exchange into the second currency').evaluate().isEmpty,
    );
  });

  group('the settings', () {
    Future<void> openSettings(AppHarness app) async {
      await app.openMoreTab();
      await app.tap(find.text('Settings'));
      await app.waitFor(find.byType(SettingsScreen));
      await app.settle();
    }

    Finder switchOf(WidgetTester tester) => find.byType(Switch).at(1);

    testApp('S-3c: turning the module on asks for the currency first', (
      tester,
      app,
    ) async {
      app.server
        ..settings['modules'] = ['debts']
        ..addAccount('Card', minor: 100000);
      await app.openFeedTab();
      await openSettings(app);
      expect(tester.widget<Switch>(switchOf(tester)).value, isFalse);
      await app.tap(find.text('Second currency'));
      await app.waitFor(find.byType(CurrencyScreen));
      await app.settle();
      expect(app.server.applied, isEmpty);
      expect(app.canSubmit, isFalse);
      await app.tap(find.text('Choose'));
      await app.waitFor(find.text('Search'));
      // The two are never the same.
      await tester.enterText(app.field('Search'), 'eur');
      await tester.pump();
      expect(find.text('EUR €'), findsNothing);
      await tester.enterText(app.field('Search'), 'czk');
      await tester.pump();
      await app.tap(find.textContaining('CZK').last);
      await tester.pumpAndSettle();
      expect(app.canSubmit, isFalse);
      await tester.enterText(
        app.field('Large in the second currency, CZK'),
        '5000',
      );
      await tester.pump();
      await app.submit();
      await app.waitUntil(() => find.byType(CurrencyScreen).evaluate().isEmpty);
      expect(app.lastPayload, {
        'secondCurrency': 'CZK',
        'thresholds': {
          'primary': {'minor': 20000, 'currency': 'EUR'},
          'second': {'minor': 500000, 'currency': 'CZK'},
        },
        'module': {'name': 'secondCurrency', 'isOn': true},
      });
      expect(app.server.settings['modules'], ['debts', 'secondCurrency']);
      await app.waitUntil(() => tester.widget<Switch>(switchOf(tester)).value);
    });

    testApp('S-25b: it is turned off and on again with one press', (
      tester,
      app,
    ) async {
      app.addMoney();
      await app.openFeedTab();
      await openSettings(app);
      expect(find.text('CZK Kč'), findsOneWidget);
      expect(find.textContaining('5,000.00'), findsOneWidget);

      await app.tap(find.text('Separate accounts and exchange'));
      await app.waitUntil(() => app.server.applied.length == 1);
      await app.waitUntil(() => !tester.widget<Switch>(switchOf(tester)).value);
      expect(app.lastPayload, {
        'module': {'name': 'secondCurrency', 'isOn': false},
      });
      await app.settle();
      await app.tap(find.text('Separate accounts and exchange'));
      await app.waitUntil(() => tester.widget<Switch>(switchOf(tester)).value);
      // The currency is not asked for again.
      expect(app.lastPayload, {
        'module': {'name': 'secondCurrency', 'isOn': true},
      });
    });

    testApp('with an account in it the currency stays', (tester, app) async {
      app.addMoney();
      await app.openFeedTab();
      await openSettings(app);
      expect(
        find.textContaining('there is already an account in it'),
        findsWidgets,
      );
    });
  });
}
