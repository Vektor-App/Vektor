import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, TextButton, TextField;
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/exchange/exchange_form_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart' show regular;

/// The accounts of [ExchangeHarness.addMoney].
typedef Money2 = ({String card, String cash, String crowns, String purse});

/// Today is Dec 24, 2026; the regular period began on the 15th.
extension ExchangeHarness on AppHarness {
  Object? get lastPayload => server.applied.last['payload'];

  /// 1,000 and 200 euros, 2,000 and 500 crowns. A transaction is large from 200
  /// euros or 5,000 crowns on.
  Money2 addMoney() {
    server
      ..turnOnSecond()
      ..editFeed = regular;

    return (
      card: server.addAccount('Card', minor: 100000),
      cash: server.addAccount('Cash', minor: 20000),
      crowns: server.addAccount('Crowns', minor: 200000, isSecond: true),
      purse: server.addAccount('Purse', minor: 50000, isSecond: true),
    );
  }

  /// 400 euros of the card for 9,000 crowns, on [day].
  ({String id, String from, String to}) addTrade(
    Money2 money, {
    String day = '2026-12-20',
    bool wasInReview = false,
  }) {
    final from = server.addTransaction(
      money.card,
      -40000,
      at: '${day}T10:00:00.000Z',
      on: day,
    );
    final to = server.addTransaction(
      money.crowns,
      900000,
      at: '${day}T10:00:00.000Z',
      on: day,
    );
    if (wasInReview) server.addToReview(from);

    return (id: server.addExchange(from, to), from: from, to: to);
  }

  Future<void> openFeedTab({
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    await show(
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await signIn();
    await waitFor(find.byType(AccountRow));
    await settle();
  }

  Future<void> openMoreTab() async {
    await tap(find.byIcon(Icons.more_horiz_rounded));
    await settle();
    await tester.pumpAndSettle();
  }

  /// From "More".
  Future<void> openExchange() async {
    await openMoreTab();
    await tap(find.text('Exchange'));
    await waitFor(find.byType(ExchangeFormScreen));
    await waitFor(find.text('I gave'));
  }

  /// The page of the transaction with [amount] on the account [name].
  Future<void> openSide(String name, String amount) async {
    await tap(find.widgetWithText(AccountLink, name));
    await waitFor(find.byType(HistoryScreen));
    await waitFor(find.text(amount));
    await tap(find.text(amount));
    await waitFor(find.byType(TransactionScreen));
    await settle();
    await tester.pumpAndSettle();
  }

  Future<void> back() async {
    await tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
  }

  /// The amount of the [index]th card of the form, of whichever currency.
  Finder amountAt(int index) => find
      .descendant(
        of: find.ancestor(
          of: find.textContaining('Amount, '),
          matching: find.byType(MergeSemantics),
        ),
        matching: find.byType(TextField),
      )
      .at(index);

  /// What is typed in the field with [label].
  String typedIn(String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  Future<void> typeAmounts(String from, String to) async {
    await tester.enterText(amountAt(0), from);
    await tester.enterText(amountAt(1), to);
    await tester.pump();
  }

  /// Every text on the screen, also under the edge.
  String get texts => [
    for (final widget in tester.widgetList<RichText>(find.byType(RichText)))
      widget.text.toPlainText(),
  ].join(' | ');
}

/// Whether the button with [label] can be pressed.
bool isEnabled(WidgetTester tester, String label) => tester
    .widget<TextButton>(
      find.ancestor(of: find.text(label), matching: find.byType(TextButton)),
    )
    .enabled;
