import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/exchange/exchange_form_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart' show archive, choose;
import '../history/history_support.dart' show became;
import 'exchange_support.dart';

const _bothNeeded = 'Both real amounts are needed.';

void main() {
  testApp('S-22: AC-136: an exchange that is entered by hand', (
    tester,
    app,
  ) async {
    final (:card, :crowns, cash: _, purse: _) = app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    expect(app.canSubmit, isFalse);
    expect(find.textContaining('Rate'), findsNothing);
    // Heard apart as well.
    expect(app.field('Amount, EUR'), findsOneWidget);
    expect(app.field('Amount, CZK'), findsOneWidget);

    // One amount is not enough, and a zero is none.
    await app.typeAmounts('400', '');
    expect(app.canSubmit, isFalse);
    expect(find.text(_bothNeeded), findsOneWidget);
    await app.typeAmounts('400', '0');
    expect(app.canSubmit, isFalse);

    await app.typeAmounts('400', '9000');
    expect(find.text(_bothNeeded), findsNothing);
    expect(find.text('22.5'), findsOneWidget);
    expect(find.text('Rate, CZK per 1 EUR'), findsOneWidget);
    expect(
      find.text('Exchange into the second currency: 400.00\u00A0EUR'),
      findsOneWidget,
    );
    expect(
      find.text('A separate line of the period, not everyday spending.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitUntil(
      () => find.byType(ExchangeFormScreen).evaluate().isEmpty,
    );
    expect(app.lastPayload, {
      'from': {
        'accountId': card,
        'amount': {'minor': 40000, 'currency': 'EUR'},
      },
      'to': {
        'accountId': crowns,
        'amount': {'minor': 900000, 'currency': 'CZK'},
      },
      'date': '2026-12-24',
    });
    await app.waitFor(find.text('last on Dec 24'));
  });

  testApp('back from the second currency, with other accounts', (
    tester,
    app,
  ) async {
    final (:cash, :crowns, card: _, purse: _) = app.addMoney();
    await app.openFeedTab();
    await app.openExchange();

    // The other side goes to the other currency by itself.
    await choose(app, 'Crowns', 'Purse');
    await choose(app, 'Card', 'Crowns');
    await choose(app, 'Card', 'Cash');
    await app.typeAmounts('9000', '400');
    expect(find.text('22.5'), findsOneWidget);
    expect(
      find.text('Exchange from the second currency: 400.00\u00A0EUR'),
      findsOneWidget,
    );
    expect(
      find.text('A separate line of the period, not income.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitUntil(() => app.server.exchanges.isNotEmpty);
    expect(
      app.lastPayload,
      containsPair('from', {
        'accountId': crowns,
        'amount': {'minor': 900000, 'currency': 'CZK'},
      }),
    );
    expect(
      app.lastPayload,
      containsPair('to', {
        'accountId': cash,
        'amount': {'minor': 40000, 'currency': 'EUR'},
      }),
    );
  });

  testApp('what is typed stays with its currency when the way turns', (
    tester,
    app,
  ) async {
    final (:cash, :purse, card: _, crowns: _) = app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    await app.typeAmounts('400', '9000');

    // Another account in the same currency changes nothing.
    await choose(app, 'Card', 'Cash');
    expect(app.typedIn('Amount, EUR'), '400');
    expect(app.typedIn('Amount, CZK'), '9000');

    await choose(app, 'Cash', 'Purse');
    expect(app.typedIn('Amount, CZK'), '9000');
    expect(app.typedIn('Amount, EUR'), '400');
    // The account that gave is the one that receives.
    expect(find.text('Cash'), findsOneWidget);
    expect(find.text('22.5'), findsOneWidget);
    expect(
      find.text('Exchange from the second currency: 400.00\u00A0EUR'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitUntil(() => app.server.exchanges.isNotEmpty);
    expect(app.lastPayload, {
      'from': {
        'accountId': purse,
        'amount': {'minor': 900000, 'currency': 'CZK'},
      },
      'to': {
        'accountId': cash,
        'amount': {'minor': 40000, 'currency': 'EUR'},
      },
      'date': '2026-12-24',
    });
  });

  testApp('it needs an account in each currency', (tester, app) async {
    app.server
      ..turnOnSecond()
      ..addAccount('Card', minor: 100000);
    await app.openFeedTab();
    await app.openMoreTab();
    await app.tap(find.text('Exchange'));
    await app.waitFor(
      find.text('An exchange needs an account in each currency'),
    );
    await app.tap(find.text('Add an account'));
    await app.waitFor(find.byType(AccountFormScreen));
    await app.settle();
    await tester.enterText(app.field('Name'), 'Crowns');
    await tester.enterText(app.field('On it right now, CZK'), '2000');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('I gave'));
    expect(app.lastPayload, containsPair('currencyRole', 'second'));
    expect(
      app.lastPayload,
      containsPair('balance', {'minor': 200000, 'currency': 'CZK'}),
    );
  });

  testApp('S-22c: AC-183: a correction asks for both amounts again', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final trade = app.addTrade(money);
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    expect(find.text('22.5'), findsOneWidget);
    await app.tap(find.text('Edit'));
    await app.waitFor(find.text('Edit the exchange'));
    await app.settle();
    expect(app.canSubmit, isFalse);
    expect(find.text('Nothing has changed yet.'), findsWidgets);

    await app.typeAmounts('400', '');
    expect(app.canSubmit, isFalse);
    expect(find.text(_bothNeeded), findsOneWidget);

    await app.typeAmounts('390', '8580');
    expect(became('22.5', '22'), findsOneWidget);
    expect(find.text('What will change'), findsOneWidget);
    await app.submit();
    await app.waitUntil(
      () => find.byType(ExchangeFormScreen).evaluate().isEmpty,
    );
    expect(app.lastPayload, {
      'transactionId': trade.from,
      'otherSideId': trade.to,
      'amount': {'minor': -39000, 'currency': 'EUR'},
      'otherAmount': {'minor': 858000, 'currency': 'CZK'},
    });

    // The history keeps the rate before.
    await app.waitFor(find.text('Rate changed, CZK per 1 EUR'));
    expect(became('22.5', '22'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
  });

  testApp('a lost answer: the same exchange is not made twice', (
    tester,
    app,
  ) async {
    app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    await app.typeAmounts('400', '9000');
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.textContaining('may have been saved'));
    final ids = <String>[];
    app.server.onCommand = ids.add;
    await app.submit();
    await app.waitUntil(
      () => find.byType(ExchangeFormScreen).evaluate().isEmpty,
    );

    expect(ids, hasLength(1));
    expect(app.server.applied, hasLength(1));
    expect(app.server.exchanges, hasLength(1));
  });

  testApp('a lost answer survives the archive of the only account', (
    tester,
    app,
  ) async {
    app.server
      ..turnOnSecond()
      ..addAccount('Card', minor: 100000);
    final crowns = app.server.addAccount(
      'Crowns',
      minor: 200000,
      isSecond: true,
    );
    await app.openFeedTab();
    await app.openExchange();
    await app.typeAmounts('400', '9000');
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.textContaining('may have been saved'));

    await archive(app, crowns);
    await app.settle();
    expect(find.text('Try again'), findsOneWidget);
    await app.submit();
    await app.waitUntil(
      () => find.byType(ExchangeFormScreen).evaluate().isEmpty,
    );
    expect(app.server.exchanges, hasLength(1));
  });

  testApp('without a connection nothing can be saved', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    await app.typeAmounts('400', '9000');
    expect(app.canSubmit, isTrue);

    await app.goOffline();
    await app.waitUntil(() => !app.canSubmit);
    expect(find.text('Server connection needed'), findsWidgets);
    expect(find.text('9000'), findsOneWidget);
  });

  testApp('an account that is gone is not replaced', (tester, app) async {
    final money = app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    await choose(app, 'Crowns', 'Purse');
    await app.typeAmounts('400', '9000');
    expect(app.canSubmit, isTrue);

    await archive(app, money.purse);
    await app.waitUntil(() => !app.canSubmit);
    expect(find.text('Purse'), findsOneWidget);
  });

  testApp('S-25b: the module is turned off meanwhile', (tester, app) async {
    app.addMoney();
    await app.openFeedTab();
    await app.openExchange();
    await choose(app, 'Crowns', 'Purse');
    await app.typeAmounts('400', '9000');

    app.server.turnOffSecond();
    await app.waitFor(find.text('The module “Second currency” is off'));
    expect(find.text('I gave'), findsNothing);
    expect(app.canSubmit, isFalse);

    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('9000'));

    // The server knows it before this device.
    app.server.commandRefusal = (
      'moduleDisabled',
      const {'module': 'secondCurrency'},
    );
    await app.submit();
    await app.waitFor(find.text('The module “Second currency” is off'));
    expect(find.text('I gave'), findsOneWidget);
    expect(app.server.exchanges, isEmpty);

    // The refusal goes when the module is back.
    app.server.turnOffSecond();
    await app.waitFor(find.text('Open the settings'));
    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('9000'));
    expect(find.text('The module “Second currency” is off'), findsNothing);
    expect(app.canSubmit, isTrue);
  });

  testApp('another device deletes the exchange that is corrected', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final trade = app.addTrade(money);
    await app.openFeedTab();
    await app.openSide('Crowns', '+9,000.00');
    await app.tap(find.text('Edit'));
    await app.waitFor(find.text('Edit the exchange'));

    app.server
      ..review(trade.from, null)
      ..change();
    await app.waitFor(find.text('This exchange is no longer there'));
    await app.back();
    expect(find.byType(TransactionScreen), findsOneWidget);
  });
}
