import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import '../plan/plan_support.dart';

/// The events, the line and the reserve in "can spend" and in a payout.
void main() {
  Future<void> openFeed(
    AppHarness app, {
    List<Warning> warnings = const [],
  }) async {
    await openPlan(
      app,
      plan: (card) {
        final gift = app.server.addPlanVersion(
          YearlyEvent(
            name: 'Gift',
            amount: euros(150),
            date: LocalDate(2027, 1, 9),
            repeats: true,
          ),
        );
        final trip = app.server.addPlanVersion(
          YearlyEvent(
            name: 'Trip',
            amount: euros(800),
            month: LocalDate(2027, 2, 1),
            repeats: false,
          ),
        );
        final line = app.server.addPlanVersion(PeopleLine(euros(300)));
        final cushion = app.server.addPlanVersion(
          Cushion(accountId: card, size: euros(3000), contribution: euros(110)),
        );
        app.server.editFeed = (feed) => withPlan(
          withForecast(feed),
          warnings: warnings,
          reserve: ReserveView(
            accountId: card,
            amount: euros(180),
            line: euros(300),
            lineLeft: euros(180),
          ),
          terms: [
            CanSpendTerm(
              kind: CanSpendTermKind.reserve,
              amount: euros(-180),
              items: [CanSpendItem(id: card, amount: euros(-180))],
            ),
            CanSpendTerm(
              kind: CanSpendTermKind.contributions,
              amount: euros(-70),
              items: [CanSpendItem(id: cushion, amount: euros(-70))],
            ),
            CanSpendTerm(
              kind: CanSpendTermKind.events,
              amount: euros(-30),
              items: [
                CanSpendItem(
                  id: gift,
                  amount: euros(-30),
                  occurrence: LocalDate(2027, 1, 9),
                  planned: euros(150),
                  spent: euros(120),
                ),
              ],
            ),
            CanSpendTerm(
              kind: CanSpendTermKind.line,
              amount: euros(-175),
              items: [
                CanSpendItem(
                  id: line,
                  amount: euros(-175),
                  planned: euros(300),
                  spent: euros(125),
                ),
              ],
            ),
          ],
          deductions: [
            PayoutDeduction(
              kind: PayoutDeductionKind.events,
              amount: euros(-800),
              items: [
                CanSpendItem(
                  id: trip,
                  amount: euros(-800),
                  occurrence: LocalDate(2027, 2, 1),
                ),
              ],
            ),
            PayoutDeduction(
              kind: PayoutDeductionKind.line,
              amount: euros(-300),
              items: [CanSpendItem(id: line, amount: euros(-300))],
            ),
            PayoutDeduction(
              kind: PayoutDeductionKind.contributions,
              amount: euros(-110),
              items: [CanSpendItem(id: cushion, amount: euros(-110))],
            ),
          ],
        );
      },
    );
    await app.tap(find.text('Feed'));
    await app.waitFor(find.text('The road ahead'));
  }

  testApp('S-9 "can spend" shows what is kept for what', (tester, app) async {
    await openFeed(app);
    await app.tap(find.text('What it is made of').first);
    await app.waitFor(find.text('Yearly events'));

    expect(find.text('Contingency reserve'), findsOneWidget);
    expect(find.text('On Card'), findsOneWidget);
    expect(find.text('Contributions not set aside'), findsOneWidget);
    expect(find.text('-70.00'), findsOneWidget);
    expect(find.text('Gift'), findsOneWidget);
    expect(find.text('Jan 9, 2027, spent 120.00 of 150.00'), findsOneWidget);
    expect(find.text('30.00'), findsOneWidget);
    expect(find.text('For people and the unexpected'), findsOneWidget);
    expect(find.text('300.00 for the period, spent 125.00'), findsOneWidget);

    await app.tap(find.text('On Card'));
    await app.waitFor(find.text('In the reserve'));
  });

  testApp('S-8 a payout shows its events and the line', (tester, app) async {
    await openFeed(app);
    await app.tap(find.text('What it is made of').last);
    await app.waitFor(find.text('Free after'));

    expect(find.text('Yearly events'), findsOneWidget);
    // Only its month is known.
    expect(find.text('Trip, February'), findsOneWidget);
    expect(find.text('800.00'), findsOneWidget);
    expect(find.text('For people and the unexpected'), findsOneWidget);
    expect(find.text('-300.00'), findsOneWidget);
    expect(find.text('Contributions to savings'), findsOneWidget);
    expect(find.text('-110.00'), findsOneWidget);
  });

  testApp('without a payout the number says what it is less', (
    tester,
    app,
  ) async {
    await openPlan(
      app,
      edit: (feed) => withPlan(
        feed,
        terms: [
          CanSpendTerm(
            kind: CanSpendTermKind.reserve,
            amount: euros(-180),
            items: [
              CanSpendItem(
                id: feed.current.balances.first.accountId,
                amount: euros(-180),
              ),
            ],
          ),
        ],
      ),
    );
    await app.tap(find.text('Feed'));

    await app.waitFor(
      find.text('In everyday accounts, less the plan and the reserve'),
    );
  });

  testApp('S-6c only without the line the forecast is overstated', (
    tester,
    app,
  ) async {
    await openFeed(app, warnings: const [LineNotSet()]);
    const overstated =
        'Forecast without a contingency reserve, most likely overstated';
    const rest = 'Debts are not subtracted yet.';
    expect(find.text(overstated), findsOneWidget);
    expect(
      find.text(
        'Set an amount for people and the unexpected.\n'
        '$rest',
      ),
      findsOneWidget,
    );

    final edit = app.server.editFeed!;
    app.server
      ..editFeed = ((feed) {
        final FeedView(:rev, :computedFor, :current, :canSpend, :payouts) =
            edit(feed);

        return FeedView(
          rev: rev,
          computedFor: computedFor,
          current: current,
          canSpend: canSpend,
          payouts: payouts,
        );
      })
      ..change();
    await app.waitFor(find.text(rest));
    expect(find.text(overstated), findsNothing);
  });

  testApp('S-6c the line is set from the feed', (tester, app) async {
    await openPlan(
      app,
      edit: (feed) =>
          withPlan(withForecast(feed), warnings: const [LineNotSet()]),
    );
    await app.tap(find.text('Feed'));
    await app.waitFor(find.text('Set the amount'));
    await app.tap(find.text('Set the amount'));
    await app.waitFor(find.text('Keep the reserve on'));
    await type(app, {'For each period': '300'});
    await app.submit();

    await app.waitUntil(() => app.server.applied.length == 2);
    expect(payloadOf(app)['kind'], 'peopleLine');
  });
}
