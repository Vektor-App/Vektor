import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/payout/allocation_card.dart';
import 'package:vektor_app/src/ui/payout/allocation_result.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import '../../support/payout.dart';
import '../plan/plan_support.dart';

const _cutsBack =
    'If you cut amounts because there was no payout, they are put back. What '
    'you changed later stays.';

/// The period of the payout of November 24 is open. The plan needs 2,542.50.
void main() {
  /// The page of the payout of [amount].
  Future<({PayoutItems ids, String card})> openPayout(
    AppHarness app,
    num amount,
  ) async {
    final plan = addPayoutPlan(app.server);
    final server = app.server;
    server.payouts.single['amount'] = euros(amount).minor;
    server.editFeed = (feed) => withAllocation(
      feed,
      plan.ids,
      Money(server.payouts.single['amount']! as int, eur),
    );
    await app.show();
    await app.signIn();
    await app.tap(find.text('Payout on Nov 24'));
    await app.waitFor(find.text('Correct the amount'));

    return plan;
  }

  testApp('S-10 S-11 an event that was moved has its new day on the page', (
    tester,
    app,
  ) async {
    final plan = addPayoutPlan(app.server);
    final server = app.server;
    final gift = ItemRef(plan.ids.gift, LocalDate(2026, 12, 9));
    server
      ..setDeviation(
        server.periods.single['id']! as String,
        gift,
        MoveDate(LocalDate(2026, 12, 12)),
      )
      ..editFeed = (feed) {
        final view = withAllocation(feed, plan.ids, euros(2600));

        return FeedView(
          rev: view.rev,
          computedFor: view.computedFor,
          current: CurrentPeriodView(
            kind: view.current.kind,
            start: view.current.start,
            allocation: AllocationView(
              payout: euros(2600),
              deductions: [
                PayoutDeduction(
                  kind: PayoutDeductionKind.events,
                  amount: euros(-150),
                  items: [
                    CanSpendItem(
                      id: gift.itemId,
                      amount: euros(-150),
                      occurrence: gift.occurrence,
                    ),
                  ],
                ),
              ],
              free: euros(2450),
            ),
          ),
          canSpend: view.canSpend,
          payouts: view.payouts,
          savings: view.savings,
        );
      };
    await app.show();
    await app.signIn();
    await app.tap(find.text('Payout on Nov 24'));
    await app.waitFor(find.text('Birthday gift, Dec 12'));
  });

  testApp('S-10 the cuts can be accepted later, each once', (
    tester,
    app,
  ) async {
    // The laptop goes to nothing, the trip to 70.
    final (:ids, card: _) = await openPayout(app, 2400);
    expect(find.text('Short by 142.50'), findsOneWidget);
    await app.tap(find.text('Accept the cuts'));
    await app.waitFor(find.text('The cuts are saved, only for this period'));

    expect(
      [for (final body in app.server.applied) body['payload']],
      [
        for (final (item, amount) in [(ids.laptop, 0), (ids.trip, 70)])
          {
            'periodId': app.server.periods.single['id'],
            'item': ItemRef(item).toJson(),
            'change': SetAmount(euros(amount)).toJson(),
          },
      ],
    );
  });

  testApp('S-10 AC-58 what is left over is added once, also after a lost '
      'answer', (tester, app) async {
    final (:ids, card: _) = await openPayout(app, 2700);
    final sent = <String>[];
    app.server.onCommand = sent.add;
    loseAnswer(app);
    await app.tap(find.text('Add 157.50 to “Emergency cushion”'));
    await app.waitFor(find.text('Try again'));
    app.server.losesSync = false;
    await app.goOnline();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Transfer 157.50 to “Emergency cushion”'));

    expect(sent.toSet(), hasLength(1));
    expect(app.server.applied, hasLength(1));
    expect(payloadOf(app)['change'], ExtraContribution(euros(157.5)).toJson());
    expect(payloadOf(app)['item'], ItemRef(ids.cushion).toJson());
  });

  for (final (amount, result) in const [
    (2400, 'Short by 142.50'),
    (2542.5, 'Everything fits'),
    (2700, '157.50 not allocated'),
  ]) {
    testApp('S-10 AC-207 on the page "$result" stands under the payout', (
      tester,
      app,
    ) async {
      await openPayout(app, amount);
      expect(find.text(result), findsOneWidget);

      for (final width in const [1920.0, 1000.0, 390.0]) {
        tester.view.physicalSize = Size(width, 1080);
        await tester.pump();
        final reason = '$width wide';

        final payout = tester.getRect(find.byType(AllocationSum));
        var above = payout;
        for (final part in [
          find.byType(AllocationResult),
          if (amount == 2700) find.byType(SurplusField),
        ]) {
          final rect = tester.getRect(part);
          expect(rect.left, closeTo(payout.left, 0.01), reason: reason);
          expect(rect.top, closeTo(above.bottom + 8, 0.01), reason: reason);
          above = rect;
        }

        final card = tester.getRect(find.byType(AllocationCard));
        if (width < 800) {
          expect(card.top, closeTo(above.bottom + 8, 0.01), reason: reason);
        } else {
          expect(card.left, greaterThan(payout.right), reason: reason);
          expect(card.top, closeTo(payout.top, 0.01), reason: reason);
        }
      }
    });
  }

  testApp('S-10 AC-93 the amount is corrected with a reason', (
    tester,
    app,
  ) async {
    await openPayout(app, 2542.5);
    expect(find.text('Everything fits'), findsOneWidget);
    await app.tap(find.text('Correct the amount'));
    await app.waitFor(find.text('It was 2,542.50'));

    expect(
      find.textContaining('The transaction and the balance stay as they are.'),
      findsOneWidget,
    );
    expect(find.text('Enter another amount.'), findsOneWidget);
    await type(app, {'Received': '2442.50'});
    expect(find.text('Short by 100.00 after this'), findsOneWidget);
    expect(find.text('Write the reason.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await type(app, {'Reason': 'A typo'});
    await app.submit();
    await app.waitFor(find.text('What was corrected'));

    expect(payloadOf(app), {
      'payoutId': app.server.payouts.single['id'],
      'amount': euros(2442.5).toJson(),
      'reason': 'A typo',
    });
    expect(find.textContaining('“A typo”'), findsOneWidget);
    expect(find.text('Short by 100.00'), findsOneWidget);
    await expectTogether(tester, 'You received', 'What was corrected');
    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    final corrected = tester.getRect(blockOf(find.text('What was corrected')));
    final result = tester.getRect(find.byType(AllocationResult));
    expect(result.left, closeTo(corrected.left, 0.01));
    expect(result.top, closeTo(corrected.bottom + 8, 0.01));
  });

  testApp('S-10 AC-117 another transaction with another amount has a reason', (
    tester,
    app,
  ) async {
    final (ids: _, :card) = addPayoutPlan(app.server);
    final server = app.server;
    final wrong = server.addTransaction(
      card,
      250000,
      columns: {'merchant': 'Refund'},
    );
    final right = server.addTransaction(
      card,
      240000,
      columns: {'merchant': 'Employer'},
    );
    final same = server.addTransaction(
      card,
      250000,
      columns: {'merchant': 'Same amount'},
    );
    final payoutId = server.payouts.single['id']! as String;
    server.payouts.single['transaction_id'] = wrong;
    server.review(wrong, Payout(payoutId));
    await app.show();
    await app.signIn();
    await app.tap(find.text('Payout on Nov 24'));
    await app.tap(find.text('Replace the transaction'));
    await app.waitFor(find.textContaining('linked now'));
    expect(app.canSubmit, isFalse);

    await app.tap(find.textContaining('Same amount'));
    expect(find.text('The amount is different'), findsNothing);
    expect(app.canSubmit, isTrue);
    await app.tap(find.textContaining('Employer'));
    expect(
      find.text('The payout becomes 2,400.00 instead of 2,500.00. Say why.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    // What a tap opens is where the tap was.
    await expectTogether(
      tester,
      '2,400.00 · Employer',
      'The amount is different',
    );
    await expectTogether(tester, 'The amount is different', 'Reason');
    await type(app, {'Reason': 'That was a refund'});
    await app.submit();
    await app.waitFor(find.text('The transaction is linked'));

    expect(payloadOf(app), {
      'payoutId': payoutId,
      'transactionId': right,
      'reason': 'That was a refund',
    });
    expect(same, isNot(right));
  });

  for (final isClosed in [false, true]) {
    testApp(
      'S-10 AC-93 the transaction of ${isClosed ? 'a closed' : 'the open'} '
      'payout says where it is corrected',
      (tester, app) async {
        final plan = addPayoutPlan(app.server);
        final server = app.server;
        // Read by the bank, as a salary usually is.
        final inflow = server.addTransaction(
          plan.card,
          250000,
          columns: {'merchant': 'Employer', 'source': 'notification'},
        );
        final payoutId = server.payouts.single['id']! as String;
        server.payouts.single['transaction_id'] = inflow;
        server.review(inflow, Payout(payoutId));

        if (isClosed) {
          server.periods.single
            ..['status'] = 'closed'
            ..['end_date'] = '2026-12-24';
        }

        await app.show();
        await app.signIn();
        await app.tap(find.widgetWithText(AccountLink, 'Card'));
        await app.tap(find.text('Employer'));

        if (isClosed) {
          await app.waitFor(find.text('It cannot be edited or deleted'));
          await app.waitFor(
            find.text(
              'It is the payout of a closed period: it cannot be corrected any '
              'more.',
            ),
          );
          expect(find.text('Correct the amount'), findsNothing);
          expect(find.text('Replace the transaction'), findsNothing);
          return;
        }

        await app.waitFor(find.text('It cannot be deleted: it is a payout'));
        expect(find.text('Correct the amount'), findsOneWidget);
        expect(find.text('Replace the transaction'), findsOneWidget);
      },
    );
  }

  /// "No payout" on November 24, 1,900 came today.
  /// [hasCuts]: the food was cut for it.
  Future<String> openDelayed(AppHarness app, {bool hasCuts = false}) async {
    final (:ids, :card) = addPayoutPlan(app.server);
    final server = app.server;
    if (hasCuts) {
      server.setDeviation(
        server.periods.last['id']! as String,
        ItemRef(ids.everyday),
        SetAmount(euros(400)),
        isCut: true,
      );
    }

    server.payouts.single
      ..['amount'] = 0
      ..['no_payout'] = true;
    final inflow = server.addTransaction(
      card,
      190000,
      columns: {'kind': 'large'},
    );
    server
      ..addToReview(inflow)
      ..editFeed = (feed) => withAllocation(
        feed,
        ids,
        Money(server.payouts.single['amount']! as int, eur),
        suggestions: [
          if (server.transactions[inflow]!['assignment'] == null)
            DelayedPayoutCandidate(inflow),
        ],
      );
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Is this the delayed payout?'));
    await app.tap(find.text('Answer'));
    await app.waitFor(find.text('No, other income'));

    return inflow;
  }

  testApp('S-10 AC-91 a late inflow becomes the payout', (tester, app) async {
    final inflow = await openDelayed(app);
    expect(
      find.text(
        'The payout of this period becomes 1,900.00 instead of 0. $_cutsBack',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Correct the amount'));

    expect(payloadOf(app), {'transactionId': inflow, 'isPayout': true});
    expect(find.text('Short by 642.50'), findsOneWidget);
    expect(find.text('The cuts are taken back'), findsNothing);
  });

  for (final isLost in [false, true]) {
    final how = isLost ? ', also after a lost answer' : '';
    testApp('S-10 AC-91 a late payout says that the cuts are taken back$how', (
      tester,
      app,
    ) async {
      await openDelayed(app, hasCuts: true);
      if (isLost) loseAnswer(app);
      await app.submit();

      if (isLost) {
        await app.waitFor(find.text('Server unavailable'));
        // The rows have no cuts any more.
        app.clock.advance(const Duration(minutes: 7));
        app.server
          ..losesSync = false
          ..change();
        await app.goOnline();
        await app.settle();
        await app.submit();
      }

      await app.waitUntil(
        () => find.text('The cuts are taken back').evaluate().isNotEmpty,
      );
      await app.waitFor(find.text('Correct the amount'));
      expect(app.server.applied, hasLength(1));
    });
  }

  testApp('S-10 AC-93 a payout that came after all is corrected from 0', (
    tester,
    app,
  ) async {
    final plan = addPayoutPlan(app.server);
    app.server.payouts.single
      ..['amount'] = 0
      ..['no_payout'] = true;
    app.server.editFeed = (feed) => withAllocation(feed, plan.ids, euros(0));
    await app.show();
    await app.signIn();
    await app.tap(find.text('Payout on Nov 24'));
    await app.tap(find.text('Correct the amount'));
    await type(app, {'Received': '1900'});

    expect(find.text(_cutsBack), findsOneWidget);
    // What is missing then, only the server knows.
    expect(find.textContaining('after this'), findsNothing);
  });

  testApp('S-10 AC-91 a late inflow can be other income', (tester, app) async {
    final inflow = await openDelayed(app);
    await app.tap(find.widgetWithText(TextButton, 'No, other income'));
    await app.waitFor(find.text('It is other income now'));

    expect(payloadOf(app), {'transactionId': inflow, 'isPayout': false});
    await app.settle();
    expect(find.text('Is this the delayed payout?'), findsNothing);
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('S-10 the page of the payout fits a small phone, $locale', (
      tester,
      app,
    ) async {
      final plan = addPayoutPlan(app.server);
      app.server.editFeed = (feed) =>
          withAllocation(feed, plan.ids, euros(2400));
      await loadNunito(tester);
      await app.show(locale: locale, size: const Size(320, 690), textScale: 2);
      await app.signIn();
      final texts = lookupAppLocalizations(locale);
      final day = DateFormat.MMMd(locale.languageCode)
          .format(DateTime(2026, 11, 24));
      await app.tap(find.text(texts.payoutOn(day)));
      await app.waitFor(find.text(texts.payoutCorrect));
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
