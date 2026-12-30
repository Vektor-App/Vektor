import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../entry/entry_support.dart';

const _command = 'POST /v1/commands';
const _other = '00000000-0000-4000-a000-000000000001';

void main() {
  final button = find.widgetWithText(TextButton, 'Back to review');

  Future<void> open(AppHarness app) async {
    app.server.change();
    await app.tap(find.text('Card').last);
    await app.waitFor(find.byType(TransactionLine));
    await app.tap(find.byType(TransactionLine));
    await app.waitFor(find.byType(TransactionScreen));
    await app.waitFor(find.text('Recorded', skipOffstage: false));
    await app.tester.pumpAndSettle();
  }

  /// The screen of one that was reviewed with [assignment].
  Future<String> openReviewed(
    AppHarness app,
    Assignment? assignment, {
    int minor = -24000,
    Map<String, Object?> columns = const {},
  }) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(
      card,
      minor,
      columns: {'kind': 'large', ...columns},
    );
    app.server
      ..addToReview(id)
      ..review(id, assignment);
    await open(app);

    return id;
  }

  for (final (assignment, minor, type) in [
    (const Everyday(), -24000, 'everyday'),
    (const LargeOther(), -24000, 'largeOther'),
    (const PeopleUnexpected(), -24000, 'peopleUnexpected'),
    (const EventSpend(_other), -24000, 'eventSpend'),
    (PaymentPaid(_other, LocalDate(2026, 12, 20)), -24000, 'paymentPaid'),
    (const OtherIncome(), 32000, 'otherIncome'),
  ]) {
    testApp('a decision is undone after the review is left: $type', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      final id = await openReviewed(app, assignment, minor: minor);

      await app.tap(button);
      await app.waitFor(find.text('Waits for review'));

      expect(app.server.applied.single['type'], 'unassign');
      expect(app.server.applied.single['payload'], {
        'transactionId': id,
        'assignment': assignment.toJson(),
      });
      expect(find.text('to review'), findsWidgets);
      expect(button, findsNothing);
      expect(
        tester
            .getSemantics(find.text('Waits for review'))
            .getSemanticsData()
            .flagsCollection
            .isLiveRegion,
        isTrue,
      );
      semantics.dispose();
    });
  }

  testApp('the result is seen on a small phone, and the keyboard goes on from '
      'it', (tester, app) async {
    await openReviewed(app, const LargeOther());
    tester.view.physicalSize = const Size(320, 480);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    await tester.ensureVisible(button);
    Focus.of(tester.element(find.text('Back to review'))).requestFocus();
    await tester.pump();

    await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));
    await app.waitFor(find.text('Waits for review'));
    await app.settle();

    expect(find.text('Waits for review').hitTestable(), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      find.descendant(
        of: find.byElementPredicate(
          (element) => element == FocusManager.instance.primaryFocus!.context!,
        ),
        matching: find.text('Edit'),
      ),
      findsOneWidget,
    );
  });

  for (final (minor, isBelow) in [(-19999, true), (-20000, false)]) {
    testApp('says why $minor waits', (tester, app) async {
      await openReviewed(app, null, minor: minor);
      await app.waitFor(find.text('Waits for review'));

      expect(
        find.textContaining('Say what it was in "Review".'),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'It is below your threshold of 200.00, but it still waits for you.',
        ),
        isBelow ? findsOneWidget : findsNothing,
      );
    });
  }

  testApp('is not offered for a payout', (tester, app) async {
    await openReviewed(app, const Payout(_other), minor: 32000);

    expect(button, findsNothing);
    expect(find.text('Waits for review'), findsNothing);
  });

  for (final (name, columns) in [
    ('everyday', const <String, Object?>{}),
    (
      'other large',
      {'kind': 'large', 'assignment': const LargeOther().toJson()},
    ),
  ]) {
    testApp('is not offered for what was never in the review: $name', (
      tester,
      app,
    ) async {
      final (:card, cash: _, savings: _) = await openFeed(app);
      app.server.addTransaction(card, -24000, columns: columns);
      await open(app);

      expect(find.text('Edit'), findsOneWidget);
      expect(button, findsNothing);
      expect(find.text('Waits for review'), findsNothing);
    });
  }

  testApp('waits for the connection', (tester, app) async {
    await openReviewed(app, const LargeOther());
    expect(tester.widget<TextButton>(button).enabled, isTrue);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(tester.widget<TextButton>(button).enabled, isFalse);
  });

  testApp('a refusal is shown at the button', (tester, app) async {
    await openReviewed(app, const LargeOther());
    app.server.commandRefusal = ('invalidPayload', const {});

    await app.tap(button);
    await app.waitFor(find.text('The server has refused the request'));

    expect(tester.widget<TextButton>(button).enabled, isTrue);
    expect(find.text('Waits for review'), findsNothing);
  });

  testApp('a lost answer can be repeated', (tester, app) async {
    final sync = Completer<void>();
    await openReviewed(app, const LargeOther());
    app.server
      ..losesAnswerTo = _command
      ..syncHeld = sync.future;

    await app.tap(button);
    await app.waitFor(find.text('Server unavailable'));
    await app.tap(button);
    sync.complete();

    await app.waitFor(find.text('Waits for review'));
    expect(find.text('Server unavailable'), findsNothing);
  });

  testApp('a decision of another device is not undone unseen', (
    tester,
    app,
  ) async {
    final id = await openReviewed(app, const LargeOther());
    app.server.review(id, const Everyday());

    await app.tap(button);
    await app.settle();
    app.server.change();

    await app.waitFor(find.text('-240.00: already reviewed'));
    expect(find.byType(RefusalBlock), findsNothing);
    expect(app.server.applied, isEmpty);
    expect(
      app.server.transactions[id]!['assignment'],
      const Everyday().toJson(),
    );
    expect(tester.widget<TextButton>(button).enabled, isTrue);
  });

  for (final wasInReview in [true, false]) {
    testApp('UC-25: a refusal for an account that another device has archived '
        'goes when that is known here, '
        '${wasInReview ? 'back to review' : 'cancel assignment'}', (
      tester,
      app,
    ) async {
      final sync = Completer<void>();
      final day = LocalDate(2026, 12, 20);
      final (:card, cash: _, savings: _) = await openFeed(app);
      final rent = app.server.addPlanVersion(
        MandatoryPayment(
          name: 'Rent',
          amount: euros(240),
          frequency: const EveryPeriod(20),
          accountId: card,
        ),
      );
      final id = app.server.addTransaction(
        card,
        -24000,
        columns: {'assignment': PaymentPaid(rent, day).toJson()},
      );
      if (wasInReview) {
        app.server
          ..addToReview(id)
          ..review(id, PaymentPaid(rent, day));
      }
      app.server.editFeed = (feed) => withPayments(feed, [
        PaymentView(
          itemId: rent,
          occurrence: day,
          amount: euros(240),
          mark: PaymentMark.paid,
          transactionId: id,
        ),
      ]);
      await open(app);
      final cancel = find.text('Cancel assignment');
      final first = find.text('Restore the account first');
      final restore = find.text('Restore the account');

      if (!wasInReview) {
        await app.tap(cancel);
        await app.waitFor(find.byType(CancelAssignmentScreen));
      }
      app.server
        ..syncHeld = sync.future
        ..commandRefusal = ('accountArchived', {'accountId': card});
      await app.tap(wasInReview ? button : cancel.last);
      await app.waitFor(find.byType(RefusalBlock));
      expect(first, findsOneWidget);

      app.server
        ..commandRefusal = null
        ..archiveAccount(card);
      sync.complete();
      await app.waitFor(restore);
      expect(find.byType(RefusalBlock), findsNothing);

      await app.tap(restore);
      await app.waitUntil(() => first.evaluate().isEmpty);
      await app.tap(wasInReview ? button : cancel.last);
      await app.waitUntil(() => app.server.applied.last['type'] == 'unassign');
    });
  }
}
