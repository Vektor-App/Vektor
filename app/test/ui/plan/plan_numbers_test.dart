import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/forecast.dart';
import 'plan_support.dart';

MandatoryPayment _payment(
  String card, {
  String name = 'Rent',
  num amount = 880,
  int day = 20,
  LocalDate? from,
  LocalDate? to,
}) => MandatoryPayment(
  name: name,
  amount: euros(amount),
  frequency: EveryPeriod(day),
  accountId: card,
  from: from,
  to: to,
);

/// As on the server, a payment counts in the period of its own date. The payouts
/// are on the 15th, the next one is on January 15.
void main() {
  group('each payout has to cover', () {
    for (final (name, from, to, total) in [
      ('one that ends before the payout', null, LocalDate(2027, 1, 5), 1200),
      ('one that ends before its day', null, LocalDate(2027, 1, 18), 1200),
      ('one that ends on its day', null, LocalDate(2027, 1, 20), 2080),
      ('one that begins a period later', LocalDate(2027, 2, 1), null, 1200),
      ('one that begins on its day', LocalDate(2027, 1, 20), null, 2080),
    ]) {
      testApp('a payment by its dates: $name', (tester, app) async {
        await openPlan(
          app,
          plan: (card) => app.server
            ..addPlanVersion(EverydaySpending(euros(900)))
            ..addPlanVersion(PeopleLine(euros(300)))
            ..addPlanVersion(_payment(card, from: from, to: to)),
        );

        expect(find.text('Each payout has to cover'), findsOneWidget);
        expect(find.text(moneyOf(total)), findsOneWidget);
      });
    }

    testApp('a payment as it is on its own day', (tester, app) async {
      await openPlan(
        app,
        plan: (card) {
          final rent = app.server.addPlanVersion(_payment(card));
          app.server
            ..addPlanVersion(
              _payment(card, amount: 1000),
              itemId: rent,
              from: '2027-01-18',
            )
            ..addPlanVersion(EverydaySpending(euros(900)));
        },
      );

      expect(find.text('1,900.00'), findsOneWidget);
    });

    testApp('no word about a payment of other periods that has ended', (
      tester,
      app,
    ) async {
      await openPlan(
        app,
        plan: (card) => app.server
          ..addPlanVersion(EverydaySpending(euros(900)))
          ..addPlanVersion(PeopleLine(euros(300)))
          ..addPlanVersion(
            MandatoryPayment(
              name: 'Tax',
              amount: euros(600),
              frequency: const OnceAYear(month: 5, day: 2),
              accountId: card,
              to: LocalDate(2027, 1, 5),
            ),
          ),
      );

      expect(find.text('1,200.00'), findsOneWidget);
      expect(find.textContaining('do not come every period'), findsNothing);
    });
  });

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
      await choose(app, 'Day', 'the 5th');

      expect(find.text('30.00 more with each payout'), findsOneWidget);
      expect(find.textContaining('If income is cautious'), findsNothing);
    });
  });
}

String moneyOf(int amount) =>
    '${amount ~/ 1000},${'${amount % 1000}'.padLeft(3, '0')}.00';
