import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons, Size;
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/exchange/assign_exchange_screen.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/review/review_section.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';
import '../entry/entry_support.dart' show archive;
import '../history/history_support.dart' show became;
import 'exchange_support.dart';

const _moduleOff =
    'The module “Second currency” is off: '
    'turn it on in the settings to change this exchange';
const _undoText =
    'The exchange is taken apart, both transactions stay. The other one waits '
    'in “Review”, and so does this one if it is large or was decided there.';

const _undoSplits =
    '“Undo” takes the exchange apart: '
    'both transactions stay and wait in “Review”.';

/// The transactions with an exchange: its page, the review and the duplicates
/// (UC-14, UC-21, UC-25).
void main() {
  Future<void> openReview(AppHarness app) async {
    await app.openFeedTab();
    await app.tap(find.byIcon(Icons.inbox_outlined).last);
    await app.waitFor(find.byType(ReviewSection));
    await app.settle();
    await app.tester.pumpAndSettle();
  }

  /// A large one that waits. Gives its id.
  String addWaiting(
    AppHarness app,
    String account,
    int minor, {
    String day = '2026-12-24',
  }) {
    final id = app.server.addTransaction(
      account,
      minor,
      at: '${day}T10:00:00.000Z',
      on: day,
      columns: {'kind': 'large'},
    );
    app.server.addToReview(id);

    return id;
  }

  testApp('AC-183: the page of a side has both amounts, and deletes both', (
    tester,
    app,
  ) async {
    // After the balances.
    final trade = app.addTrade(app.addMoney(), day: '2026-12-24');
    await app.openFeedTab();
    await app.openSide('Crowns', '+9,000.00');
    expect(find.text('Exchange from Card'), findsOneWidget);
    expect(find.text('exchange'), findsOneWidget);
    expect(find.textContaining('Crowns, CZK\n'), findsOneWidget);
    for (final text in ['I gave, EUR', '400.00', 'I received, CZK', '22.5']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.settle();
    expect(find.text('Delete the exchange?'), findsOneWidget);
    // Each side in its own currency.
    expect(find.textContaining('Card, EUR\n'), findsOneWidget);
    expect(find.textContaining('Crowns, CZK\n'), findsOneWidget);
    expect(find.text('Card, EUR'), findsOneWidget);
    expect(find.text('Crowns, CZK'), findsOneWidget);
    expect(became('1,000.00', '1,400.00'), findsOneWidget);
    expect(became('2,000.00', '-7,000.00'), findsOneWidget);
    expect(find.textContaining('will count as everyday'), findsNothing);
    await app.submit();
    await app.waitFor(find.byType(HistoryScreen));
    expect(app.lastPayload, {
      'transactionId': trade.to,
      'otherSideId': trade.from,
    });
    expect(app.server.exchanges, isEmpty);
  });

  testApp('the deletion says what counts then, with its currency', (
    tester,
    app,
  ) async {
    // The balances have it already.
    app.addTrade(app.addMoney());
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    await app.tap(find.text('Delete'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await app.settle();
    for (final text in [
      'Card stays 1,000.00\u00A0EUR',
      'Crowns stays 2,000.00\u00A0CZK',
      '400.00\u00A0EUR will count as everyday spending.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  for (final wasInReview in [true, false]) {
    testApp('S-22b: undoing it says what becomes of the other side, '
        '${wasInReview ? 'from the review' : 'entered as one'}', (
      tester,
      app,
    ) async {
      app.addTrade(app.addMoney(), wasInReview: wasInReview);
      await app.openFeedTab();
      await app.openSide('Card', '-400.00');
      await app.tap(
        find.text(wasInReview ? 'Back to review' : 'Cancel assignment'),
      );
      await app.waitFor(find.byType(CancelAssignmentScreen));
      await app.settle();
      expect(find.text(_undoText), findsOneWidget);
      expect(find.textContaining('Card, EUR\n'), findsOneWidget);
      expect(app.server.applied, isEmpty);

      await app.submit();
      await app.waitUntil(() => app.server.exchanges.isEmpty);
      await app.waitFor(find.byType(TransactionScreen));
      await app.waitFor(
        find.textContaining(
          'The exchange is taken apart, its other transaction waits in '
          '“Review”.',
        ),
      );
      expect(find.text('22.5'), findsNothing);
    });
  }

  testApp('another answer says that the exchange goes', (tester, app) async {
    final trade = app.addTrade(app.addMoney());
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    await app.tap(find.text('Change what it was'));
    await app.waitFor(find.byType(AssignScreen));
    await app.settle();
    expect(
      find.textContaining('The exchange is then taken apart'),
      findsOneWidget,
    );
    // It is one already.
    expect(find.text('Exchange'), findsNothing);
    await app.tap(find.text('Other large'));
    await app.submit();
    await app.waitUntil(() => app.server.exchanges.isEmpty);
    expect(app.server.transactions[trade.to]!['assignment'], isNull);
  });

  testApp('S-25b: while the module is off nothing of it can be changed', (
    tester,
    app,
  ) async {
    app.addTrade(app.addMoney());
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    expect(find.text('Change what it was'), findsOneWidget);

    app.server.turnOffSecond();
    await app.waitFor(find.text(_moduleOff));
    for (final text in [
      'Change what it was',
      'Cancel assignment',
      'Edit',
      'Delete',
      '22.5',
      'I received, CZK',
    ]) {
      expect(find.text(text), findsNothing, reason: text);
    }
    expect(app.texts, isNot(contains('Crowns')));
    expect(app.texts, isNot(contains('CZK')));
    expect(app.texts, isNot(contains('EUR')));
    // It is still no everyday spending.
    expect(find.text('exchange'), findsOneWidget);

    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('Change what it was'));
    expect(find.text('22.5'), findsOneWidget);
  });

  for (final (what, open, screen) in [
    ('the deletion', 'Delete', DeleteTransactionScreen),
    ('the undo', 'Cancel assignment', CancelAssignmentScreen),
    ('another answer', 'Change what it was', AssignScreen),
  ]) {
    testApp('S-25b: the module is turned off before $what is confirmed', (
      tester,
      app,
    ) async {
      app.addTrade(app.addMoney());
      await app.openFeedTab();
      await app.openSide('Card', '-400.00');
      await app.tap(find.text(open));
      await app.waitFor(find.byType(screen));
      await app.settle();

      app.server.turnOffSecond();
      await app.waitFor(find.text(_moduleOff));
      expect(app.canSubmit, isFalse);
      expect(find.text(_undoText), findsNothing);
    });
  }

  testApp('with an archived account it can be deleted, but not undone', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    app.addTrade(money);
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    await archive(app, money.crowns);
    await app.waitFor(
      find.text(
        'One of its accounts is in the archive: '
        'restore it to make this something else',
      ),
    );
    expect(find.text('Change what it was'), findsNothing);
    expect(find.text('Cancel assignment'), findsNothing);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
  });

  testApp('a side that may be recorded twice is decided first', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final trade = app.addTrade(money);
    final first = app.server.addTransaction(
      money.crowns,
      900000,
      at: '2026-12-20T09:00:00.000Z',
      on: '2026-12-20',
    );
    app.server.addDuplicate(trade.to, first, purpose: Exchange(trade.id));
    await app.openFeedTab();
    await app.openSide('Card', '-400.00');
    await app.waitFor(find.text('One side may be recorded twice'));
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Cancel assignment'), findsNothing);
  });

  testApp('S-22b: AC-107: both sides of the review become one exchange', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final from = addWaiting(app, money.card, -40000);
    final to = addWaiting(app, money.crowns, 900000, day: '2026-12-22');
    // Not of the same days, and not an inflow.
    addWaiting(app, money.crowns, 700000, day: '2026-12-10');
    addWaiting(app, money.purse, -800000, day: '2026-12-23');
    await openReview(app);
    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    expect(find.textContaining('+7,000.00'), findsNothing);
    expect(find.textContaining('-8,000.00'), findsNothing);
    expect(find.text('+9,000.00\u00A0CZK'), findsOneWidget);
    expect(find.text('Card, EUR, Today, 11:00'), findsOneWidget);
    expect(find.text('22.5'), findsOneWidget);

    await app.submit();
    await app.waitFor(find.text('-400.00\u00A0EUR: exchange'));
    expect(app.lastPayload, {
      'from': {
        'accountId': money.card,
        'amount': {'minor': 40000, 'currency': 'EUR'},
        'transactionId': from,
      },
      'to': {
        'accountId': money.crowns,
        'amount': {'minor': 900000, 'currency': 'CZK'},
        'transactionId': to,
      },
      'date': '2026-12-24',
      'expectStatus': 'waiting',
    });
    // Nothing is taken apart yet.
    expect(find.text(_undoSplits), findsOneWidget);
    expect(find.text(_undoText), findsNothing);

    app.server.turnOffSecond();
    await app.waitFor(find.text(_moduleOff));
    expect(find.text('Undo'), findsNothing);
    app.server
      ..turnOnSecond()
      ..change();
    await app.waitFor(find.text('Undo'));
    await app.tap(find.text('Undo'));
    await app.waitUntil(() => app.server.exchanges.isEmpty);
  });

  testApp('S-22b: one side is there, the other one is entered', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final to = addWaiting(app, money.crowns, 900000);
    await openReview(app);
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    expect(app.canSubmit, isFalse);
    expect(find.text('Both real amounts are needed.'), findsOneWidget);
    await tester.enterText(app.field('Amount given, EUR'), '400');
    await tester.pump();
    expect(find.text('22.5'), findsOneWidget);
    await expectTogether(
      tester,
      '22.5',
      'Exchange into the second currency: 400.00\u00A0EUR',
    );
    await app.submit();
    await app.waitFor(find.text('+9,000.00\u00A0CZK: exchange'));
    expect(
      app.lastPayload,
      containsPair('from', {
        'accountId': money.card,
        'amount': {'minor': 40000, 'currency': 'EUR'},
      }),
    );
    expect(
      app.lastPayload,
      containsPair('to', {
        'accountId': money.crowns,
        'amount': {'minor': 900000, 'currency': 'CZK'},
        'transactionId': to,
      }),
    );
  });

  for (final isAsked in [true, false]) {
    testApp('another device was first with '
        '${isAsked ? 'the asked transaction' : 'the other side'}', (
      tester,
      app,
    ) async {
      final money = app.addMoney();
      final from = addWaiting(app, money.card, -40000);
      final to = addWaiting(app, money.crowns, 900000, day: '2026-12-22');
      await openReview(app);
      await app.tap(find.text('Something else').first);
      await app.waitFor(find.byType(AssignScreen));
      await app.tap(find.text('Exchange'));
      await app.waitFor(find.byType(AssignExchangeScreen));
      await app.settle();

      // It is not here yet.
      app.server.review(
        isAsked ? from : to,
        isAsked ? const LargeOther() : const OtherIncome(),
      );
      await app.submit();

      if (isAsked) {
        // It has its answer: there is nothing left to do here.
        await app.waitUntil(
          () => find.byType(AssignExchangeScreen).evaluate().isEmpty,
        );
        expect(find.byType(AssignScreen), findsNothing);
        app.server.change();
        await app.waitFor(find.text('-400.00: already reviewed'));
        expect(app.server.exchanges, isEmpty);

        return;
      }

      const gone = 'The other side already has another purpose';
      await app.waitFor(find.text(gone));
      expect(app.server.exchanges, isEmpty);
      // The replica still has it without a purpose.
      expect(find.textContaining('+9,000.00'), findsNothing);
      expect(
        find.text('Choose the other side or “Not recorded yet”.'),
        findsOneWidget,
      );
      expect(find.textContaining('Choose another transaction'), findsNothing);

      // It stays said when the new purpose comes, and no other one is chosen.
      app.server.change();
      await app.settle();
      await tester.pumpAndSettle();
      expect(find.byType(AssignExchangeScreen), findsOneWidget);
      expect(find.text(gone), findsOneWidget);
      expect(app.canSubmit, isFalse);

      await app.tap(find.text('Not recorded yet'));
      await tester.pump();
      expect(find.text(gone), findsNothing);
      await tester.enterText(app.field('Amount received, CZK'), '9000');
      await tester.pump();
      await app.submit();
      await app.waitUntil(() => app.server.exchanges.isNotEmpty);
    });
  }

  testApp('another transaction is offered when there is one', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    addWaiting(app, money.card, -40000);
    final to = addWaiting(app, money.crowns, 900000, day: '2026-12-23');
    addWaiting(app, money.crowns, 800000, day: '2026-12-22');
    await openReview(app);
    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    await app.tap(find.textContaining('+9,000.00'));
    app.server.review(to, const OtherIncome());
    await app.submit();
    await app.waitFor(find.textContaining('Choose another transaction'));
    expect(find.textContaining('+9,000.00'), findsNothing);
    expect(app.canSubmit, isFalse);

    await app.tap(find.textContaining('+8,000.00'));
    await tester.pump();
    expect(find.textContaining('Choose another transaction'), findsNothing);
    await app.submit();
    await app.waitUntil(() => app.server.exchanges.isNotEmpty);
  });

  testApp('the other side gets another purpose before it is sent', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    addWaiting(app, money.card, -40000);
    final to = addWaiting(app, money.crowns, 900000, day: '2026-12-23');
    await openReview(app);
    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    await app.tap(find.textContaining('+9,000.00'));

    app.server
      ..review(to, const OtherIncome())
      ..change();
    await app.waitFor(find.text('The other side already has another purpose'));
    expect(app.canSubmit, isFalse);
  });

  testApp('why it was not saved is seen with a large font too', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    addWaiting(app, money.card, -40000);
    final to = addWaiting(app, money.crowns, 900000, day: '2026-12-23');
    await openReview(app);
    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();

    app.server.review(to, const OtherIncome());
    await app.submit();
    final gone = find.text('The other side already has another purpose');
    await app.waitFor(gone);
    // The form scrolls when its action has ended.
    await app.settle();
    await tester.pumpAndSettle();
    expect(tester.getRect(gone).top, inInclusiveRange(0, 200));
  });

  testApp('a deleted other side has no "another purpose"', (tester, app) async {
    final money = app.addMoney();
    addWaiting(app, money.card, -40000);
    final to = addWaiting(app, money.crowns, 900000, day: '2026-12-23');
    await openReview(app);
    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.tap(find.text('Exchange'));
    await app.waitFor(find.byType(AssignExchangeScreen));
    await app.settle();
    await app.tap(find.textContaining('+9,000.00'));

    app.server.transactions[to]!['deleted_at'] = '2026-12-24T12:00:00.000Z';
    app.server.change();
    await app.waitFor(
      find.text('Choose the other side or “Not recorded yet”.'),
    );
    expect(
      find.text('The other side already has another purpose'),
      findsNothing,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('a transaction in the second currency is large by its own limit', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    addWaiting(app, money.crowns, -600000);
    addWaiting(app, money.purse, -30000);
    await openReview(app);
    expect(find.textContaining('your threshold of 5,000.00'), findsWidgets);
    // It is in no spending of the plan.
    expect(find.textContaining('everyday spending now'), findsNothing);
    expect(find.text('People / unexpected'), findsNothing);
    expect(find.text('Other large'), findsNWidgets(2));

    await app.tap(find.text('Something else').first);
    await app.waitFor(find.byType(AssignScreen));
    await app.settle();
    expect(find.text('People / unexpected'), findsNothing);
    expect(find.text('Debt or loan'), findsNothing);
    expect(find.text('Own transfer'), findsNothing);
    expect(find.text('Exchange'), findsOneWidget);
  });

  testApp('an income in the second currency is no part of "can spend"', (
    tester,
    app,
  ) async {
    addWaiting(app, app.addMoney().crowns, 600000);
    await openReview(app);
    await app.tap(find.text('Something else'));
    await app.waitFor(find.byType(AssignScreen));
    await app.settle();
    expect(find.text('Other income'), findsOneWidget);
    expect(find.textContaining('can spend'), findsNothing);
  });

  testApp('merging says that the exchange of the second record goes', (
    tester,
    app,
  ) async {
    final money = app.addMoney();
    final trade = app.addTrade(money);
    final first = app.server.addTransaction(
      money.card,
      -40000,
      at: '2026-12-20T09:00:00.000Z',
      on: '2026-12-20',
      columns: {'kind': 'large'},
    );
    app.server
      ..review(first, const LargeOther())
      ..addDuplicate(trade.from, first, purpose: Exchange(trade.id));
    await openReview(app);
    expect(
      find.textContaining('The exchange of the second record is then taken'),
      findsOneWidget,
    );

    app.server.turnOffSecond();
    await app.waitFor(find.text(_moduleOff));
    expect(
      find.textContaining('The exchange of the second record is then taken'),
      findsNothing,
    );
  });
}
