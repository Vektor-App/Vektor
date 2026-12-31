import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/ui/history/history_road.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import 'plan_support.dart';

/// The payouts are on the 15th, this period is from November 15 on.
void main() {
  late String everyday;

  /// 900, in the last period changed to 850 and back to 900, now to 870.
  void change(AppHarness app) {
    final server = app.server..addClosedPeriod('2026-10-15', '2026-11-15');
    everyday = server.addPlanVersion(
      EverydaySpending(euros(900)),
      from: '2026-10-01',
      at: '2026-10-01T09:00:00.000Z',
    );
    server
      ..addPlanVersion(
        EverydaySpending(euros(850)),
        from: '2026-11-15',
        itemId: everyday,
        reason: 'Trying to spend less',
        was: EverydaySpending(euros(900)),
        at: '2026-10-18T09:00:00.000Z',
      )
      ..addPlanVersion(
        EverydaySpending(euros(900)),
        from: '2026-11-15',
        itemId: everyday,
        kind: 'undo',
        was: EverydaySpending(euros(850)),
        at: '2026-10-20T09:00:00.000Z',
      )
      ..addPlanVersion(
        EverydaySpending(euros(870)),
        from: '2027-01-15',
        itemId: everyday,
        reason: 'Cooking at home more often',
        was: EverydaySpending(euros(900)),
        at: '2026-12-23T09:00:00.000Z',
      );
  }

  Future<void> openHistory(
    AppHarness app, {
    String title = 'Plan history',
  }) async {
    await app.tap(find.text(title));
    await app.waitFor(find.byIcon(Icons.chevron_left_rounded));
    await app.waitUntil(() => find.text(title).evaluate().length == 1);
    // The screen opens before its data is read.
    await app.waitFor(find.byType(HistoryRoad));
  }

  /// `was → became` has an icon in the middle.
  Finder became(String was, String became) =>
      find.text('$was \uFFFC $became', findRichText: true);

  Finder undoOf(String name) => find.byWidgetPredicate(
    (widget) => widget is Text && widget.semanticsLabel == 'Undo: $name',
  );

  testApp('S-11 the history has the date, the reason, was and became', (
    tester,
    app,
  ) async {
    await openPlan(app, plan: (_) => change(app));
    expect(find.text('Last change on Dec 24'), findsOneWidget);
    await openHistory(app);

    expect(find.text('Dec 23, from Jan 15, 2027'), findsOneWidget);
    expect(became('900.00', '870.00'), findsOneWidget);
    expect(find.text('“Cooking at home more often”'), findsOneWidget);
    expect(find.text('Everyday spending, undone'), findsOneWidget);
    expect(find.text('Oct 20'), findsOneWidget);
    expect(became('850.00', '900.00'), findsOneWidget);
    expect(find.text('Oct 18, from Nov 15'), findsOneWidget);
    expect(find.text('“Trying to spend less”'), findsOneWidget);
    expect(find.text('Everyday spending added'), findsOneWidget);
    expect(find.text('Expected income added'), findsOneWidget);
    // The last change first.
    expect(
      tester.getTopLeft(find.text('Dec 23, from Jan 15, 2027')).dy,
      lessThan(tester.getTopLeft(find.text('Oct 20')).dy),
    );
  });

  testApp('S-11b the last change is undone and stays in the history', (
    tester,
    app,
  ) async {
    await openPlan(app, plan: (_) => change(app));
    await openHistory(app);
    // Only the last version of each item, and not one of a closed period.
    expect(find.text('Undo'), findsNWidgets(3));
    final id = app.server.planVersions.last['id'];
    await app.tap(undoOf('Everyday spending'));
    await app.waitFor(find.text('Undo the change?'));
    expect(app.server.applied, isEmpty);
    expect(became('870.00', '900.00'), findsOneWidget);
    await app.submit();

    await app.waitUntil(
      () => find.text('Everyday spending, undone').evaluate().length == 2,
    );
    await tester.pumpAndSettle();
    expect(payloadOf(app), {'itemId': everyday, 'versionId': id});
    // The one before it is of a closed period.
    expect(find.text('Undo'), findsNWidgets(2));
  });

  testApp('S-11b a fixed last change says why it cannot be undone', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) {
        change(app);
        app.server.addClosedPeriod('2026-11-15', '2026-12-25');
      },
    );
    await openHistory(app);

    await app.waitFor(
      find.text('Undo is available until the next period begins.'),
    );
    expect(find.text('Undo'), findsNothing);
  });

  testApp('S-11b after an app update there is no undo until it is loaded', (
    tester,
    app,
  ) async {
    await openPlan(app, plan: (_) => change(app));
    await app.goOffline();
    final db = app.session.db;
    await app.act(() async {
      await db
          .update(db.syncState)
          .write(const SyncStateCompanion(rev: Value(0)));
      await db.load();
    });
    await openHistory(app);

    // The closed periods are not here yet.
    expect(find.text('“Cooking at home more often”'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(find.textContaining('Undo is available until'), findsNothing);

    await app.goOnline();
    await app.waitUntil(() => find.text('Undo').evaluate().length == 3);
  });

  Future<void> openUndo(AppHarness app, String name) async {
    await openHistory(app);
    await app.waitFor(undoOf(name));
    await app.tap(undoOf(name));
    await app.waitFor(find.text('Undo the change?'));
  }

  for (final name in ['Payout day', 'Expected income']) {
    testApp('S-11b without what was added there is no forecast: $name', (
      tester,
      app,
    ) async {
      await openPlan(app);
      await openUndo(app, name);

      expect(
        find.text('Without it the payouts and the forecast are not counted'),
        findsOneWidget,
      );
      expect(
        find.text('You can set it again in the Plan section.'),
        findsOneWidget,
      );
    });
  }

  testApp('S-11b what was added goes from its day on', (tester, app) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(EverydaySpending(euros(900))),
    );
    await openUndo(app, 'Everyday spending');

    expect(
      find.text('Added from Dec 1 on. Undo takes it out of the plan.'),
      findsOneWidget,
    );
    expect(find.textContaining('are not counted'), findsNothing);
  });

  testApp('S-11b a change from before the first day leaves what was added', (
    tester,
    app,
  ) async {
    ExpectedIncome income(num usual) => ExpectedIncome(
      usual: IncomeAmount(euros(usual)),
      cautious: IncomeAmount(euros(2400)),
    );
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        income(3000),
        itemId: app.server.planVersions.last['item_id']! as String,
        from: '2026-11-15',
        reason: 'It was so before too',
      ),
    );
    await openUndo(app, 'Expected income');

    expect(
      find.text('From Nov 15\nAfter the undo it is in the plan from Dec 1 on.'),
      findsOneWidget,
    );
    expect(find.textContaining('out of the plan'), findsNothing);
    expect(find.textContaining('are not counted'), findsNothing);
  });

  testApp('S-11b the reserve goes to the account of the payouts', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        ReserveAccount(app.server.addAccount('Cash')),
      ),
    );
    await openUndo(app, 'Contingency reserve');

    expect(
      find.text('The reserve stays: it will be on the payout account Card.'),
      findsOneWidget,
    );
    expect(find.textContaining('out of the plan'), findsNothing);
  });

  testApp('S-11b another device was faster', (tester, app) async {
    await openPlan(app, plan: (_) => change(app));
    await openHistory(app);
    await app.tap(find.text('Undo').first);
    await app.waitFor(find.text('Undo the change?'));
    app.server.commandRefusal = ('undoUnavailable', const {});
    await app.submit();

    await app.waitFor(find.text('This change cannot be undone any more'));
    expect(app.canSubmit, isFalse);
  });

  testApp('an undo whose answer is lost is not said to have failed', (
    tester,
    app,
  ) async {
    await openPlan(app, plan: (_) => change(app));
    await openHistory(app);
    await app.tap(undoOf('Everyday spending'));
    await app.waitFor(find.text('Undo the change?'));
    loseAnswer(app);
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));

    app.server.losesSync = false;
    await app.goOnline();
    await app.waitFor(find.text('The change is undone'));
    expect(find.text('Server unavailable'), findsNothing);
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Everyday spending, undone'), findsNWidgets(2));
    expect(app.server.applied, hasLength(1));
  });

  testApp('every kind of item, a deletion too', (tester, app) async {
    await openPlan(
      app,
      plan: (card) {
        final cash = app.server.addAccount('Cash');
        final gym = MandatoryPayment(
          name: 'Gym',
          amount: euros(40),
          frequency: const EveryPeriod(10),
          accountId: card,
        );
        final gymId = app.server.addPlanVersion(gym);
        final reserve = app.server.addPlanVersion(ReserveAccount(card));
        final event = YearlyEvent(
          name: 'Gift',
          amount: euros(150),
          date: LocalDate(2027, 3, 9),
          repeats: true,
        );
        final gift = app.server.addPlanVersion(event);
        app.server
          ..addPlanVersion(PeopleLine(euros(300)))
          ..addPlanVersion(
            YearlyEvent(
              name: 'Gift',
              amount: euros(150),
              date: LocalDate(2027, 3, 10),
              repeats: true,
            ),
            itemId: gift,
            was: event,
            reason: 'Another day',
          )
          ..addPlanVersion(
            ReserveAccount(cash),
            itemId: reserve,
            was: ReserveAccount(card),
            reason: 'Closer',
          )
          ..addPlanVersion(
            null,
            itemId: gymId,
            was: gym,
            reason: 'I run outside now',
          );
      },
    );
    await openHistory(app);

    expect(find.text('Gym deleted'), findsOneWidget);
    expect(find.text('40.00, every period, on the 10th, Card'), findsWidgets);
    expect(find.text('Contingency reserve'), findsOneWidget);
    expect(became('Card', 'Cash'), findsOneWidget);
    // Only what is different.
    expect(
      became('Mar 9, 2027, every year', 'Mar 10, 2027, every year'),
      findsOneWidget,
    );
    expect(find.text('For people and the unexpected added'), findsOneWidget);
    expect(find.text('300.00'), findsOneWidget);
    expect(find.text('Payout day added'), findsOneWidget);
  });

  testApp('a screen reader gets one change as a whole', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await openPlan(app, plan: (_) => change(app));
    await openHistory(app);

    expect(
      find.semantics.byLabel(
        'Everyday spending\n'
        'Dec 23, from Jan 15, 2027\n'
        'was 900.00, now 870.00\n'
        '“Cooking at home more often”',
      ),
      findsOne,
    );
    semantics.dispose();
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('no word is broken in the history: $language, 320, x2', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openPlan(
        app,
        locale: Locale(language),
        size: const Size(320, 568),
        textScale: 2,
        plan: (_) => change(app),
      );
      final texts = lookupAppLocalizations(Locale(language));
      await openHistory(app, title: texts.planHistory);
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);

      await app.tap(find.text(texts.undo).first);
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
}
