import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show FilledButton, Icons;
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/exchange/assign_exchange_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';

import '../../support/app_harness.dart';
import 'exchange_support.dart';

const _off = 'The module “Second currency” is off';
const _exchangeOff =
    '$_off: turn it on in the settings to change this exchange';

/// The screens that are open while another device turns the second currency off
/// (S-25b, AC-133).
void main() {
  /// The form that [button] opens.
  Future<void> openForm(AppHarness app, String button) async {
    await app.tap(find.text(button));
    await app.waitFor(find.byType(CommandForm));
    await app.settle();
    await app.tester.pumpAndSettle();
  }

  /// The page of one side of an exchange.
  Future<void> openExchangeSide(
    AppHarness app,
    String name,
    String amount,
  ) async {
    app.addTrade(app.addMoney());
    await app.openFeedTab();
    await app.openSide(name, amount);
  }

  /// The page of an expense of 300 crowns.
  Future<void> openExpense(AppHarness app, {bool isWaiting = false}) async {
    final id = app.server.addTransaction(
      app.addMoney().crowns,
      -30000,
      at: '2026-12-20T10:00:00.000Z',
      on: '2026-12-20',
      columns: {'kind': 'large', 'merchant': 'Bookshop'},
    );
    if (isWaiting) app.server.addToReview(id);
    await app.openFeedTab();
    await app.openSide('Crowns', '-300.00');
  }

  /// By name and the type of the command, each with a form that can be sent.
  final forms = <(String, String), Future<void> Function(AppHarness app)>{
    ('a new exchange', 'recordExchange'): (app) async {
      app.addMoney();
      await app.openFeedTab();
      await app.openExchange();
      await app.typeAmounts('400', '9000');
    },
    ('a corrected exchange', 'editTransaction'): (app) async {
      await openExchangeSide(app, 'Card', '-400.00');
      await openForm(app, 'Edit');
      await app.typeAmounts('390', '9000');
    },
    ('an exchange of the review', 'recordExchange'): (app) async {
      final money = app.addMoney();
      for (final (account, minor) in [
        (money.card, -40000),
        (money.crowns, 900000),
      ]) {
        app.server.addToReview(
          app.server.addTransaction(
            account,
            minor,
            at: '2026-12-24T10:00:00.000Z',
            on: '2026-12-24',
            columns: {'kind': 'large'},
          ),
        );
      }
      await app.openFeedTab();
      await app.tap(find.byIcon(Icons.inbox_outlined).last);
      await app.waitFor(find.byType(ReviewSection));
      await app.settle();
      await app.tester.pumpAndSettle();
      await app.tap(find.text('Something else').first);
      await app.waitFor(find.byType(AssignScreen));
      await app.tap(find.text('Exchange'));
      await app.waitFor(find.byType(AssignExchangeScreen));
      await app.settle();
    },
    ('another answer for a side', 'assign'): (app) async {
      await openExchangeSide(app, 'Card', '-400.00');
      await openForm(app, 'Change what it was');
      await app.tap(find.text('Other large'));
    },
    ('an undone exchange', 'unassign'): (app) async {
      await openExchangeSide(app, 'Card', '-400.00');
      await openForm(app, 'Cancel assignment');
    },
    ('an undone exchange, from its other side', 'unassign'): (app) async {
      await openExchangeSide(app, 'Crowns', '+9,000.00');
      await openForm(app, 'Cancel assignment');
    },
    ('a deleted exchange', 'deleteTransaction'): (app) async {
      await openExchangeSide(app, 'Card', '-400.00');
      await openForm(app, 'Delete');
    },
    (
      'a deleted exchange, from its other side',
      'deleteTransaction',
    ): (app) async {
      await openExchangeSide(app, 'Crowns', '+9,000.00');
      await openForm(app, 'Delete');
    },
    ('a new account', 'createAccount'): (app) async {
      app.server
        ..turnOnSecond()
        ..addAccount('Card', minor: 100000);
      await app.openFeedTab();
      await app.openMoreTab();
      await app.tap(find.text('Exchange'));
      await app.waitFor(find.text('Add an account'));
      await openForm(app, 'Add an account');
      await app.tester.enterText(app.field('Name'), 'Crowns');
      await app.tester.enterText(app.field('On it right now, CZK'), '9000');
    },
    ('the first answer in the second currency', 'assign'): (app) async {
      await openExpense(app, isWaiting: true);
      await openForm(app, 'Say what it was');
      expect(find.text('Mark as everyday'), findsOneWidget);
      await app.tap(find.text('Other large'));
    },
    ('another answer in the second currency', 'assign'): (app) async {
      await openExpense(app);
      await openForm(app, 'Change what it was');
      await app.tap(find.text('Other large'));
    },
    ('a corrected transaction', 'editTransaction'): (app) async {
      await openExpense(app);
      await openForm(app, 'Edit');
      await app.tester.enterText(app.field('Amount, CZK'), '310');
    },
    ('a deleted transaction', 'deleteTransaction'): (app) async {
      await openExpense(app);
      await openForm(app, 'Delete');
    },
  };

  /// Nothing of the second currency is on the screen, only that it is off.
  void expectOff(AppHarness app) {
    expect(find.text('Open the settings'), findsOneWidget);
    for (final text in ['Crowns', 'CZK', '9,000', '9000', '300', 'Bookshop']) {
      expect(app.texts, isNot(contains(text)), reason: text);
    }
  }

  Finder offBlock() => find.textContaining(_off);

  for (final MapEntry(key: (name, type), value: open) in forms.entries) {
    for (final isBackOn in [true, false]) {
      testApp('S-25b: $name is sent once after a lost answer, '
          'the module is on again: $isBackOn', (tester, app) async {
        await open(app);
        await tester.pump();
        final ids = <String>{};
        app.server
          ..onCommand = ids.add
          // Else the screen sees that it is done.
          ..commandRefusal = {'unassign', 'deleteTransaction'}.contains(type)
              ? ('moduleDisabled', const {})
              : null
          ..losesAnswerTo = 'POST /v1/commands';
        final form = tester.state(find.byType(CommandForm));
        await app.submit();
        await app.waitUntil(() => app.server.losesAnswerTo == null);
        await app.waitUntil(() => app.canSubmit);
        app.server.commandRefusal = null;

        app.server.turnOffSecond();
        await app.waitFor(offBlock());
        expectOff(app);
        expect(find.text('Try again'), findsOneWidget);
        expect(app.canSubmit, isTrue);

        if (isBackOn) {
          app.server
            ..turnOnSecond()
            ..change();
          await app.waitUntil(() => offBlock().evaluate().isEmpty);
        }
        await app.submit();
        await app.waitUntil(() => !form.mounted);

        expect(ids, hasLength(1));
        expect(app.server.applied.single['type'], type);
      });
    }

    testApp('S-25b: $name cannot be sent while the module is off', (
      tester,
      app,
    ) async {
      await open(app);
      await tester.pump();
      expect(app.canSubmit, isTrue);

      app.server.turnOffSecond();
      await app.waitFor(offBlock());
      expectOff(app);
      expect(
        tester
            .widgetList<FilledButton>(find.byType(FilledButton))
            .where((button) => button.enabled),
        isEmpty,
      );
      expect(find.text('Mark as everyday'), findsNothing);

      app.server
        ..turnOnSecond()
        ..change();
      await app.waitUntil(() => offBlock().evaluate().isEmpty);
      expect(app.canSubmit, isTrue);
    });
  }

  testApp('S-25b: a hidden transaction and its history are not gone', (
    tester,
    app,
  ) async {
    await openExpense(app);
    app.server.turnOffSecond();
    await app.waitFor(find.text(_off));
    expectOff(app);

    await app.back();
    await app.waitFor(find.byType(HistoryScreen));
    expect(find.text(_off), findsOneWidget);
    expectOff(app);

    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('Bookshop'));
  });

  testApp('a stale hold of an exchange says what becomes of it', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final trade = app.addTrade(money, day: '2026-12-01');
    app.server.transactions[trade.from]!.addAll({
      'source': 'notification',
      'status': 'hold',
    });
    await app.openFeedTab();
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('What became of this hold?'));
    expect(
      find.textContaining('the exchange is taken apart, and the other'),
      findsOneWidget,
    );
    expect(find.textContaining('one side of a transfer'), findsNothing);
    expect(isEnabled(tester, 'Cancelled by the bank'), isTrue);

    // Nobody sees the other side now, and the server refuses.
    app.server.turnOffSecond();
    await app.waitFor(find.textContaining('“Second currency” on in'));
    expect(isEnabled(tester, 'Cancelled by the bank'), isFalse);
    await app.tap(find.text('Keep'));
    await app.waitFor(find.text('-400.00: the hold stays'));
  });

  testApp('a refusal names the module', (tester, app) async {
    await openExchangeSide(app, 'Card', '-400.00');
    await openForm(app, 'Cancel assignment');
    app.server.commandRefusal = (
      'moduleDisabled',
      const {'module': 'secondCurrency'},
    );
    await app.submit();
    await app.waitFor(find.text(_off));
    expect(find.text(_exchangeOff), findsNothing);

    // An older server does not say which one.
    app.server.commandRefusal = ('moduleDisabled', const {});
    await app.submit();
    await app.waitFor(find.text('This module is off'));
  });
}
