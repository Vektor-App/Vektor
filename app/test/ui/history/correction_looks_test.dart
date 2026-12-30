import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/account.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/history_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../import/statement_support.dart' show waitForData;
import 'history_support.dart';

const _zone = 'Europe/Berlin';

void main() {
  for (final (name, language, size, textScale, brightness) in historyLooks) {
    testApp('UC-25: every kind of correction can be read and pressed: $name', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      await loadNunito(tester);
      final ids = await openPlan(app);
      final server = app.server;
      final (set, setCredit) = addSaved(app, ids, savedFor(ids, 60, 40));
      final (own, _) = addSaved(app, ids, savedFor(ids, 30), minor: 3000);
      final (used, _) = addSaved(
        app,
        ids,
        ToSavings([
          Split(SavingsTarget.goal(ids.bike), euros(500)),
        ], from: MoneyOrigin.own),
        minor: 50000,
      );
      final spent = server.addTransaction(ids.savings, -45000);
      server
        ..addTransfer(spent, FromGoal(ids.bike))
        ..take(spent, FromGoal(ids.bike));
      final (held, _) = addSaved(
        app,
        ids,
        const OwnTransfer(),
        minor: 2500,
        debit: {'status': 'hold'},
      );
      final (heldSaved, _) = addSaved(
        app,
        ids,
        savedFor(ids, 20),
        minor: 2000,
        debit: {'status': 'hold'},
      );
      final merged = server.addTransaction(ids.card, -4500);
      for (final source in ['notification', 'statement']) {
        server.addTransaction(
          ids.card,
          -4500,
          columns: {'merged_into': merged, 'source': source},
        );
      }
      final line = server.addTransaction(
        ids.card,
        -700,
        columns: {
          'source': 'statement',
          'occurred_at': null,
          'assignment': const PeopleUnexpected().toJson(),
        },
      );
      final payoutId = server.addPayout('2026-12-15', 250000);
      server.addOpenPeriod('2026-12-15', payoutId: payoutId);
      final inflow = server.addTransaction(ids.card, 250000);
      server.review(inflow, Payout(payoutId));
      final feed = server.editFeed!;
      server.editFeed = (shown) => withSavings(
        feed(shown),
        feed(shown).savings,
        warnings: [
          SetAsideMoreThanBalance(accountId: ids.savings, amount: euros(200)),
        ],
      );
      server.accounts[ids.cash]!['status'] = 'archived';
      server.change();
      await app.show(
        locale: Locale(language),
        // Everything of a screen is built.
        size: Size(size.width, 3600),
        textScale: textScale,
        brightness: brightness,
      );
      await app.waitFor(find.byType(AccountLink));
      await app.settle();

      final data = app.session.data;
      var all = const <AccountTransaction>[];
      var accounts = const <Account>[];
      // `first` would wait for ever for a query that a screen has started in
      // the fake time of the test.
      await waitForData(app, data.transactions, (next) {
        all = next;

        return next.any((transaction) => transaction.id == inflow);
      });
      await waitForData(app, data.allAccounts, (next) {
        accounts = next;

        return next.any((account) => account.isArchived);
      });
      AccountTransaction one(String id) =>
          all.firstWhere((transaction) => transaction.id == id);
      Widget edit(String id) => EditTransactionScreen(
        data: data,
        currency: eur,
        timeZone: _zone,
        transaction: one(id),
        otherSide: one(id).otherSideIn(all),
      );
      Widget delete(String id) => DeleteTransactionScreen(
        data: data,
        currency: eur,
        timeZone: _zone,
        transaction: one(id),
        otherSide: one(id).otherSideIn(all),
      );
      Widget cancel(String id) => CancelAssignmentScreen(
        data: data,
        currency: eur,
        timeZone: _zone,
        transaction: one(id),
        assignment: Assignment.fromJson(
          server.transfers[one(id).transferId]!['assignment'],
        ),
      );
      Widget page(String id) =>
          TransactionScreen(data: data, currency: eur, timeZone: _zone, id: id);
      Widget history(String id) => HistoryScreen(
        data: data,
        currency: eur,
        timeZone: _zone,
        account: accounts.firstWhere((account) => account.id == id),
      );

      for (final (state, screen, typed) in [
        ('edit of a transfer', edit(own), '12345678.90'),
        ('edit of its credit', edit(setCredit), null),
        ('edit of several pots', edit(set), null),
        ('edit of a line', edit(line), '5'),
        ('edit of a merged one', edit(merged), '5'),
        ('edit of a payout', edit(inflow), '2400'),
        ('deletion of a transfer', delete(set), null),
        ('deletion of a hold', delete(held), null),
        ('deletion of a merged one', delete(merged), null),
        ('deletion of a hold with savings', delete(heldSaved), null),
        ('deletion of what is spent', delete(used), null),
        ('cancellation', cancel(set), null),
        ('cancellation of what is spent', cancel(used), null),
        ('page of a payout', page(inflow), null),
        ('page of a hold', page(held), null),
        ('page of one for people', page(line), null),
        ('history with more set aside', history(ids.savings), null),
        ('history of the archive', history(ids.cash), null),
      ]) {
        final navigator = tester.state<NavigatorState>(
          find.byType(Navigator).first,
        );
        navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
        await app.waitFor(find.byType(screen.runtimeType));
        final texts = lookupAppLocalizations(Locale(language));
        await app.waitUntil(
          () => find.text(texts.devicesLoading).evaluate().isEmpty,
        );
        await app.settle();
        await tester.pumpAndSettle();
        if (typed != null) {
          await tester.enterText(find.byType(TextField).first, typed);
          await tester.pumpAndSettle();
        }

        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
        await expectTextsReadable(tester, reason: state);
        for (final guideline in [
          iOSTapTargetGuideline,
          labeledTapTargetGuideline,
        ]) {
          await expectLater(tester, meetsGuideline(guideline), reason: state);
        }

        navigator.pop();
        await tester.pumpAndSettle();
      }
      semantics.dispose();
    });
  }
}
