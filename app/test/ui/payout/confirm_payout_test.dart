import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/empty_state.dart';
import 'package:vektor_app/src/ui/money_text.dart';
import 'package:vektor_app/src/ui/payout/allocation_card.dart';
import 'package:vektor_app/src/ui/payout/allocation_result.dart';
import 'package:vektor_app/src/ui/step_bar.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import '../../support/payout.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart';
import 'payout_support.dart';

const _close = 'Close the period';
String _added(num amount, String name) =>
    'Transfer ${amount.toStringAsFixed(2)} to “$name”';
const _share = 'Share out the payout';

/// Today is December 24, the payday. The plan of the new period needs 2,542.50.
void main() {
  testApp('S-10 the answers of the dialog are one command', (
    tester,
    app,
  ) async {
    final (:ids, card: _) = await openDialog(app, open: true, inflow: 2500);

    // From the transaction that the server has found.
    expect(
      tester.widget<TextField>(app.field('Received')).controller!.text,
      '2500.00',
    );
    expect(find.text('Dec 24'), findsOneWidget);
    expect(find.text('Expected 2,400.00 to 2,800.00'), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);

    await next(app, _close);
    expect(find.text('180.00 will go to the reserve'), findsOneWidget);
    // The next contributions to it catch up.
    expect(inCard('Summer trip', 'Carry over to the new period'), findsNothing);
    await app.tap(inCard('Gym', 'Skipped'));
    await app.tap(inCard('Birthday gift', 'Carry over to the new period'));
    await app.tap(inCard('Emergency cushion', 'Skipped'));

    await next(app, _share);
    expect(app.server.applied, isEmpty);
    // 2,542.50, the gift, and 18.75 more that the trip catches up.
    expect(find.text('Short by 211.25'), findsOneWidget);
    await app.tap(find.text('Accept the cuts and confirm'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(app.server.applied, hasLength(1));
    final payload = payloadOf(app);
    expect(payload['expectedDate'], '2026-12-24');
    expect(payload['actualDate'], '2026-12-24');
    expect(payload['amount'], euros(2500).toJson());
    expect(payload['transactionId'], app.server.transactions.keys.single);
    expect(payload['closingMarks'], [
      ClosingMark(
        ItemRef(ids.gym, LocalDate(2026, 12, 10)),
        ClosingMarkKind.skipped,
      ).toJson(),
      ClosingMark(
        ItemRef(ids.gift, LocalDate(2026, 12, 9)),
        ClosingMarkKind.carried,
      ).toJson(),
      ClosingMark(ItemRef(ids.cushion), ClosingMarkKind.skipped).toJson(),
    ]);
    expect(payload['deviations'], [
      {
        'item': ItemRef(ids.laptop).toJson(),
        'change': SetAmount(euros(0)).toJson(),
      },
      {
        'item': ItemRef(ids.trip).toJson(),
        'change': SetAmount(euros(20)).toJson(),
      },
    ]);
    expect(payload.containsKey('surplusTo'), isFalse);
    // The feed does not ask any more.
    expect(find.text('Confirm the payout'), findsNothing);
  });

  testApp('S-10 S-11 an event that was moved has its new day in the dialog', (
    tester,
    app,
  ) async {
    final (:ids, card: _) = addPayoutPlan(app.server, open: true);
    app.server.setDeviation(
      app.server.periods.single['id']! as String,
      ItemRef(ids.gift, LocalDate(2026, 12, 9)),
      MoveDate(LocalDate(2026, 12, 12)),
    );
    await app.show();
    await app.signIn();
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('Received'));
    await type(app, {'Received': '2500'});

    /// The first frame of a step has the right day already: the user can
    /// answer at once.
    Future<void> next() async {
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pump();
    }

    await next();
    expect(find.text('Yearly event, Dec 12'), findsOneWidget);
    await app.tap(inCard('Birthday gift', 'Carry over to the new period'));

    await next();
    expect(find.text('Birthday gift, Dec 12'), findsOneWidget);
    expect(find.text('Birthday gift, Dec 9'), findsNothing);
  });

  testApp('S-10a AC-92 a dialog that is left changes nothing', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true);
    await type(app, {'Received': '2500'});
    await next(app, _close);
    await app.tap(inCard('Gym', 'Skipped'));
    await next(app, _share);

    // Back through the steps: the answers are still there.
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text(_close));
    expect(
      tester.getSemantics(inCard('Gym', 'Skipped')),
      isSemantics(isSelected: true),
    );
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Received'));
    expect(
      tester.widget<TextField>(app.field('Received')).controller!.text,
      '2500',
    );
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Your answers will not be saved'));
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text('Received'));
    await next(app, _close);
    expect(
      tester.getSemantics(inCard('Gym', 'Skipped')),
      isSemantics(isSelected: true),
    );
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Received'));
    await app.tap(find.byTooltip('Back'));
    await app.tap(find.text('Leave'));
    await app.waitFor(find.text('Payout awaiting confirmation'));

    expect(app.server.applied, isEmpty);
    expect(app.server.requests, isNot(contains('POST /v1/commands')));
    expect(app.server.payouts, hasLength(1));
  });

  testApp('S-10a without an answer the dialog is left at once', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true, inflow: 2500);
    await next(app, _close);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Received'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Is this the payout?'));

    expect(find.text('Your answers will not be saved'), findsNothing);
  });

  testApp('S-10 AC-20 nothing is cut without a confirmation', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    expect(find.text('Everything is marked'), findsOneWidget);
    // Nothing is above the cards, and no gap for it.
    expect(
      tester.getTopLeft(find.byType(EmptyState)).dy,
      closeTo(tester.getBottomLeft(find.byType(StepBar)).dy + 8, 0.01),
    );
    await next(app, _share);

    expect(find.text('Short by 42.50'), findsOneWidget);
    // In two columns the list is not below.
    expect(find.textContaining('elow'), findsNothing);
    expect(find.text('57.50'), findsOneWidget);
    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expectButtonUnder(tester, find.byType(AllocationCard));
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app).containsKey('deviations'), isFalse);
  });

  for (final (received, result) in const [
    (2500, 'Short by 42.50'),
    (2542.5, 'Everything fits'),
    (2700, '157.50 not allocated'),
  ]) {
    testApp('S-10 AC-207 "$result" stands under the payout in any window', (
      tester,
      app,
    ) async {
      await openDialog(app, inflow: received);
      await next(app, _close);
      await next(app, _share);
      final payout = find.byType(AllocationSum);
      final amounts = find.byType(AllocationCard);
      // What the payout leaves and where it can go.
      final under = [
        find.byType(AllocationResult),
        if (received == 2700) find.byType(SurplusField),
      ];
      expect(find.text(result), findsOneWidget);

      for (final width in const [1920.0, 1200.0, 1000.0, 800.0, 390.0]) {
        tester.view.physicalSize = Size(width, 1080);
        await tester.pump();
        final reason = '$width wide';

        var above = tester.getRect(payout);
        for (final part in under) {
          final rect = tester.getRect(part);
          expect(rect.left, closeTo(above.left, 0.01), reason: reason);
          expect(rect.top, closeTo(above.bottom + 8, 0.01), reason: reason);
          above = rect;
        }

        final card = tester.getRect(amounts);
        if (width < 800) {
          expect(card.top, closeTo(above.bottom + 8, 0.01), reason: reason);
        } else {
          expect(card.left, greaterThan(above.right), reason: reason);
          expect(
            card.top,
            closeTo(tester.getTopLeft(payout).dy, 0.01),
            reason: reason,
          );
        }

        // The hint is in the card, above the amounts and in line with them.
        final hint = tester.getRect(find.textContaining('Tap an amount'));
        final first = tester.getRect(find.text('Mandatory payments'));
        expect(hint.top, greaterThan(card.top), reason: reason);
        expect(hint.bottom, lessThan(first.top), reason: reason);
        expect(hint.left, closeTo(first.left, 0.01), reason: reason);
      }
    });
  }

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    for (final (width, textScale, isUnder) in const [
      (390.0, 1.0, false),
      (320.0, 2.0, true),
    ]) {
      testApp('S-10 the amount of a long name is '
          '${isUnder ? 'under it' : 'at the right'}, '
          '$width wide, letters × $textScale, $locale', (tester, app) async {
        addPayoutPlan(app.server, inflow: 2500);
        await loadNunito(tester);
        await app.show(
          locale: locale,
          size: Size(width, 844),
          textScale: textScale,
        );
        await app.signIn();
        final texts = lookupAppLocalizations(locale);
        await app.waitFor(find.text(texts.payoutConfirm));
        await app.tap(find.text(texts.payoutConfirm));
        await app.waitFor(find.text(texts.payoutReceived));
        await app.tap(find.text(texts.continueAction));
        await app.waitFor(find.text(texts.payoutAllMarked));
        await app.tap(find.text(texts.continueAction));
        await app.waitFor(find.text(texts.payoutNoCuts));

        Rect amountOf(num amount) => tester.getRect(
          find.descendant(
            of: find.byType(AllocationCard),
            matching: find.text(
              moneyText(
                tester.element(find.byType(AllocationCard)),
                euros(amount),
              ),
            ),
          ),
        );
        final name = tester.getRect(find.text(texts.payoutLine));
        final amount = amountOf(300);

        if (isUnder) {
          expect(amount.top, greaterThan(name.bottom));
        } else {
          expect(amount.left, greaterThan(name.right));
          expect(amount.center.dy, closeTo(name.center.dy, 0.5));
          for (final other in const [880, 900, 250, 112.5, 57.5]) {
            expect(amountOf(other).right, closeTo(amount.right, 2.01));
          }
        }
        expect(brokenWords(tester), isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testApp('S-10 AC-20 what no cut can cover is said', (tester, app) async {
    await openDialog(app);
    // 880 are mandatory.
    await type(app, {'Received': '500'});
    await next(app, _close);
    await next(app, _share);

    expect(find.text('Short by 2,042.50'), findsOneWidget);
    expect(
      find.textContaining(
        'Even with these, 380.00 is missing. The app does not cut payments: '
        'you can change their amounts under “Mandatory payments”.',
      ),
      findsOne,
    );
  });

  testApp('S-10 one amount can be changed for this period', (
    tester,
    app,
  ) async {
    final (:ids, card: _) = await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);

    await app.tap(find.text('Everyday spending'));
    await app.waitFor(find.text('900.00 in the plan'));
    await type(app, {'Amount': '857,50'});
    await app.tap(find.text('Use this amount'));
    await app.waitFor(find.text('Everything fits'));
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['deviations'], [
      {
        'item': ItemRef(ids.everyday).toJson(),
        'change': SetAmount(euros(857.5)).toJson(),
      },
    ]);
  });

  testApp('S-10 AC-20 an amount of the user is not cut further', (
    tester,
    app,
  ) async {
    final (:ids, card: _) = await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);

    // Without it the laptop would be cut to 57.50.
    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text('100.00 in the plan'));
    await type(app, {'Amount': '80'});
    await app.tap(find.text('Use this amount'));
    await app.waitFor(find.text('Short by 22.50'));
    await app.tap(find.text('Accept the cuts and confirm'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['deviations'], [
      {
        'item': ItemRef(ids.laptop).toJson(),
        'change': SetAmount(euros(80)).toJson(),
      },
      {
        'item': ItemRef(ids.trip).toJson(),
        'change': SetAmount(euros(90)).toJson(),
      },
    ]);
  });

  testApp('S-10 AC-58 what is left over goes to a pot, or stays', (
    tester,
    app,
  ) async {
    final (:ids, card: _) = await openDialog(app, inflow: 2700);
    await next(app, _close);
    await next(app, _share);

    expect(find.text('157.50 not allocated'), findsOneWidget);
    expect(find.text('Leave it to spend and confirm'), findsOneWidget);
    await app.tap(find.text('Laptop').first);
    expect(find.text('Add 157.50 to “Laptop” and confirm'), findsOneWidget);

    await app.tap(find.text('Set aside only a part'));
    await type(app, {'How much to set aside': '200'});
    // More than there is.
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter how much to set aside.'), findsOneWidget);
    await type(app, {'How much to set aside': '50'});
    await app.tap(find.text('Add 50.00 to “Laptop” and confirm'));
    await app.waitFor(find.text(_added(50, 'Laptop')));
    expect(find.text('The payout is confirmed'), findsNothing);

    expect(
      payloadOf(app)['surplusTo'],
      Split(SavingsTarget.goal(ids.laptop), euros(50)).toJson(),
    );
  });

  testApp('S-10 without a payout the amount is 0 on the payday', (
    tester,
    app,
  ) async {
    // Not even the transaction that looks like it.
    addPayoutPlan(app.server, open: true, inflow: 300);
    await app.show();
    await app.signIn();
    await app.tap(find.text('There will be no payout'));
    await app.waitFor(find.text('The payout is recorded as 0'));
    expect(find.textContaining('the new one begins on Dec 24'), findsOne);

    await app.tap(find.text('Continue without a payout'));
    await app.waitFor(find.text(_close));
    await next(app, _share);
    // All of the plan is missing.
    expect(find.text('Short by 2,561.25'), findsOneWidget);
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The payout is confirmed'));

    final payload = payloadOf(app);
    expect(payload['noPayout'], isTrue);
    expect(payload['amount'], euros(0).toJson());
    expect(payload['actualDate'], '2026-12-24');
    expect(payload['transactionId'], isNull);
  });

  testApp('S-10 another transaction is chosen by hand', (tester, app) async {
    final (ids: _, :card) = addPayoutPlan(app.server, inflow: 300);
    final salary = app.server.addTransaction(
      card,
      250000,
      at: '2026-12-22T10:00:00.000Z',
      on: '2026-12-22',
      columns: {'merchant': 'Employer'},
    );
    // Of the period before, of another account, an expense.
    app.server
      ..addTransaction(
        card,
        240000,
        on: '2026-11-20',
        columns: {'merchant': 'Before'},
      )
      ..addTransaction(card, -5000, columns: {'merchant': 'Shop'})
      ..addTransaction(
        app.server.addAccount('Cash'),
        10000,
        columns: {'merchant': 'Elsewhere'},
      );
    await app.show();
    await app.signIn();
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('Received'));

    await app.tap(find.text('Choose another transaction'));
    await app.waitFor(find.text('Employer'));
    for (final other in ['Before', 'Shop', 'Elsewhere']) {
      expect(find.text(other), findsNothing);
    }
    await app.tap(find.text('Employer'));
    await app.waitFor(find.text('Received'));
    // Its amount and its day.
    expect(
      tester.widget<TextField>(app.field('Received')).controller!.text,
      '2500.00',
    );
    expect(find.text('Dec 22'), findsOneWidget);
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Nov 24 – Dec 21'));
    await next(app, _share);
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['transactionId'], salary);
    expect(payloadOf(app)['actualDate'], '2026-12-22');
  });

  testApp('S-10 a payout is confirmed without a transaction', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);

    await app.tap(find.text('It is not this one'));
    await type(app, {'Received': '2542.50'});
    await next(app, _close);
    await next(app, _share);
    expect(find.text('Everything fits'), findsOneWidget);
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['transactionId'], isNull);
  });

  testApp('S-10 the amount and the day are asked for', (tester, app) async {
    await openDialog(app);

    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await type(app, {'Received': '2500'});
    expect(app.canSubmit, isTrue);

    await pickDay(app, 'Arrived on', '25');
    expect(app.canSubmit, isFalse);
    expect(find.text('This day has not come yet.'), findsOneWidget);
  });

  testApp('S-10 the list depends on the day that is chosen', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true);
    await type(app, {'Received': '3000'});
    // The gym is on that day, it is of the new period.
    await pickDay(app, 'Arrived on', '10');
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Nov 24 – Dec 9'));

    expect(find.text('Gym'), findsNothing);
    expect(find.text('Birthday gift'), findsOneWidget);
  });

  testApp('S-10 the first payout has no list and no reserve', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true, isInitial: true, inflow: 2542.5);

    expect(find.text('Step 1 of 2'), findsOneWidget);
    await next(app, _share);
    expect(find.text('Step 2 of 2'), findsOneWidget);
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['closingMarks'], isEmpty);
  });

  testApp('S-10 without a forecast the plan is not promised', (
    tester,
    app,
  ) async {
    await openDialog(app, hasForecast: false, inflow: 2500);
    await next(app, _close);
    await next(app, _share);

    expect(
      find.text('The new plan is counted after you confirm'),
      findsOneWidget,
    );
    expect(find.text('Everything fits'), findsNothing);
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('The payout is confirmed'));
  });

  testApp('S-10 a list that has changed is shown again with the answers', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true, inflow: 2500);
    await next(app, _close);
    await app.tap(inCard('Gym', 'Skipped'));
    await app.tap(inCard('Birthday gift', 'Skipped'));
    await next(app, _share);

    app.server.commandRefusal = (
      'invalidPayload',
      {'field': 'payload.closingMarks[0].item'},
    );
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The list has changed'));

    expect(find.text('Gym'), findsNothing);
    expect(
      tester.getSemantics(inCard('Birthday gift', 'Skipped')),
      isSemantics(isSelected: true),
    );
    app.server.commandRefusal = null;
    await next(app, _share);
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(payloadOf(app)['closingMarks'], hasLength(1));
  });

  testApp('S-10 a transaction that was used meanwhile is chosen again', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);
    app.server.commandRefusal = ('alreadyReviewed', const {});
    await app.tap(find.text('Confirm without cuts'));

    await app.waitFor(find.text('This transaction cannot be the payout'));
    expect(find.text('Received'), findsOneWidget);
    expect(find.text('It is not this one'), findsNothing);
  });

  testApp('S-10 a lost answer does not make a second payout', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);
    final ids = <String>[];
    app.server.onCommand = ids.add;
    loseAnswer(app);
    await app.tap(find.text('Accept the cuts and confirm'));
    await app.waitFor(find.textContaining('it will not be confirmed twice'));

    // Only the same may be sent again.
    expect(find.text('Confirm without cuts'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The payout may have been confirmed already'));
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text(_share));
    app.server.losesSync = false;
    await app.goOnline();
    await app.waitFor(find.text('The payout is confirmed'));

    expect(
      find.text('Another device has confirmed this payout first'),
      findsNothing,
    );
    expect(ids.toSet(), hasLength(1));
    expect(app.server.payouts, hasLength(2));
  });

  testApp('S-10 the answer is lost before the server, the same is sent again', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);
    final ids = <String>[];
    app.server.onCommand = ids.add;
    loseAnswer(app);
    await app.tap(find.text('Accept the cuts and confirm'));
    await app.waitFor(find.text('Try again'));
    // It is seen together with what asks for it.
    for (final text in [
      find.textContaining('it will not be confirmed twice'),
      find.text('Try again'),
    ]) {
      final Rect(:top, :bottom) = tester.getRect(text);
      expect(top, greaterThanOrEqualTo(0));
      expect(bottom, lessThanOrEqualTo(844));
    }
    app.server.losesSync = false;
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('The payout is confirmed'));

    expect(ids.toSet(), hasLength(1));
    expect(app.server.payouts, hasLength(2));
  });

  for (final (button, inflow, deviations, hasSurplus) in [
    ('Accept the cuts and confirm', 2500, 1, false),
    ('Confirm without cuts', 2500, 0, false),
    ('Add 157.50 to “Emergency cushion” and confirm', 2700, 0, true),
    ('Leave it to spend and confirm', 2700, 0, false),
    ('Confirm the payout', 2542.5, 0, false),
  ]) {
    testApp('S-10 a lost answer: “$button” is sent again as it was', (
      tester,
      app,
    ) async {
      await openDialog(app, inflow: inflow);
      await next(app, _close);
      await next(app, _share);
      final ids = <String>[];
      app.server.onCommand = ids.add;
      // It does not get to the server: what comes second is what is saved.
      var lost = 0;
      app.server.before = (request) async {
        if (lost == 2 || request != 'POST /v1/commands') return;

        lost++;
        throw http.ClientException('Connection reset');
      };
      await app.tap(find.text(button));
      // Its button says it, too.
      await app.waitFor(find.textContaining('sends the same again, “$button”'));
      expect(app.server.applied, isEmpty);
      // Only the same can be sent.
      expect(find.byType(TextButton), findsNothing);
      // Meanwhile time goes on, and for a command with cuts or a surplus the
      // feed has no forecast any more: from it another one would be made.
      app.clock.advance(const Duration(minutes: 7));

      if (deviations > 0 || hasSurplus) {
        final usual = app.server.editFeed!;
        app.server.editFeed = (feed) {
          final FeedView(:rev, :computedFor, :current, :canSpend) = usual(feed);

          return FeedView(
            rev: rev,
            computedFor: computedFor,
            current: current,
            canSpend: canSpend,
          );
        };
      }

      app.server.change();
      await app.goOnline();
      await app.settle();
      await app.tap(find.text('Try again'));
      // It is lost once more.
      await app.waitUntil(() => lost == 2);
      await app.waitFor(find.textContaining('sends the same again, “$button”'));
      await app.goOnline();
      await app.settle();
      await app.tap(find.text('Try again'));
      await app.waitFor(
        hasSurplus
            ? find.textContaining('Transfer 157.50 to')
            : find.text('The payout is confirmed'),
      );

      expect(ids, hasLength(1));
      final payload = payloadOf(app);
      expect(payload['deviations'] ?? const <Object?>[], hasLength(deviations));
      expect(payload['surplusTo'], hasSurplus ? isNotNull : isNull);
    });
  }

  testApp('S-10 AC-28 what a goal has paid for on the payday can be set aside '
      'again', (tester, app) async {
    final server = app.server;
    final (:ids, card: _) = addPayoutPlan(server, open: true, inflow: 2700);
    final laptop = SavingsTarget.goal(ids.laptop);
    // 860 of 900 were there, and 200 of them paid for something today.
    server.addOpening(laptop, 86000);
    final spent = server.addTransaction(
      ids.pillow,
      -20000,
      at: '2026-12-24T08:00:00.000Z',
      on: '2026-12-24',
    );
    server
      ..addTransfer(spent, FromGoal(ids.laptop))
      ..take(spent, FromGoal(ids.laptop));
    final usual = server.editFeed!;
    server.editFeed = (feed) {
      final view = usual(feed);

      return FeedView(
        rev: view.rev,
        computedFor: view.computedFor,
        current: view.current,
        canSpend: view.canSpend,
        payouts: view.payouts,
        savings: [
          for (final pot in view.savings)
            pot.target == laptop
                ? savingsOf(
                    ids.laptop,
                    ids.pillow,
                    accumulated: 660,
                    contribution: 100,
                  )
                : pot,
        ],
        suggestions: view.suggestions,
      );
    };
    await app.show();
    await app.signIn();
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('Received'));

    // The period that closes had to add 40 only.
    await next(app, _close);
    expect(inCard('Laptop', '40.00'), findsOneWidget);
    await next(app, _share);
    // The plan of the new one adds the same 40, and there is room for 200 more.
    expect(find.text('198.75 not allocated'), findsOneWidget);
    await app.tap(find.text('Laptop').first);
    await app.tap(find.text('Add 198.75 to “Laptop” and confirm'));
    await app.waitFor(find.text(_added(198.75, 'Laptop')));

    expect(payloadOf(app)['surplusTo'], Split(laptop, euros(198.75)).toJson());
  });

  testApp('S-10 its own payout is not that of another device', (
    tester,
    app,
  ) async {
    // The server counts the contributions its own way.
    await openDialog(app, inflow: 2700);
    await next(app, _close);
    await next(app, _share);
    app.server.beforeAnswer = (request) async {
      if (request == 'POST /v1/commands') {
        app.server.periods.last['allocation'] = const <Object?>[];
      }
    };
    await app.tap(find.text('Laptop').last);
    await app.waitFor(find.text('100.00 in the plan'));
    await type(app, {'Amount': '80'});
    await app.tap(find.text('Use this amount'));
    await app.tap(find.text('Add 177.50 to “Emergency cushion” and confirm'));
    await app.waitFor(find.text(_added(177.5, 'Emergency cushion')));

    expect(find.textContaining('Another device'), findsNothing);
  });

  testApp('S-10 the same payout of another device leaves out the surplus', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2700);
    await next(app, _close);
    await next(app, _share);
    app.server.before = (request) async {
      if (request == 'POST /v1/commands') {
        // All the same, but nothing is set aside.
        app.server.confirmPayout({
          'expectedDate': '2026-12-24',
          'actualDate': '2026-12-24',
          'amount': euros(2700).toJson(),
          'transactionId': app.server.transactions.keys.single,
          'closingMarks': const <Object?>[],
        });
      }
    };
    await app.tap(find.text('Add 157.50 to “Emergency cushion” and confirm'));

    await app.waitFor(
      find.text('Another device has confirmed this payout first'),
    );
    expect(find.textContaining('Transfer 157.50 to'), findsNothing);
  });

  Map<String, Object?> elsewhere(num amount) => {
    'expectedDate': '2026-12-24',
    'actualDate': '2026-12-23',
    'amount': euros(amount).toJson(),
    'closingMarks': const <Object?>[],
  };

  testApp('S-10 another device was first while the dialog is open', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    app.server
      ..confirmPayout(elsewhere(2400))
      ..change();

    await app.waitFor(
      find.text('Another device has confirmed this payout first'),
    );
    expect(
      find.textContaining('It is 2,400.00, the period begins on Dec 23.'),
      findsOneWidget,
    );
    expect(app.server.applied, isEmpty);
    await app.tap(find.text('Open the payout'));
    await app.waitFor(find.text('Correct the amount'));
  });

  testApp('S-10 another device was first at the same moment', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);
    // The server keeps the first one and does not refuse the second.
    app.server.before = (request) async {
      if (request == 'POST /v1/commands') {
        // Only the amount is not the same.
        app.server.confirmPayout({
          ...elsewhere(2400),
          'actualDate': '2026-12-24',
          'transactionId': app.server.transactions.keys.single,
        });
      }
    };
    await app.tap(find.text('Confirm without cuts'));

    await app.waitFor(
      find.text('Another device has confirmed this payout first'),
    );
    expect(find.text('The payout is confirmed'), findsNothing);
  });

  testApp('S-10 S-10f another device has said "no payout" first', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await next(app, _close);
    await next(app, _share);
    // The answer comes before the news of the other device.
    final news = Completer<void>();
    app.server.syncHeld = news.future;
    app.server.before = (request) async {
      if (request == 'POST /v1/commands') {
        app.server
          ..confirmPayout({
            ...elsewhere(0),
            'actualDate': '2026-12-24',
            'noPayout': true,
          })
          ..change();
      }
    };
    await app.tap(find.text('Accept the cuts and confirm'));

    await app.waitFor(
      find.text('Another device has recorded that there was no payout'),
    );
    expect(find.text('This transaction cannot be the payout'), findsNothing);
    expect(find.text(_share), findsOneWidget);
    expect(app.server.payouts.last['amount'], 0);
    app.server.before = null;
    news.complete();
    await app.tap(find.text('Open the payout'));
    await app.waitFor(find.text('Correct the amount'));
  });

  testApp('S-10 without a connection everything but the end works', (
    tester,
    app,
  ) async {
    await openDialog(app, inflow: 2500);
    await app.goOffline();
    await app.waitFor(find.textContaining('To confirm it, you need'));
    await next(app, _close);
    await next(app, _share);
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('Server connection needed'));

    await app.goOnline();
    await app.tap(find.text('Confirm without cuts'));
    await app.waitFor(find.text('The payout is confirmed'));
  });

  testApp('S-10 a transfer that was made is entered from the list', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true, inflow: 2500);
    await next(app, _close);
    // Of three contributions only the first one says it.
    expect(
      find.text('The transfer is recorded with a day before Dec 24.'),
      findsOneWidget,
    );
    await app.tap(
      inCard('Emergency cushion', 'The transfer happened: enter it'),
    );
    await app.waitFor(find.text('Continue'));

    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '250.00',
    );
    // Today is of the new period already.
    expect(find.text('Dec 23, 12:00'), findsOneWidget);
    expect(find.textContaining('a day before Dec 24'), findsOneWidget);
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Save'));
    await app.waitFor(find.text(_close));

    final payload = payloadOf(app);
    expect('${payload['occurredAt']}', startsWith('2026-12-23T'));
  });

  testApp('S-10 a transfer of the new period is not entered from the list', (
    tester,
    app,
  ) async {
    await openDialog(app, open: true, inflow: 2500);
    await next(app, _close);
    await app.tap(
      inCard('Emergency cushion', 'The transfer happened: enter it'),
    );
    await app.waitFor(find.text('Dec 23, 12:00'));
    await app.tap(find.text('Dec 23, 12:00'));
    await tester.pumpAndSettle();
    await app.tap(find.text('24').hitTestable());
    await app.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await app.tap(find.text('OK'));
    await app.waitFor(find.text('Choose an earlier day.'));

    expect(app.canSubmit, isFalse);
    expect(app.server.applied, isEmpty);
  });

  testApp('S-10 a salary that came early can be confirmed before the payday', (
    tester,
    app,
  ) async {
    addPayoutPlan(
      app.server,
      expected: LocalDate(2026, 12, 27),
      inflow: 2542.5,
    );
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Is this the payout?'));

    // It can still come.
    expect(find.text('There will be no payout'), findsNothing);
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('Received'));
    expect(find.text('There will be no payout'), findsNothing);
    await next(app, _close);
    await next(app, _share);
    await app.tap(find.text('Confirm the payout'));
    await app.waitFor(find.text('The payout is confirmed'));

    // The rhythm of the payouts goes by the expected day.
    expect(payloadOf(app)['expectedDate'], '2026-12-27');
    expect(payloadOf(app)['actualDate'], '2026-12-24');
  });

  testApp('S-10 before the payday nothing is asked without a transaction', (
    tester,
    app,
  ) async {
    addPayoutPlan(app.server, expected: LocalDate(2026, 12, 27));
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Payout on Nov 24'));

    expect(find.text('Confirm the payout'), findsNothing);
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('S-10 every step fits a small phone in a large font, $locale', (
      tester,
      app,
    ) async {
      addPayoutPlan(app.server, open: true, inflow: 2500);
      await loadNunito(tester);
      await app.show(locale: locale, size: const Size(320, 690), textScale: 2);
      await app.signIn();
      final texts = lookupAppLocalizations(locale);
      final confirm = texts.payoutConfirm;
      final onward = texts.continueAction;
      await app.waitFor(find.text(confirm));
      expect(brokenWords(tester), isEmpty);
      await app.tap(find.text(confirm));
      await app.waitFor(find.text(texts.payoutReceived));
      expect(brokenWords(tester), isEmpty);
      await app.tap(find.text(onward));
      await app.waitFor(find.text(texts.payoutMarkSkipped));
      expect(brokenWords(tester), isEmpty);
      await app.tap(find.text(onward));
      await app.waitFor(find.text(texts.payoutNoCuts));
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
