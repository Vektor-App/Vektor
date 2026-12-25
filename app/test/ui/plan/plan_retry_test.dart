import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../savings/savings_support.dart';
import 'plan_support.dart';

/// Opens the form of a change of something in the plan and fills it in, without
/// the reason.
typedef _Change = Future<void> Function(AppHarness app);

final _changes = <String, _Change>{
  'payout day': (app) async {
    await openPlan(app);
    await app.tap(find.text('Payout day'));
    await app.waitFor(find.text('Nothing has changed yet.'));
    await choose(app, 'Payout day', 'the 20th');
  },
  'income': (app) async {
    await openPlan(app);
    await app.tap(find.text('Expected income'));
    await type(app, {'Usual income': '2500'});
  },
  'payment': (app) async {
    await _openPayment(app);
    await type(app, {'Amount': '30'});
  },
  'event': (app) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(
        YearlyEvent(
          name: 'Gift',
          date: LocalDate(2027, 3, 9),
          amount: euros(150),
          repeats: true,
        ),
      ),
    );
    await app.tap(find.text('Gift'));
    await type(app, {'Expected amount': '200'});
  },
  'everyday spending': (app) async {
    await openPlan(
      app,
      plan: (_) => app.server.addPlanVersion(EverydaySpending(euros(900))),
    );
    await app.tap(find.text('Everyday spending'));
    await type(app, {'For each period': '870'});
  },
  'line': (app) async {
    await openPlan(
      app,
      plan: (card) => app.server
        ..addPlanVersion(ReserveAccount(card))
        ..addPlanVersion(PeopleLine(euros(100))),
    );
    await app.tap(find.text('For people and the unexpected'));
    await type(app, {'For each period': '120'});
  },
  'account of the reserve': (app) async {
    await openPlan(
      app,
      plan: (card) {
        app.server
          ..addAccount('Cash')
          ..addPlanVersion(ReserveAccount(card))
          ..addPlanVersion(PeopleLine(euros(100)));
      },
      edit: (feed) => withPlan(
        withForecast(feed),
        reserve: ReserveView(
          accountId: app.server.accounts.keys.first,
          amount: euros(50),
          lineLeft: euros(0),
        ),
      ),
    );
    await app.tap(find.text('Contingency reserve'));
    await app.waitFor(find.text('In the reserve'));
    await app.settle();
    await app.tap(find.text('Change the account'));
    await app.waitFor(find.text('Keep the reserve on'));
    await app.tap(choiceOf('Keep the reserve on'));
    await app.tester.pumpAndSettle();
    await app.tap(find.text('Cash'));
    await app.tester.pumpAndSettle();
  },
  'goal': (app) async {
    await _openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Edit'));
    await app.tap(find.text('From the next payout'));
    await type(app, {'How much you need': '950'});
  },
  'cushion': (app) async {
    await _openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Edit'));
    await app.tap(find.text('From the next payout'));
    await type(app, {'Size': '3500'});
  },
  'priorities': (app) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) =>
        withSavings(withForecast(feed), viewsOf(ids));
    app.server.addPlanVersion(
      Priorities([
        PriorityRef.payments,
        PriorityRef.everyday,
        PriorityRef.events,
        PriorityRef.line,
        PriorityRef.cushion,
        PriorityRef.goal(ids.trip),
        PriorityRef.goal(ids.laptop),
      ]),
    );
    await openSavings(app, size: const Size(390, 1200));
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(find.text('Order of priorities'));
    await app.waitFor(find.byIcon(Icons.drag_indicator_rounded));
    await app.tap(find.byTooltip('Move Laptop up'));
  },
  'deletion': (app) async {
    await _openPayment(app);
    await app.tap(find.text('Delete from the plan'));
    await app.waitFor(find.text('Delete from the plan?'));
  },
};

Future<void> _openPayment(AppHarness app) async {
  await openPlan(
    app,
    plan: (card) => app.server.addPlanVersion(
      MandatoryPayment(
        name: 'Internet',
        amount: euros(24),
        accountId: card,
        frequency: const EveryPeriod(5),
      ),
    ),
  );
  await app.tap(find.text('Internet'));
  await app.waitFor(find.text('Delete from the plan'));
}

Future<void> _openSavings(AppHarness app) async {
  final ids = addSavings(app);
  app.server.editFeed = (feed) => withSavings(withForecast(feed), viewsOf(ids));
  await openSavings(app);
}

void main() {
  const maybeSaved =
      'The change may have been saved already. Try again to find out.';

  testApp('after a lost answer the form of the plan does not turn into the one '
      'of this period', (tester, app) async {
    await _changes['goal']!(app);
    await tester.pumpAndSettle();
    await type(app, {'Reason': 'First'});
    loseAnswer(app);
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));

    final once = find.text('Only for this period');
    await tester.ensureVisible(once);
    await tester.pumpAndSettle();
    await tester.tap(once, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(app.field('How much you need'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text(maybeSaved), findsOneWidget);
  });

  for (final MapEntry(key: name, value: open) in _changes.entries) {
    Future<void> lose(AppHarness app) async {
      await open(app);
      await app.tester.pumpAndSettle();
      await type(app, {'Reason': 'First'});
      loseAnswer(app);
      await app.submit();
      await app.waitFor(find.text('Server unavailable'));
    }

    testApp('a change whose answer is lost is sent again as it was: $name', (
      tester,
      app,
    ) async {
      await lose(app);

      await tester.ensureVisible(app.field('Reason'));
      await tester.pumpAndSettle();
      await tester.tap(app.field('Reason'), warnIfMissed: false);
      await tester.pump();
      if (tester.testTextInput.hasAnyClients) {
        tester.testTextInput.enterText('Second');
        await tester.pump();
      }
      expect(find.text('First'), findsOneWidget);

      // The sync brings the change: there is nothing to change any more, or the
      // screen says that it is done.
      app.clock.advance(const Duration(days: 1));
      app.server.losesSync = false;
      await app.goOnline();
      await app.settle();
      if (app.field('Reason').evaluate().isNotEmpty) await app.submit();
      await app.waitUntil(() => app.field('Reason').evaluate().isEmpty);

      expect(app.server.applied, hasLength(1));
      expect(payloadOf(app)['reason'], 'First');
    });

    testApp('leaving a change that may be saved asks first: $name', (
      tester,
      app,
    ) async {
      await lose(app);
      expect(find.text(maybeSaved), findsOneWidget);

      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('The change may have been saved already'));
      expect(
        find.text('Check the list when there is a connection.'),
        findsOneWidget,
      );
      await app.tap(find.text('Leave'));
      await tester.pumpAndSettle();
      expect(find.text(maybeSaved), findsNothing);
    });
  }
}
