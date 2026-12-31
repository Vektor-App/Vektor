import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../entry/entry_support.dart';
import '../review/review_support.dart';
import 'history_support.dart';

const _title = 'Joined into a transfer: 30.00';

void main() {
  /// 30 has left the card; the inflow of it in cash is entered by hand.
  Future<({String debit, String card})> enterOtherSide(AppHarness app) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    final server = app.server;
    final debit = server.addTransaction(card, -3000);
    server
      ..joinWith = debit
      ..change();
    final data = app.session.data;
    await app.act(
      () => data.record(
        RecordTransaction(
          data.newCommandId(),
          accountId: cash,
          amount: Money(3000, currencies['EUR']!),
          occurredAt: data.now(),
          intent: EntryIntent.everyday,
        ),
      ),
    );

    return (debit: debit, card: card);
  }

  testApp('S-7g an entry that becomes a transfer says so and opens it', (
    tester,
    app,
  ) async {
    await enterOtherSide(app);
    await app.waitFor(find.text(_title));

    expect(
      find.text(
        'From Card to Cash. The app has found the other side by itself.',
      ),
      findsOneWidget,
    );

    await app.tap(find.text('Open'));
    await app.waitFor(find.byType(TransactionScreen));
    await tester.pumpAndSettle();
    expect(find.text('Transfer from Card'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);
  });

  testApp('S-7g it is said in the account too, until it is hidden', (
    tester,
    app,
  ) async {
    final (:debit, card: _) = await enterOtherSide(app);
    await app.waitFor(find.text(_title));
    await app.tap(find.widgetWithText(AccountLink, 'Cash'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.waitFor(find.text(_title));
    expect(find.text('Transfer from Card'), findsOneWidget);

    // The next entry does not hide it.
    await app.tap(find.text('Add a transaction'));
    await app.waitFor(find.byType(TextField));
    await type(tester, '5');
    await app.tap(find.text('Save'));
    await app.waitUntil(() => app.server.applied.length == 2);
    await app.waitUntil(() => find.byType(EntryScreen).evaluate().isEmpty);
    expect(find.text(_title), findsOneWidget);

    await app.tap(find.text('Hide'));
    await tester.pumpAndSettle();
    expect(find.text(_title), findsNothing);
    expect(app.server.transactions[debit]!['transfer_id'], isNotNull);
  });

  testApp('S-7g what was entered without a connection says so when it is '
      'sent', (tester, app) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    app.server
      ..joinWith = app.server.addTransaction(cash, 3000)
      ..change();
    await app.settle();
    await app.goOffline();
    await openEntry(app);
    await type(tester, '30');
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('Provisional'));
    expect(find.text(_title), findsNothing);

    app.server.isOnline = true;
    await app.waitFor(find.text(_title));
    expect(app.server.transactions.values.last['account_id'], card);
  });

  testApp('S-7g a transfer that another device made says nothing here', (
    tester,
    app,
  ) async {
    final (:card, :cash, savings: _) = await openFeed(app);
    final server = app.server;
    server
      ..join(
        server.addTransaction(card, -3000),
        server.addTransaction(cash, 3000),
      )
      ..change();
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.text('Transfer to Cash'));

    expect(find.text(_title), findsNothing);
  });

  /// One of 500 to the savings waits in the review.
  Future<(String, String)> addWaiting(
    AppHarness app, {
    Map<String, Object?> credit = const {},
  }) async {
    final (:card, cash: _, :savings) = await openFeed(app);
    final server = app.server;
    const columns = {'kind': 'large'};
    final to = server.addTransaction(
      savings,
      50000,
      columns: {...columns, ...credit},
    );
    final from = server.addTransaction(card, -50000, columns: columns);
    server
      ..join(from, to)
      ..addToReview(from)
      ..change();

    return (from, to);
  }

  testApp('S-7g a transfer in the review can be two transactions', (
    tester,
    app,
  ) async {
    final (debit, credit) = await addWaiting(app);
    await openReviewTab(app);
    await app.waitFor(route('Card', 'Pillow'));
    expect(find.text('Expense'), findsNothing);

    await app.tap(find.text('They are different transactions'));
    await app.waitFor(find.byType(DeleteTransactionScreen));
    await tester.pumpAndSettle();
    expect(find.textContaining('they will stay separate'), findsOneWidget);
    await app.tap(find.byType(FilledButton));
    await app.waitFor(find.text('Nothing to review'));

    expect(app.server.applied.single['payload'], {
      'transactionId': debit,
      'otherSideId': credit,
    });
  });

  testApp('S-7g also one with a side of the bank can be two', (
    tester,
    app,
  ) async {
    await addWaiting(app, credit: {'source': 'notification'});
    await openReviewTab(app);
    await app.waitFor(route('Card', 'Pillow'));

    expect(find.text('Keep as a transfer'), findsOneWidget);
    expect(find.text('They are different transactions'), findsOneWidget);
  });

  testApp('UC-25: a transfer in the review is edited as a whole', (
    tester,
    app,
  ) async {
    final (debit, credit) = await addWaiting(app);
    await openReviewTab(app);
    await app.waitFor(route('Card', 'Pillow'));

    await app.tap(find.text('Edit'));
    await app.waitFor(find.byType(EditTransactionScreen));
    await app.waitFor(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('The transfer was changed on another device'),
      findsNothing,
    );
    await tester.enterText(find.byType(TextField).first, '7');
    await app.submit();
    await app.waitUntil(() => app.server.applied.isNotEmpty);

    expect(
      app.server.applied.single['payload'],
      containsPair('otherSideId', credit),
    );
    expect(
      app.server.applied.single['payload'],
      containsPair('transactionId', debit),
    );
  });

  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('a transfer on $name', (tester, app) async {
      final texts = lookupAppLocalizations(Locale(language));
      await enterOtherSide(app);
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
      Future<void> isWhole() async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await app.waitFor(find.textContaining('30'));
      await isWhole();
      await app.tap(find.text(texts.transferOpen));
      await app.waitFor(find.byType(TransactionScreen));
      await isWhole();
      await app.tap(find.text(texts.deleteAction));
      await app.waitFor(find.byType(DeleteTransactionScreen));
      await isWhole();
    });
  }
}
