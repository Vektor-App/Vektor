import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import 'plan_support.dart';

MandatoryPayment _payment(String card, {num amount = 880, LocalDate? from}) =>
    MandatoryPayment(
      name: 'Rent',
      amount: euros(amount),
      frequency: const EveryPeriod(20),
      accountId: card,
      from: from,
    );

/// As on the server, a payment counts in the period of its own date. The payouts
/// are on the 15th, the next one is on January 15.
void main() {
  group('another amount of a payment', () {
    /// After January 110.2, after February -269.8.
    Future<void> openRent(
      AppHarness app, {
      LocalDate? start,
      String? later,
      num rent = 880,
    }) async {
      await openPlan(
        app,
        plan: (card) {
          app.server.addPlanVersion(
            _payment(card, from: start),
            itemId: rentId,
            kind: 'added',
          );
          if (later != null) {
            app.server.addPlanVersion(
              _payment(card, amount: 1000),
              itemId: rentId,
              from: later,
            );
          }
        },
        edit: (feed) => withForecast(feed, rent: rent, everyday: 2780 - rent),
      );
      await app.tap(find.text('Rent'));
      await app.waitFor(find.text('Change of the plan'));
      await type(app, {'Amount': '850'});
    }

    String shortBy(String now) =>
        'If income is cautious, on Feb 15 you are short by $now '
        'instead of 269.80.';

    testApp('from a day between the payout and the payment', (
      tester,
      app,
    ) async {
      await openRent(app);
      expect(find.text('30.00 more with each payout'), findsOneWidget);
      expect(find.text(shortBy('209.80')), findsOneWidget);

      await pickDay(app, 'From', '18');
      expect(find.text(shortBy('209.80')), findsOneWidget);
      await pickDay(app, 'From', '22');
      expect(find.text(shortBy('239.80')), findsOneWidget);
    });

    testApp('another change is planned between the payout and the payment', (
      tester,
      app,
    ) async {
      await openRent(app, later: '2027-02-18');

      // Only of January.
      expect(find.text(shortBy('239.80')), findsOneWidget);
    });

    testApp('a payment that begins later changes no payout before', (
      tester,
      app,
    ) async {
      await openRent(app, start: LocalDate(2027, 6, 1), rent: 0);

      expect(find.textContaining('If income is cautious'), findsNothing);
    });

    testApp('with another day the shortfall is left to the server', (
      tester,
      app,
    ) async {
      await openRent(app);
      await chooseDay(app, 'Day', 5);

      expect(find.text('30.00 more with each payout'), findsOneWidget);
      expect(find.textContaining('If income is cautious'), findsNothing);
    });
  });
}
