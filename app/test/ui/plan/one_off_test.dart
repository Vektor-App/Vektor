import 'package:flutter_test/flutter_test.dart' hide Skip;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/plan/date_field.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import 'one_off_support.dart';
import 'plan_support.dart' show loseAnswer, payloadOf, type;

/// Chooses [day] of the month that the calendar shows, or of one [months] later.
Future<void> _pickDay(
  AppHarness app,
  String day, {
  int months = 0,
  String field = 'Choose',
}) async {
  await app.tap(find.text(field));
  await app.tester.pumpAndSettle();
  for (var i = 0; i < months; i++) {
    await app.tester.tap(find.byTooltip('Next month'));
    await app.tester.pumpAndSettle();
  }
  await app.tester.tap(find.text(day).last);
  await app.tester.pump();
  await app.tester.tap(find.text('OK'));
  await app.tester.pumpAndSettle();
  await app.settle();
}

Map<String, Object?> _deviation(
  OneOffItems ids,
  ItemRef item,
  DeviationChange change, {
  String? reason,
}) => {
  'periodId': ids.period,
  'item': item.toJson(),
  'change': change.toJson(),
  'reason': ?reason,
};

void main() {
  Future<void> openGift(AppHarness app) async {
    await openBreakdown(app);
    await app.tap(find.text('Birthday gift'));
    await app.waitFor(find.text('This time'));
  }

  testApp('S-11d a contribution is skipped only in this period, and comes back '
      'to the plan', (tester, app) async {
    final ids = await openOneOffs(app);
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('Only for Dec 15 – Jan 14, 2027'));
    await app.tap(find.text('Skip'));

    expect(find.text('Nothing is kept for it in this period'), findsOneWidget);
    expect(
      find.text(
        'The goal may be reached later. '
        'The next contributions stay as they are in the plan.',
      ),
      findsOneWidget,
    );
    await type(app, {'Reason, if you like': ' A car repair '});
    await app.tap(find.text('Skip this contribution'));
    await app.waitFor(find.text('Saved, only for this period'));

    expect(
      payloadOf(app),
      _deviation(
        ids,
        ItemRef(ids.laptop),
        const Skip(),
        reason: 'A car repair',
      ),
    );
    expect(app.server.applied.single['type'], 'setDeviation');

    // On the page of the pot.
    expect(find.text('skipped'), findsOneWidget);
    await app.tap(find.text('Edit'));
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('It is skipped in this period'));
    expect(find.text('“A car repair”'), findsOneWidget);
    // It is offered as the plan has it.
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '100.00',
    );
    await app.tap(find.text('Back to the plan: 100.00'));
    await app.waitFor(find.text('Saved, only for this period'));
    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.laptop), SetAmount(euros(100))),
    );

    expect(find.text('skipped'), findsNothing);
    await app.tap(find.text('Edit'));
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('Another amount'));
    expect(find.text('It is skipped in this period'), findsNothing);
    expect(find.textContaining('Back to the plan'), findsNothing);
  });

  testApp('extra contributions are shown together, and another amount takes '
      'their place', (tester, app) async {
    final ids = await openOneOffs(
      app,
      laptopDeposited: 130,
      free: 20,
      before: (ids) {
        for (final extra in [50, 25]) {
          app.server.setDeviation(
            ids.period,
            ItemRef(ids.laptop),
            ExtraContribution(euros(extra)),
          );
        }
      },
    );
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('Now 175.00, in the plan 100.00'));

    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '175.00',
    );
    expect(app.canSubmit, isFalse);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    // Only 20 of the payout are free.
    await type(app, {'Amount': '200'});
    expect(find.text('5.00 more than is left of the payout'), findsOneWidget);
    await expectTogether(
      tester,
      'Another amount',
      '5.00 more than is left of the payout',
    );
    await type(app, {'Amount': '195'});
    expect(find.textContaining('more than is left'), findsNothing);
    await type(app, {'Amount': '120'});
    expect(
      find.textContaining('130.00 is set aside already, it stays there.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Saved, only for this period'));

    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.laptop), SetAmount(euros(120))),
    );
  });

  testApp('a goal "by a date" makes up for it with the next contributions', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openPotItem(app, 'Summer trip');
    await app.tap(find.text('Only for this period'));
    await app.tap(find.text('Skip'));
    await app.waitFor(
      find.text('The next contributions get larger, to be in time.'),
    );
    await app.tap(find.text('Another amount'));
    await type(app, {'Amount': '200'});
    expect(find.text('The next contributions get smaller.'), findsOneWidget);
  });

  testApp('S-11 an event is moved once, out of the period and back', (
    tester,
    app,
  ) async {
    final ids = await openOneOffs(app);
    final gift = ItemRef(ids.gift, giftDay);
    await openGift(app);

    expect(app.canSubmit, isFalse);
    expect(find.text('Choose the date of the event.'), findsOneWidget);
    await _pickDay(app, '12');
    expect(find.text('It stays in this period'), findsOneWidget);
    await _pickDay(app, '20', field: 'Jan 12, 2027');
    expect(
      find.text('It moves to the period from Jan 15, 2027'),
      findsOneWidget,
    );
    expect(
      find.text('The plan for the next years does not change.'),
      findsOneWidget,
    );
    await app.tap(find.text('Move the event'));
    await app.waitFor(find.text('Saved, only for this period'));
    expect(
      payloadOf(app),
      _deviation(ids, gift, MoveDate(LocalDate(2027, 1, 20))),
    );

    // It is not in this period any more, but the plan still leads to it.
    await app.waitFor(find.text('Not subtracted in this period'));
    expect(find.text('Yearly events'), findsNothing);
    expect(find.text('moved to Jan 20, 2027'), findsOneWidget);
    await app.tap(find.byTooltip('Back'));
    await app.tap(find.text('Plan'));
    await app.waitFor(find.textContaining('moved to Jan 20, 2027'));
    await app.tap(find.text('Birthday gift'));
    await app.tap(find.text('Only this time'));
    await app.waitFor(find.text('Moved from Jan 9, 2027 to Jan 20, 2027'));
    await app.tap(find.text('Move it back to Jan 9, 2027'));
    await app.waitFor(find.text('Saved, only for this period'));
    expect(payloadOf(app), _deviation(ids, gift, MoveDate(giftDay)));

    // The form is closed too, and nothing is said about a move.
    await app.waitFor(find.text('Yearly events'));
    await app.settle();
    expect(find.textContaining('moved to'), findsNothing);
  });

  testApp('S-11 the form stays until the answer when the event is gone first', (
    tester,
    app,
  ) async {
    final ids = await openOneOffs(app);
    await openGift(app);
    await app.tap(find.text('Skip'));
    // The feed is read before the changes are.
    app.server.beforeAnswer = (request) async {
      if (request != 'POST /v1/commands') return;

      app.server.deviations.clear();
      final usual = app.server.editFeed!;
      app.server
        ..editFeed = ((feed) {
          final view = usual(feed);
          final CanSpendView(:untilPayout, :terms, :nextExpectedPayout) =
              view.canSpend;

          return FeedView(
            rev: view.rev,
            computedFor: view.computedFor,
            current: view.current,
            canSpend: CanSpendView(
              untilPayout: untilPayout,
              terms: [
                for (final term in terms)
                  if (term.kind != CanSpendTermKind.events) term,
              ],
              nextExpectedPayout: nextExpectedPayout,
            ),
            payouts: view.payouts,
            savings: view.savings,
          );
        })
        ..change();
    };
    await app.tap(find.text('Skip it this time'));
    await app.waitFor(find.text('Saved, only for this period'));

    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.gift, giftDay), const Skip()),
    );
  });

  testApp('an event that was moved within the period is shown by its new day', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server.setDeviation(
        ids.period,
        ItemRef(ids.gift, giftDay),
        MoveDate(LocalDate(2027, 1, 12)),
      ),
    );
    await openBreakdown(app);
    await app.waitFor(find.text('Jan 12, 2027'));
    expect(find.text('Jan 9, 2027'), findsNothing);
  });

  testApp('S-11 a payment has another amount once', (tester, app) async {
    final ids = await openOneOffs(app);
    await openBreakdown(app);
    await app.tap(find.text('Gym'));
    await app.tap(find.text('Another amount'));
    await app.waitFor(
      find.text('The next payments stay as they are in the plan.'),
    );
    // It is skipped with its mark.
    expect(find.text('Skip'), findsNothing);
    await type(app, {'Amount': '55.5'});
    await app.submit();
    await app.waitFor(find.text('Saved, only for this period'));

    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.gym, gymDay), SetAmount(euros(55.5))),
    );
    expect(find.text('55.50'), findsOneWidget);
  });

  testApp('S-11 the everyday spending and the line have another amount until '
      'the payout', (tester, app) async {
    final ids = await openOneOffs(app);
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('The plan does not change'));
    expect(
      find.text('From Jan 15, 2027 it is as in the plan: 900.00.'),
      findsOneWidget,
    );
    await type(app, {'Amount': '800'});
    await app.submit();
    await app.waitFor(find.textContaining('in this period 800.00'));
    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.everyday), SetAmount(euros(800))),
    );
    // 850 are spent.
    expect(find.text('It is 50.00 more than planned.'), findsOneWidget);

    await app.tap(find.text(_line));
    await app.tap(find.text('Only for this period'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Skip'));
    await app.waitFor(find.text('Skip it this time'));
    await app.submit();
    await app.waitFor(find.textContaining('skipped in this period'));
    expect(payloadOf(app), _deviation(ids, ItemRef(ids.line), const Skip()));
  });

  testApp('a change of the plan from the payout on is what comes back', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server.addPlanVersion(
        EverydaySpending(euros(950)),
        from: '2027-01-15',
        itemId: ids.everyday,
      ),
    );
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(
      find.text('From Jan 15, 2027 it is as in the plan: 950.00.'),
    );
    expect(find.text('900.00 in the plan'), findsOneWidget);
  });

  testApp('S-11 a change of a closed period is not one of this period', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server.setDeviation(
        app.server.addClosedPeriod('2026-11-15', '2026-12-15'),
        ItemRef(ids.everyday),
        SetAmount(euros(500)),
      ),
    );
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('900.00 in the plan'));

    expect(find.textContaining('Now 500.00'), findsNothing);
    expect(find.text('Back to the plan: 900.00'), findsNothing);
  });

  testApp('while the payout is late the change lasts until it comes', (
    tester,
    app,
  ) async {
    await openOneOffs(app, isDelayed: true);
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('Only until the next payout comes'));
    expect(
      find.text('After the next payout it is as in the plan: 900.00.'),
      findsOneWidget,
    );
  });

  testApp('the initial period has no line and no contributions to change', (
    tester,
    app,
  ) async {
    await openOneOffs(app, isInitial: true);
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(find.text(_line));
    await app.waitFor(find.text('Change of the plan'));
    await app.settle();
    expect(find.text('What to change?'), findsNothing);
    expect(find.text('Only for this period'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Savings').hitTestable());
    await app.tap(find.text('Savings'));
    await app.waitFor(find.text('Laptop').hitTestable());
    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text('Record the transfer'));
    await app.tap(find.text('Edit'));
    await app.waitFor(find.text('Edit the savings pot'));
    expect(find.text('What to change?'), findsNothing);
    expect(find.text('Only for this period'), findsNothing);
  });

  testApp('after a lost answer the same change is sent again', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.tap(find.text('Skip'));
    await app.waitFor(find.text('Skip this contribution'));
    loseAnswer(app);
    await app.tap(find.text('Skip this contribution'));
    await app.waitFor(find.textContaining('may have been saved already'));
    expect(find.text('Try again'), findsOneWidget);
    expect(app.server.applied, hasLength(1));

    // The form of the plan would send something else.
    await tester.ensureVisible(find.text('In the plan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In the plan'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);

    // Nobody leaves it without knowing.
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Leave the form?'));
    await app.tap(find.text('Stay'));
    await app.waitFor(find.text('Try again'));

    // The rows come before the answer does: the change is there.
    app.clock.advance(const Duration(minutes: 7));
    app.server
      ..losesSync = false
      ..change();
    await app.goOnline();
    await app.waitFor(find.text('It is skipped in this period'));
    expect(find.textContaining('may have been saved already'), findsNothing);
    expect(find.text('Try again'), findsNothing);
    expect(app.server.applied, hasLength(1));
    expect(app.server.deviations, hasLength(1));

    // It is known now: the form can be used again, and left.
    await app.tap(find.text('Another amount'));
    await type(app, {'Amount': '60'});
    expect(app.canSubmit, isTrue);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Record the transfer'));
  });

  testApp('a change that has not reached the server is sent again as it was', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.tap(find.text('Skip'));
    await app.waitFor(find.text('Skip this contribution'));
    final ids = <String>[];
    app.server.onCommand = ids.add;
    var isLost = false;
    app.server.before = (request) async {
      if (isLost || request != 'POST /v1/commands') return;

      isLost = true;
      throw http.ClientException('Connection reset');
    };
    await app.tap(find.text('Skip this contribution'));
    await app.waitFor(find.textContaining('may have been saved already'));
    app.clock.advance(const Duration(minutes: 7));
    app.server.change();
    await app.goOnline();
    await app.settle();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Saved, only for this period'));

    expect(ids, hasLength(1));
    expect(app.server.deviations, hasLength(1));
  });

  final moved = LocalDate(2027, 1, 12);

  for (final (name, button, before, fill, change) in [
    (
      'back to the plan',
      'Back to the plan: 150.00',
      SetAmount(euros(200)),
      (AppHarness app) async {
        await app.tap(find.text('Another amount'));
        await type(app, {'Amount': '70'});
      },
      SetAmount(euros(150)),
    ),
    (
      'back to its day',
      'Move it back to Jan 9, 2027',
      MoveDate(moved),
      (AppHarness app) => app.tap(find.text('Skip')),
      MoveDate(giftDay),
    ),
  ]) {
    testApp('after a lost answer "$name" is what is sent again', (
      tester,
      app,
    ) async {
      final ids = await openOneOffs(
        app,
        before: (ids) => app.server.setDeviation(
          ids.period,
          ItemRef(ids.gift, giftDay),
          before,
        ),
      );
      await openGift(app);
      await fill(app);
      var isLost = false;
      app.server.before = (request) async {
        if (isLost || request != 'POST /v1/commands') return;

        isLost = true;
        throw http.ClientException('Connection reset');
      };
      await app.tap(find.text(button));
      await app.waitFor(find.textContaining('may have been saved already'));
      expect(find.text('It sends “$button” again.'), findsOneWidget);

      app.clock.advance(const Duration(minutes: 7));
      app.server.change();
      await app.goOnline();
      await app.settle();
      await app.tap(find.text('Try again'));
      await app.waitFor(find.text('Saved, only for this period'));
      expect(app.server.applied, hasLength(1));
      expect(
        payloadOf(app),
        _deviation(ids, ItemRef(ids.gift, giftDay), change),
      );
    });
  }

  testApp('S-11 a skipped event that comes back on the same day is not there '
      'before it is sent', (tester, app) async {
    final ids = await openOneOffs(
      app,
      before: (ids) => app.server.setDeviation(
        ids.period,
        ItemRef(ids.gift, giftDay),
        const Skip(),
      ),
    );
    await openGift(app);
    await _pickDay(app, '9');
    var isLost = false;
    app.server.before = (request) async {
      if (isLost || request != 'POST /v1/commands') return;

      isLost = true;
      throw http.ClientException('Connection reset');
    };
    await app.tap(find.text('Move the event'));
    await app.waitFor(find.textContaining('may have been saved already'));
    expect(app.server.applied, isEmpty);

    app.clock.advance(const Duration(minutes: 7));
    app.server.change();
    await app.goOnline();
    await app.settle();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Saved, only for this period'));
    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.gift, giftDay), MoveDate(giftDay)),
    );
  });

  testApp('without a connection the change is not sent, and says so', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openGift(app);
    await app.tap(find.text('Skip'));
    await app.goOffline();
    await app.tap(find.text('Skip it this time'));
    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.applied, isEmpty);
  });

  testApp('a period that another device has opened meanwhile does not get the '
      'change', (tester, app) async {
    await openOneOffs(app);
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('The plan does not change'));
    await type(app, {'Amount': '800'});
    app.server
      ..periods.last['end_date'] = '2026-12-24'
      ..addOpenPeriod('2026-12-24')
      ..change();
    await app.waitFor(find.text('It cannot be changed in this period now'));
    expect(find.byType(FilledButton), findsNothing);
    expect(app.server.applied, isEmpty);
  });

  testApp('what another device has settled first is said', (tester, app) async {
    await openOneOffs(app);
    await openGift(app);
    await app.tap(find.text('Skip'));
    app.server.commandRefusal = ('invalidPayload', {'field': 'payload.item'});
    await app.tap(find.text('Skip it this time'));
    await app.waitFor(find.text('It cannot be changed in this period now'));
    expect(app.canSubmit, isFalse);
  });

  testApp('an event that was carried over cannot be moved', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server.addMark(
        ItemRef(ids.gift, giftDay),
        'carried',
        carriedTo: ids.period,
      ),
    );
    await openGift(app);
    expect(find.text('Move'), findsNothing);
    expect(find.text('Skip'), findsOneWidget);
    expect(find.text('Another amount'), findsOneWidget);
  });

  testApp('an event of a closed period that was moved here cannot go back', (
    tester,
    app,
  ) async {
    final planned = LocalDate(2026, 12, 2);
    await openOneOffs(
      app,
      gift: planned,
      before: (ids) => app.server.setDeviation(
        app.server.addClosedPeriod('2026-11-15', '2026-12-15'),
        ItemRef(ids.gift, planned),
        MoveDate(LocalDate(2026, 12, 20)),
      ),
    );
    await openBreakdown(app);
    await app.waitFor(find.text('Dec 20'));
    await app.tap(find.text('Birthday gift'));
    await app.waitFor(find.text('Moved from Dec 2 to Dec 20'));

    expect(find.textContaining('Move it back'), findsNothing);
  });

  testApp('S-11 an event that was moved twice has the day of the last period', (
    tester,
    app,
  ) async {
    final planned = LocalDate(2026, 12, 2);
    await openOneOffs(
      app,
      gift: planned,
      before: (ids) {
        // The rows come in any order.
        app.server
          ..setDeviation(
            ids.period,
            ItemRef(ids.gift, planned),
            MoveDate(LocalDate(2026, 12, 28)),
          )
          ..setDeviation(
            app.server.addClosedPeriod('2026-11-15', '2026-12-15'),
            ItemRef(ids.gift, planned),
            MoveDate(LocalDate(2026, 12, 20)),
          );
        // The open one stays the last.
        app.server.periods.sort(
          (a, b) => '${a['start_date']}'.compareTo('${b['start_date']}'),
        );
      },
    );
    await openGift(app);
    expect(find.text('Moved from Dec 2 to Dec 28'), findsOneWidget);
  });

  testApp('S-11 the days of the period begin with the payday when the payout '
      'came later', (tester, app) async {
    final planned = LocalDate(2026, 12, 15);
    final ids = await openOneOffs(
      app,
      gift: planned,
      before: (ids) {
        app.server.periods.last
          ..['start_date'] = '2026-12-17'
          ..['payout_id'] = app.server.addPayout(
            '2026-12-15',
            280000,
            actual: '2026-12-17',
          );
        app.server.setDeviation(
          ids.period,
          ItemRef(ids.gift, planned),
          MoveDate(LocalDate(2026, 12, 28)),
        );
      },
    );
    await openGift(app);
    expect(
      tester.widget<DateField>(find.byType(DateField)).first,
      LocalDate(2026, 12, 15),
    );
    await app.tap(find.text('Move it back to Dec 15'));
    await app.waitFor(find.text('Saved, only for this period'));
    expect(
      payloadOf(app),
      _deviation(ids, ItemRef(ids.gift, planned), MoveDate(planned)),
    );
  });

  testApp('S-11 the days of the period begin with an early payout', (
    tester,
    app,
  ) async {
    await openOneOffs(
      app,
      before: (ids) => app.server.periods.last
        ..['start_date'] = '2026-12-13'
        ..['payout_id'] = app.server.addPayout(
          '2026-12-15',
          280000,
          actual: '2026-12-13',
        ),
    );
    await openGift(app);
    expect(
      tester.widget<DateField>(find.byType(DateField)).first,
      LocalDate(2026, 12, 13),
    );
  });

  testApp('S-11 an event goes far ahead: only that it is later', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openGift(app);
    await _pickDay(app, '20', months: 23);
    expect(find.text('It moves to a later period'), findsOneWidget);
    expect(find.textContaining('It moves to the period from'), findsNothing);
  });

  for (final mark in ['paid', 'skipped', 'outside']) {
    testApp('S-11 an event with the mark "$mark" is not changed for this '
        'period', (tester, app) async {
      await openOneOffs(
        app,
        before: (ids) => app.server.addMark(ItemRef(ids.gift, giftDay), mark),
      );
      await app.tap(find.byIcon(Icons.article_outlined));
      await app.tap(find.text('Birthday gift'));
      await app.waitFor(find.text('Change of the plan'));
      expect(find.text('What to change?'), findsNothing);
    });
  }

  testApp('S-11 a reason that the server refuses is said at the reason', (
    tester,
    app,
  ) async {
    await openOneOffs(app);
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.tap(find.text('Skip'));
    await type(app, {'Reason, if you like': 'A car repair'});
    app.server.commandRefusal = ('invalidPayload', {'field': 'payload.reason'});
    await app.tap(find.text('Skip this contribution'));
    await app.waitFor(find.text('A reason has at most 1,000 characters.'));
    expect(find.text('It cannot be changed in this period now'), findsNothing);
  });

  testApp('S-11 when the payout is not enough already, every bit more is too '
      'much', (tester, app) async {
    await openOneOffs(app, free: -30);
    await openPotItem(app, 'Laptop');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('Another amount'));
    await type(app, {'Amount': '120'});
    expect(find.text('20.00 more than is left of the payout'), findsOneWidget);
  });

  testApp('S-11 an amount that was not touched follows another device', (
    tester,
    app,
  ) async {
    final ids = await openOneOffs(app);
    await openPlanItem(app, 'Everyday spending');
    await app.tap(find.text('Only for this period'));
    await app.waitFor(find.text('The plan does not change'));
    await type(app, {'Reason, if you like': 'Guests'});
    String shown() =>
        tester.widget<TextField>(app.field('Amount')).controller!.text;
    void change(num amount) => app.server
      ..setDeviation(
        ids.period,
        ItemRef(ids.everyday),
        SetAmount(euros(amount)),
      )
      ..change();

    change(700);
    await app.waitFor(find.text('Now 700.00, in the plan 900.00'));
    expect(shown(), '700.00');
    expect(app.canSubmit, isFalse);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    // What was typed stays.
    await type(app, {'Amount': '800'});
    change(600);
    await app.waitFor(find.text('Now 600.00, in the plan 900.00'));
    expect(shown(), '800');
    expect(app.canSubmit, isTrue);
    // And the field keeps the keyboard.
    final field = tester.state(app.field('Amount'));
    await type(app, {'Amount': '810'});
    expect(shown(), '810');
    expect(tester.state(app.field('Amount')), same(field));
    expect(find.text('Guests'), findsOneWidget);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('$language: a large font breaks no word', (tester, app) async {
      final texts = lookupAppLocalizations(Locale(language));
      await openOneOffs(
        app,
        locale: Locale(language),
        size: const Size(320, 690),
        textScale: 2,
        free: 0,
        laptopDeposited: 130,
        before: (ids) => app.server.setDeviation(
          ids.period,
          ItemRef(ids.laptop),
          SetAmount(euros(175)),
          reason: 'Bonus',
        ),
      );
      await app.tap(find.text(texts.savings));
      await app.tap(find.text('Laptop'));
      await app.tap(find.text(texts.potEdit));
      await app.tap(find.text(texts.oneOffPeriodOnly));
      await app.waitFor(find.byType(TextField));
      await loadNunito(tester);
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);
    });
  }
}

const _line = 'For people and the unexpected';
