import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/payout.dart';

/// A period of October 24 to November 23 with every kind of result, after the
/// initial one.
void main() {
  void addClosed(AppHarness app) {
    final (:ids, :card) = addPayoutPlan(app.server);
    final server = app.server;
    server
      ..periods.clear()
      ..payouts.clear()
      ..addClosedPeriod('2026-10-10', '2026-10-24', kind: 'initial');
    final first = server.addPayout(
      '2026-10-24',
      265000,
      forecast: Corridor(usual: euros(2800), cautious: euros(2400)),
    );
    CanSpendItem item(String id, num amount, [LocalDate? date]) =>
        CanSpendItem(id: id, amount: euros(-amount), occurrence: date);
    PayoutDeduction group(PayoutDeductionKind kind, List<CanSpendItem> items) =>
        PayoutDeduction(
          kind: kind,
          amount: items.fold(euros(0), (sum, item) => sum + item.amount),
          items: items,
        );
    final rent = item(ids.rent, 780, LocalDate(2026, 10, 27));
    final phone = item(ids.phone, 60, LocalDate(2026, 10, 28));
    final gym = item(ids.gym, 40, LocalDate(2026, 11, 10));
    final closed = server.addClosedPeriod(
      '2026-10-24',
      '2026-11-24',
      payoutId: first,
      allocation: [
        group(PayoutDeductionKind.payments, [rent, phone, gym]),
        group(PayoutDeductionKind.everyday, [item(ids.everyday, 900)]),
        group(PayoutDeductionKind.line, [item(ids.line, 300)]),
        group(PayoutDeductionKind.contributions, [
          item(ids.cushion, 250),
          item(ids.trip, 112.5),
          item(ids.laptop, 80),
        ]),
      ],
    );
    final open = server.addOpenPeriod(
      '2026-11-24',
      payoutId: server.addPayout('2026-11-24', 250000),
    );
    ItemRef ref(CanSpendItem item) => ItemRef(item.id, item.occurrence);
    server
      ..addMark(ref(rent), 'paid', periodId: closed)
      // It was paid there.
      ..addMark(ref(phone), 'paid', periodId: closed, carriedTo: open)
      ..addMark(ref(gym), 'not_marked', periodId: closed)
      ..addTransaction(
        card,
        -86000,
        on: '2026-11-02',
        at: '2026-11-02T10:00:00.000Z',
      )
      // The first day of the next period.
      ..addTransaction(
        card,
        -7000,
        on: '2026-11-24',
        at: '2026-11-24T10:00:00.000Z',
      )
      ..addTransaction(
        card,
        -18000,
        on: '2026-11-03',
        at: '2026-11-03T10:00:00.000Z',
        columns: {'assignment': const PeopleUnexpected().toJson()},
      )
      ..addReserveEntry(
        'replenish',
        12000,
        at: '2026-11-24T09:30:00.000Z',
        periodId: closed,
      );
    for (final (target, minor) in [
      (SavingsTarget.cushion, 25000),
      (SavingsTarget.goal(ids.trip), 5000),
    ]) {
      server.addTransfer(
        server.addTransaction(
          card,
          -minor,
          on: '2026-11-04',
          at: '2026-11-04T10:00:00.000Z',
        ),
        ToSavings([Split(target, Money(minor, eur))]),
      );
    }
  }

  testApp('S-10 AC-21 a closed period has its forecast and its fact', (
    tester,
    app,
  ) async {
    addClosed(app);
    await app.show();
    await app.signIn();
    await app.tap(find.text('Closed periods'));
    await app.waitFor(find.text('Oct 24 – Nov 23'));

    expect(find.text('Forecast 2,400.00 to 2,800.00'), findsOneWidget);
    expect(find.text('2,650.00'), findsOneWidget);
    // The last one first.
    expect(
      tester.getTopLeft(find.text('Oct 24 – Nov 23')).dy,
      lessThan(tester.getTopLeft(find.text('Oct 10 – Oct 23')).dy),
    );
    expect(find.text('Initial period, no forecast'), findsOneWidget);

    await app.tap(find.text('Oct 24 – Nov 23'));
    await app.waitFor(find.text('How it went'));
    String stateOf(String name) {
      final column = find
          .ancestor(of: find.text(name), matching: find.byType(Column))
          .first;

      return tester
          .widgetList<Text>(
            find.descendant(of: column, matching: find.byType(Text)),
          )
          .last
          .data!;
    }

    expect(stateOf('Rent, Oct 27'), 'paid');
    expect(stateOf('Phone, Oct 28'), 'carried over to the next period');
    expect(stateOf('Gym, Nov 10'), 'not marked');
    expect(stateOf('Emergency cushion'), 'set aside');
    expect(stateOf('Summer trip'), 'set aside 50.00');
    expect(stateOf('Laptop'), 'not set aside');
    expect(find.text('860.00 of 900.00'), findsOneWidget);
    expect(find.text('180.00 of 300.00'), findsOneWidget);
    expect(find.text('+120.00'), findsOneWidget);
    // It stays as it was.
    expect(find.text('Correct the amount'), findsNothing);
  });

  testApp('S-10 AC-93 a closed period says that it stays as it is', (
    tester,
    app,
  ) async {
    addClosed(app);
    await app.show();
    await app.signIn();
    await app.tap(find.text('Closed periods'));
    await app.tap(find.text('Oct 24 – Nov 23'));
    await app.waitFor(find.text('How it went'));

    expect(
      find.textContaining('A closed period cannot be corrected.'),
      findsOneWidget,
    );
  });

  testApp('S-10 without a closed period there is no way to them', (
    tester,
    app,
  ) async {
    addPayoutPlan(app.server);
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Payout on Nov 24'));

    expect(find.text('Closed periods'), findsNothing);
  });

  for (final language in ['ru', 'uk']) {
    testApp(
      'S-10 a closed period fits a small phone in a large font, $language',
      (tester, app) async {
        final texts = lookupAppLocalizations(Locale(language));
        addClosed(app);
        await loadNunito(tester);
        await app.show(
          locale: Locale(language),
          size: const Size(320, 690),
          textScale: 2,
        );
        await app.signIn();
        await app.tap(find.text(texts.closedPeriods));
        await app.waitFor(find.textContaining(around(texts.closedForecast)));
        expect(brokenWords(tester), isEmpty);
        await app.tap(find.textContaining(around(texts.closedForecast)));
        await app.waitFor(find.text(texts.closedHow));

        expect(brokenWords(tester), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
