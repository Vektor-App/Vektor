import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/history/stale_hold_card.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../debts/debts_support.dart';
import '../entry/entry_support.dart';
import '../pairs/pairs_support.dart';
import 'history_support.dart';

void main() {
  /// The history of the card with a hold of 40.00 made on [day].
  Future<String> openHold(
    AppHarness app, {
    String day = '2026-12-09',
    Map<String, Object?> columns = const {},
  }) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(
      card,
      -4000,
      at: '${day}T10:00:00.000Z',
      on: day,
      columns: {
        'source': 'notification',
        'status': 'hold',
        'merchant': 'Hotel deposit',
        ...columns,
      },
    );
    app.server.change();
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('Hotel deposit'));
    await app.settle();

    return id;
  }

  final old = find.text('not posted for a long time');

  for (final (decision, button, done) in [
    ('cancelled', 'Cancelled by the bank', '-40.00: cancelled by the bank'),
    ('keep', 'Keep', '-40.00: the hold stays'),
  ]) {
    testApp('a hold of 15 days is answered: $decision', (tester, app) async {
      final id = await openHold(app);
      expect(old, findsOneWidget);
      expect(find.text('hold since Dec 9'), findsOneWidget);
      expect(find.text('What became of this hold?'), findsOneWidget);
      // Not in the list as well, and the list is not empty.
      expect(find.text('Hotel deposit'), findsOneWidget);
      expect(find.text('Dec 9'), findsNothing);
      expect(find.text('No transactions yet'), findsNothing);

      await app.tap(find.text(button));
      await app.waitFor(find.text(done));
      await app.waitUntil(() => old.evaluate().isEmpty);

      expect(
        find.text('Dec 9'),
        decision == 'keep' ? findsOneWidget : findsNothing,
      );
      expect(app.server.applied.last['type'], 'resolveHold');
      expect(app.server.applied.last['payload'], {
        'transactionId': id,
        'decision': decision,
      });
    });
  }

  for (final (name, day, columns) in [
    ('of 14 days', '2026-12-10', <String, Object?>{}),
    (
      'that was kept',
      '2026-12-01',
      <String, Object?>{'hold_kept_at': '2026-12-20T10:00:00.000Z'},
    ),
    ('that is posted', '2026-12-01', <String, Object?>{'status': 'posted'}),
  ]) {
    testApp('a hold $name is not asked about', (tester, app) async {
      await openHold(app, day: day, columns: columns);

      expect(old, findsNothing);
    });
  }

  testApp('one that waits as a possible duplicate is not asked about', (
    tester,
    app,
  ) async {
    final id = await openHold(app);
    final accountId = app.server.transactions[id]!['account_id']! as String;
    final entered = app.server.addTransaction(accountId, -4000);
    final item = app.server.addDuplicate(entered, id);
    app.server.change();
    await app.waitUntil(() => old.evaluate().isEmpty);
    expect(find.text('Dec 9'), findsOneWidget);

    app.server
      ..resolveDuplicate(item, isOne: false)
      ..change();
    await app.waitFor(old);
  });

  for (final (name, assignment, isPaid) in [
    (
      'a payment',
      PaymentPaid(
        'c56a4180-65aa-42ec-a945-5fd21dec0538',
        LocalDate(2026, 12, 9),
      ),
      true,
    ),
    ('something else', const LargeOther(), false),
  ]) {
    testApp('says what "cancelled" does to $name', (tester, app) async {
      await openHold(app, columns: {'assignment': assignment.toJson()});

      expect(
        find.textContaining('becomes unpaid again'),
        isPaid ? findsOneWidget : findsNothing,
      );
    });
  }

  testApp('says that "cancelled" deletes the debt', (tester, app) async {
    app.turnOnDebts();
    final id = await openHold(app);
    app.server
      ..addDebt(
        app.server.addPerson('Robin'),
        DebtKind.lent,
        4000,
        transactionId: id,
      )
      ..change();
    await app.waitFor(
      find.text(
        'If the bank has cancelled it, the record “you lent” (Robin) '
        'is deleted too.',
      ),
    );

    // The name is not said, but the record goes all the same (UC-24).
    app.turnOffDebts();
    await app.waitFor(
      find.text(
        'If the bank has cancelled it, its debt in the module “Debts” '
        'is deleted too.',
      ),
    );
    expect(find.textContaining('Robin'), findsNothing);
  });

  for (final (isOwn, text) in [
    (
      true,
      'If the bank has cancelled it, its record in the shared ledger '
          'is deleted too.',
    ),
    (
      false,
      'If the bank has cancelled it, the record in the shared ledger '
          'stays as it is.',
    ),
    // The server is older than the app.
    (
      null,
      'The record in the shared ledger changes with this transaction only if '
          'it was made from it.',
    ),
  ]) {
    testApp('says what "cancelled" does to a shared record, own: $isOwn', (
      tester,
      app,
    ) async {
      app.turnOnPairs();
      final id = await openHold(app);
      app.server
        ..saysAuthor = isOwn != null
        ..addShared(
          app.server.addPair('sam', PairStatus.active),
          4000,
          transactionId: id,
          isOwn: isOwn,
        )
        ..change();
      await app.waitFor(find.text(text));
    });
  }

  for (final isSaved in [false, true]) {
    testApp('one side of a transfer goes alone, with savings not: $isSaved', (
      tester,
      app,
    ) async {
      final ids = await openPlan(app);
      final (from, to) = addSaved(
        app,
        ids,
        isSaved ? savedFor(ids) : const OwnTransfer(),
        debit: {
          'status': 'hold',
          'occurred_on': '2026-12-09',
          'occurred_at': '2026-12-09T10:00:00.000Z',
        },
      );
      await app.tap(find.text('Card'));
      await app.waitFor(find.byType(StaleHoldCard));
      await app.settle();
      expect(
        find.textContaining('only this side goes, the other one stays'),
        findsOneWidget,
      );

      await app.tap(find.text('Cancelled by the bank'));

      if (isSaved) {
        await app.waitFor(find.textContaining('a payout or savings. Open it'));
        expect(app.server.transactions[from]!['status'], 'hold');
      } else {
        await app.waitFor(find.text('-100.00: cancelled by the bank'));
        expect(app.server.transactions[from]!['status'], 'cancelled');
        expect(app.server.transactions[to]!['transfer_id'], isNull);
      }
    });
  }

  testApp('without a connection it cannot be answered', (tester, app) async {
    await openHold(app);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(old, findsOneWidget);
    expect(
      tester
          .widgetList<TextButton>(
            find.ancestor(
              of: find.text('Keep'),
              matching: find.byType(TextButton),
            ),
          )
          .single
          .enabled,
      isFalse,
    );
  });

  for (final (code, text) in [
    ('payoutLinked', 'Something else is counted from it'),
    ('invalidPayload', 'Something else is counted from it'),
    ('savingsUsed', 'Something else is counted from it'),
    ('closedPeriodsNotRewritten', 'It has paid for something in a closed'),
  ]) {
    testApp('a refusal is explained: $code', (tester, app) async {
      await openHold(app);
      app.server.commandRefusal = (code, const {});

      await app.tap(find.text('Cancelled by the bank'));
      await app.waitFor(find.textContaining(text));

      expect(old, findsOneWidget);
    });
  }

  testApp('its page is still one tap away', (tester, app) async {
    await openHold(app);

    await app.tap(find.text('Open'));
    await app.waitFor(find.byType(TransactionScreen));
  });

  testApp('answered on another device it is no error', (tester, app) async {
    final id = await openHold(app);
    app.server.transactions[id]!['status'] = 'posted';

    await app.tap(find.text('Keep'));
    await app.settle();
    expect(find.byType(RefusalBlock), findsNothing);
    app.server.change();
    await app.waitUntil(() => old.evaluate().isEmpty);

    expect(find.text('The server has refused the request'), findsNothing);
    // It is not what was answered here.
    expect(find.text('-40.00: the hold stays'), findsNothing);
  });

  for (final (language, brightness) in [
    ('ru', Brightness.light),
    ('ru', Brightness.dark),
    ('uk', Brightness.light),
  ]) {
    testApp('it can be read and touched: $language, ${brightness.name}', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      final texts = lookupAppLocalizations(Locale(language));
      final card = app.server.addAccount('Карта', minor: 100000);
      app.server.addTransaction(
        card,
        -4000,
        at: '2026-12-01T10:00:00.000Z',
        on: '2026-12-01',
        columns: {
          'source': 'notification',
          'status': 'hold',
          'merchant': 'Hotel deposit',
        },
      );
      final other = app.server.addTransaction(card, -5000);
      app.server
        ..addDuplicate(app.server.addTransaction(card, -5000), other)
        ..editFeed = regular;
      await loadNunito(tester);
      await app.show(
        locale: Locale(language),
        size: const Size(320, 2400),
        textScale: 2,
        brightness: brightness,
      );
      await app.signIn();
      await app.tap(find.text('Карта'));
      await app.waitFor(find.text(texts.staleHoldCancel));
      await app.waitFor(find.text(texts.duplicatesWaiting(1)));
      await app.settle();

      expect(brokenWords(tester), isEmpty);
      for (final guideline in [
        textContrastGuideline,
        labeledTapTargetGuideline,
        iOSTapTargetGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline));
      }
      final question = find.byType(StaleHoldCard);
      expectReadable(
        tester,
        question,
        Theme.of(tester.element(question)).colorScheme.surface,
      );
      semantics.dispose();
    });
  }
}
