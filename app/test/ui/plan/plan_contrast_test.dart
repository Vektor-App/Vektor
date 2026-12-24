import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import 'plan_support.dart';

/// In a file of its own: a test that loads the real font changes the measured
/// colours of the others.
void main() {
  for (final brightness in Brightness.values) {
    testApp('the texts of the plan have contrast: ${brightness.name}', (
      tester,
      app,
    ) async {
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      }

      await openPlan(
        app,
        brightness: brightness,
        size: const Size(390, 2600),
        plan: (card) => app.server
          ..addPlanVersion(ReserveAccount(card))
          ..addPlanVersion(PeopleLine(euros(300)))
          ..addPlanVersion(
            YearlyEvent(
              name: 'Gift',
              amount: euros(150),
              date: LocalDate(2027, 3, 9),
              repeats: true,
            ),
          )
          ..addReserveEntry('replenish', 8000, at: '2026-11-15T10:00:00.000Z')
          ..addReserveEntry('consume', -4000, at: '2026-12-15T10:00:00.000Z'),
        edit: (feed) => withPlan(
          withForecast(feed),
          warnings: const [LineNotSet()],
          line: Hint(amount: euros(264), periods: 6),
          reserve: ReserveView(
            accountId: feed.current.balances.first.accountId,
            amount: euros(40),
            line: euros(300),
            lineLeft: euros(300),
          ),
        ),
      );
      await check();

      await app.tap(find.text('Contingency reserve'));
      await app.waitFor(find.text('In the reserve'));
      await check();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.text('Plan history'));
      await app.waitFor(find.text('Gift added'));
      await check();
      await app.tap(find.text('Undo').first);
      await app.waitFor(find.text('Undo the change?'));
      await check();
      await app.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.text('Gift'));
      await app.waitFor(find.text('Delete from the plan'));
      await check();
      await app.tap(find.text('Delete from the plan'));
      await app.waitFor(find.text('Delete from the plan?'));
      await check();
      await type(app, {'Reason': 'x'});
      await app.submit();
      await app.waitFor(find.text('It is deleted from the plan'));
      await tester.pump(const Duration(seconds: 1));
      await check();
    });
  }
}
