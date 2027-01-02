import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/assign/assign_screen.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_form_screen.dart';
import 'package:vektor_app/src/ui/ledger/record_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import 'ledger_support.dart';

/// Money of an account in another currency: the main one is EUR, the second one
/// CZK, the ledger is in EUR unless it is said.
void main() {
  const from = 'From an account in another currency';
  const to = 'To an account in another currency';
  const notLeft =
      'Your everyday spending does not change: '
      'the money did not leave your accounts in EUR. '
      'The balance of that account does not change either: '
      'record the payment there separately.\n'
      'Only you see this.';
  const notCome =
      'Your everyday spending does not change: '
      'the money did not come to your accounts in EUR. '
      'The balance of that account does not change either: '
      'record the money that came there separately.\n'
      'Only you see this.';
  const unchanged = 'Nothing has changed yet.';

  late String card;
  late String sam;

  void prepare(AppHarness app, {String currency = 'EUR'}) {
    final server = app.server..turnOnSecond();
    card = server.addAccount('Card', minor: 80000);
    server.addAccount('Crowns', minor: 800000, isSecond: true);
    sam = server.addPair('sam', PairStatus.active, currency: currency);
    app.turnOnPairs();
  }

  Object money(int minor, [String currency = 'EUR']) => {
    'minor': minor,
    'currency': currency,
  };

  /// Chooses [to] in the list that the field with [from] opens.
  Future<void> choose(AppHarness app, String from, String to) async {
    await app.open(find.text(from), ChoiceScreen);
    await app.tap(find.text(to).last);
    await app.tester.pumpAndSettle();
  }

  Future<void> openEdit(AppHarness app) async {
    await app.openLedger('sam');
    await app.open(find.text('Open'), RecordScreen);
    await app.open(find.text('Edit'), RecordFormScreen);
  }

  testApp('AC-205: an own purchase from an account in another currency', (
    tester,
    app,
  ) async {
    prepare(app);
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount, EUR', '100');
    await app.open(find.text('Card'), ChoiceScreen);
    expect(find.text('No account'), findsOneWidget);
    expect(find.text(notLeft), findsOneWidget);
    await app.tap(find.text(from));
    await tester.pumpAndSettle();
    expect(find.text('Card'), findsNothing);
    expect(find.text(notLeft), findsOneWidget);
    expect(became('0.00', '50.00'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastSent, [
      'recordSharedExpense',
      {
        'pairId': sam,
        'amount': money(10000),
        'date': '2026-12-24',
        'payer': 'me',
        'shares': {'type': 'equal'},
        'isOtherCurrency': true,
      },
    ]);

    await app.open(find.text('Open'), RecordScreen);
    expect(find.text(from), findsOneWidget);
    expect(find.text(notLeft), findsOneWidget);
    expect(find.text('No transaction of yours is here'), findsNothing);
  });

  testApp('AC-205: a settlement that came to an account in another currency', (
    tester,
    app,
  ) async {
    prepare(app);
    app.server.addShared(sam, 10000);
    await app.openLedger('sam');
    await app.open(find.text('Settle up'), RecordFormScreen);
    await choose(app, 'Card', to);
    expect(find.text(notCome), findsOneWidget);
    expect(
      find.textContaining('It only settles the shared balance.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Settled, EUR'));
    expect(app.lastSent, [
      'recordSettlement',
      {
        'pairId': sam,
        'amount': money(5000),
        'date': '2026-12-24',
        'payer': 'partner',
        'isOtherCurrency': true,
      },
    ]);

    await app.open(find.text('Open').first, RecordScreen);
    expect(find.text(to), findsOneWidget);
    expect(find.text(notCome), findsOneWidget);
  });

  testApp('AC-205: another choice, or another payer, takes it back', (
    tester,
    app,
  ) async {
    prepare(app);
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount, EUR', '100');
    await choose(app, 'Card', from);
    await choose(app, from, 'No account');
    expect(find.textContaining('becomes smaller by 50.00'), findsOneWidget);
    await choose(app, 'No account', from);
    await app.tap(find.widgetWithText(Chip, 'sam'));
    await tester.pump();
    expect(find.text(from), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      allOf([
        containsPair('payer', 'partner'),
        isNot(contains('isOtherCurrency')),
      ]),
    );
  });

  testApp('a ledger in the second currency says what to do with the account', (
    tester,
    app,
  ) async {
    const balance = 'The balance of that account does not change: ';
    const gave =
        '${balance}record the payment there separately.\n'
        'Only you see this.';
    const got =
        '${balance}record the money that came there separately.\n'
        'Only you see this.';
    prepare(app, currency: 'CZK');
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount, CZK', '200');
    await app.open(find.text('Crowns'), ChoiceScreen);
    expect(
      find.text('Cash, or before the app: no balance changes'),
      findsOneWidget,
    );
    expect(find.text(gave), findsOneWidget);
    await app.tap(find.text(from));
    await tester.pumpAndSettle();
    expect(find.text(gave), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(
      app.lastPayload,
      allOf([
        containsPair('amount', money(20000, 'CZK')),
        containsPair('isOtherCurrency', true),
      ]),
    );
    await app.open(find.text('Open'), RecordScreen);
    expect(find.text(gave), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.open(find.text('Settle up'), RecordFormScreen);
    await choose(app, 'Crowns', to);
    expect(find.text(got), findsOneWidget);
  });

  for (final isOwn in [true, false]) {
    testApp('AC-205: it is set and taken off in an edit, the user has made the '
        'record: $isOwn', (tester, app) async {
      prepare(app);
      final id = app.server.addShared(sam, 6000, isOwn: isOwn);
      await openEdit(app);
      expect(app.canSubmit, isFalse);
      await app.open(find.text('No account'), ChoiceScreen);
      // An edit does not record a transaction.
      expect(find.text('Card'), findsNothing);
      await app.tap(find.text(from));
      await tester.pumpAndSettle();
      // That is only of this user.
      expect(find.text('sam will see the change'), findsNothing);
      await app.submit();
      await app.waitFor(find.text(from));
      expect(app.lastSent, [
        'editSharedExpense',
        {'expenseId': id, 'isOtherCurrency': true},
      ]);

      await app.open(find.text('Edit'), RecordFormScreen);
      expect(find.text(unchanged), findsOneWidget);
      await choose(app, from, 'No account');
      await app.type('Amount, EUR', '64');
      expect(find.text('sam will see the change'), findsOneWidget);
      await app.submit();
      await app.waitFor(find.text('No transaction of yours is here'));
      expect(app.lastPayload, {
        'expenseId': id,
        'amount': money(6400),
        'isOtherCurrency': false,
      });
      expect(find.text(from), findsNothing);
    });
  }

  testApp('AC-205: an edit of a settlement has it, one that changes something '
      'else leaves it', (tester, app) async {
    prepare(app);
    final id = app.server.addShared(
      sam,
      6000,
      shares: null,
      payer: Payer.partner,
      isOtherCurrency: true,
    );
    await openEdit(app);
    expect(find.text(to), findsOneWidget);
    await app.type('sam gave you, EUR', '64');
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect(app.lastPayload, {'settlementId': id, 'amount': money(6400)});

    await app.waitFor(find.text('Edit'));
    await app.open(find.text('Edit'), RecordFormScreen);
    await choose(app, to, 'No account');
    await app.submit();
    await app.waitFor(find.text('No transaction of yours is here'));
    expect(app.lastPayload, {'settlementId': id, 'isOtherCurrency': false});
  });

  for (final (name, add) in <(String, void Function(AppHarness app))>[
    (
      'with an own transaction',
      (app) => app.server.addShared(
        sam,
        6000,
        transactionId: app.server.addTransaction(card, -6000),
      ),
    ),
    (
      'with one that waits as a possible duplicate',
      (app) => app.server.addDuplicate(
        app.server.addTransaction(card, -6000),
        app.server.addTransaction(card, -6000),
        purpose: Shared(app.server.addShared(sam, 6000)),
      ),
    ),
    (
      'that the other one has paid',
      (app) => app.server.addShared(sam, 6000, payer: Payer.partner),
    ),
  ]) {
    testApp('an edit of a record $name does not offer it', (tester, app) async {
      prepare(app);
      add(app);
      await openEdit(app);
      expect(app.field('Amount, EUR'), findsOneWidget);
      expect(find.text('No account'), findsNothing);
      expect(find.text('From the account'), findsNothing);
    });
  }

  testApp('the other one becomes the payer while it is chosen here', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = app.server.addShared(sam, 6000);
    await openEdit(app);
    await choose(app, 'No account', from);
    app.server
      ..changeShared(id, {'payer': 'partner'}, isOwn: false)
      ..change();
    await app.waitFor(
      find.text('The record was changed while it was open here'),
    );
    expect(find.text(from), findsNothing);
    expect(app.canSubmit, isFalse);
  });

  for (final isOn in [true, false]) {
    testApp('who makes themselves the payer again says it anew, the module is '
        'on: $isOn', (tester, app) async {
      prepare(app);
      final id = app.server.addShared(sam, 6000, payer: Payer.partner);
      if (!isOn) app.server.turnOffSecond();
      await openEdit(app);
      await app.tap(find.widgetWithText(Chip, 'You'));
      await tester.pump();
      expect(find.text('No account'), isOn ? findsOneWidget : findsNothing);
      await app.submit();
      await app.waitFor(find.text('Saved'));
      expect(app.lastPayload, {
        'expenseId': id,
        'payer': 'me',
        'isOtherCurrency': false,
      });
    });
  }

  testApp('AC-205: it can be taken off while the module is off', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = app.server.addShared(sam, 6000, isOtherCurrency: true);
    app.server.turnOffSecond();
    await openEdit(app);
    await choose(app, from, 'No account');
    // It is still so on the server.
    await choose(app, 'No account', from);
    expect(find.text(unchanged), findsOneWidget);
    await choose(app, from, 'No account');
    await app.submit();
    await app.waitFor(find.text('No transaction of yours is here'));
    expect(app.lastPayload, {'expenseId': id, 'isOtherCurrency': false});
  });

  testApp('a user who never had another currency sends nothing of it', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 80000);
    sam = app.server.addPair('sam', PairStatus.active);
    app.turnOnPairs();
    final id = app.server.addShared(sam, 6000, payer: Payer.partner);
    await openEdit(app);
    await app.tap(find.widgetWithText(Chip, 'You'));
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect(app.lastPayload, {'expenseId': id, 'payer': 'me'});

    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount', '100');
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastPayload, isNot(contains('isOtherCurrency')));
  });

  testApp('after a lost answer the old choice is a change too', (
    tester,
    app,
  ) async {
    prepare(app);
    final id = app.server.addShared(sam, 6000);
    await openEdit(app);
    await choose(app, 'No account', from);
    // The app does not learn either that the server has it.
    final held = Completer<void>();
    app.server
      ..losesAnswerTo = 'POST /v1/commands'
      ..syncHeld = held.future;
    await app.submit();
    await app.waitUntil(() => app.server.losesAnswerTo == null);
    await app.waitUntil(() => app.canSubmit);
    await choose(app, from, 'No account');
    expect(find.text(unchanged), findsNothing);
    await app.submit();
    held.complete();
    await app.waitFor(find.byType(RecordScreen));
    expect(app.lastPayload, {'expenseId': id, 'isOtherCurrency': false});
  });

  testApp('the module goes while it is chosen: it stays chosen', (
    tester,
    app,
  ) async {
    prepare(app);
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.type('Amount, EUR', '100');
    await choose(app, 'Card', from);
    app.server.turnOffSecond();
    await app.waitFor(app.field('Amount'));
    expect(find.text(from), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('Recorded'));
    expect(app.lastPayload, containsPair('isOtherCurrency', true));
  });

  testApp('a user with one currency sees nothing of it', (tester, app) async {
    prepare(app);
    app.server
      ..turnOffSecond()
      ..addShared(sam, 6000);
    await app.openLedger('sam');
    await app.open(find.text('Record an expense'), RecordFormScreen);
    await app.open(find.text('Card'), ChoiceScreen);
    expect(find.text('No account'), findsOneWidget);
    expect(find.text(from), findsNothing);
    await app.tap(find.text('Card').last);
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    await app.open(find.text('Open'), RecordScreen);
    expect(find.text('No transaction of yours is here'), findsOneWidget);
    await app.open(find.text('Edit'), RecordFormScreen);
    expect(find.text('From the account'), findsNothing);
    expect(find.text('No account'), findsNothing);
  });

  testApp('AC-205: such a record is not offered for a transaction', (
    tester,
    app,
  ) async {
    prepare(app);
    for (final (whatFor, isOther) in [('Apart', true), ('Near', false)]) {
      app.server.addShared(
        sam,
        90000,
        whatFor: whatFor,
        date: '2026-12-24',
        isOtherCurrency: isOther,
      );
    }
    app.server.addTransaction(
      card,
      -90000,
      columns: {
        'kind': 'large',
        'merchant': 'Bistro',
        'assignment': const LargeOther().toJson(),
      },
    );
    await app.show();
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.tap(find.widgetWithText(AccountLink, 'Card'));
    await app.waitFor(find.byType(HistoryScreen));
    await app.open(find.text('Bistro'), TransactionScreen);
    await app.open(find.text('Change what it was'), AssignScreen);
    await app.open(find.text('Shared expense'), RecordFormScreen);
    expect(find.textContaining('Near'), findsOneWidget);
    expect(find.textContaining('Apart'), findsNothing);
  });

  for (final language in ['en', 'ru', 'uk']) {
    for (final textScale in [1.0, 2.0]) {
      testApp('the choice in $language on a narrow phone, the letters are '
          '$textScale times as large', (tester, app) async {
        prepare(app);
        app.server
          ..addShared(sam, 10000, isOtherCurrency: true)
          ..addShared(sam, 2000, date: '2026-12-09');
        final locale = Locale(language);
        final texts = lookupAppLocalizations(locale);
        await loadNunito(tester);

        Future<void> check(String state) async {
          await app.settle();
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: state);
          expect(brokenWords(tester), isEmpty, reason: state);
          if (textScale == 1) {
            await expectTextsReadable(tester, reason: state);
          }
        }

        await app.openLedger(
          'sam',
          locale: locale,
          size: const Size(320, 640),
          textScale: textScale,
        );
        await app.open(find.text(texts.ledgerSettleUp), RecordFormScreen);
        await app.open(find.text('Card'), ChoiceScreen);
        await check('list');
        await app.tap(find.text(texts.ledgerToOtherAccount));
        await tester.pumpAndSettle();
        await check('form');
        await app.tap(find.byTooltip(texts.back));
        await tester.pumpAndSettle();
        await app.open(find.text(texts.transferOpen).first, RecordScreen);
        expect(find.text(texts.ledgerFromOtherAccount), findsOneWidget);
        await check('record');
        await app.open(find.text(texts.transactionEdit), RecordFormScreen);
        expect(find.text(texts.ledgerFromOtherAccount), findsOneWidget);
        await check('edit');
      });
    }
  }
}
