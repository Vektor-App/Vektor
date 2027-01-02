import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/card_columns.dart';
import 'package:vektor_app/src/ui/payout/corridor_line.dart';
import 'package:vektor_app/src/ui/payout/payout_details.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/forecast.dart';

/// Another name from February on.
final _rent = [
  PlanItem(
    id: rentId,
    versions: [
      for (final (id, name, from) in [
        ('1', 'Rent', LocalDate(2026, 12, 1)),
        ('2', 'Flat', LocalDate(2027, 2, 1)),
      ])
        PlanVersion(
          id: id,
          kind: PlanVersionKind.added,
          effectiveFrom: from,
          data: MandatoryPayment(
            name: name,
            amount: euros(880),
            frequency: const EveryPeriod(20),
            accountId: rentId,
          ),
        ),
    ],
  ),
];

void main() {
  Future<void> show(
    WidgetTester tester,
    FeedView feed, {
    int index = 0,
    bool isDelayed = false,
    List<PlanItem> plan = const [],
  }) => tester.pumpWidget(
    MaterialApp(
      theme: AppPalette.warmRoad.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: Scaffold(
        body: SingleChildScrollView(
          child: Builder(
            builder: (context) => CardColumns(
              children: payoutCards(
                context,
                feed: feed,
                index: index,
                today: LocalDate(2026, 12, 24),
                isDelayed: isDelayed,
                plan: plan,
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// The labels and the usual amounts of the lines above "Free after".
  Map<String, Money> rows(WidgetTester tester) => {
    for (final CorridorLine(:label, :corridor)
        in tester.widgetList<CorridorLine>(find.byType(CorridorLine)))
      label: corridor.usual,
  };

  /// What the lines above "Free after" and the groups that go out add up to.
  void expectSum(WidgetTester tester, PayoutView payout) {
    final lines = rows(tester);
    final after = lines.remove('Free after')!;
    final sum = [
      ...lines.values,
      for (final deduction in payout.deductions) deduction.amount,
    ].reduce((a, b) => a + b);

    expect(sum, after);
    expect(after, payout.freeBalance.usual);
  }

  testWidgets('the first payout starts from "can spend"', (tester) async {
    final feed = withForecast(emptyFeed);
    await show(tester, feed, plan: _rent);

    expect(rows(tester), {
      'You can spend before it': euros(980.2),
      'Everyday spending before it': euros(-490),
      'Expected income': euros(2800),
      'Free after': euros(910.2),
    });
    expectSum(tester, feed.payouts.first);
    expect(find.text('Rent, Jan 20'), findsOneWidget);
    expect(find.text('880.00'), findsOneWidget);
    expect(find.text('-880.00'), findsOneWidget);
    expect(find.text('-1,500.00'), findsOneWidget);
    expect(find.textContaining('not sent yet'), findsNothing);
  });

  testWidgets('without planned everyday spending it has no line', (
    tester,
  ) async {
    final feed = withForecast(emptyFeed, everydayLeft: 0, everyday: 0, rent: 0);
    await show(tester, feed);

    expect(rows(tester).keys, [
      'You can spend before it',
      'Expected income',
      'Free after',
    ]);
    expectSum(tester, feed.payouts.first);
    expect(
      find.text('No payments or everyday spending are planned yet.'),
      findsOneWidget,
    );
  });

  testWidgets('a later payout starts from the one before', (tester) async {
    final feed = withForecast(emptyFeed);
    await show(tester, feed, index: 1);

    expect(rows(tester)['Free before'], euros(910.2));
    expect(rows(tester), hasLength(3));
    expectSum(tester, feed.payouts[1]);
    // The plan is not on the device yet.
    expect(find.text('Payment on Feb 20'), findsOneWidget);
  });

  testWidgets('with unsent records the numbers add up and say so', (
    tester,
  ) async {
    // "Can spend" has an expense of 30 already, the forecast does not.
    final FeedView(:current, :payouts) = withForecast(emptyFeed);
    final feed = FeedView(
      rev: 1,
      computedFor: LocalDate(2026, 12, 24),
      current: current,
      canSpend: withForecast(emptyFeed, canSpend: 950.2).canSpend,
      payouts: payouts,
      provisional: true,
    );
    await show(tester, feed);

    expect(rows(tester), {
      'Free before': euros(490.2),
      'Expected income': euros(2800),
      'Free after': euros(910.2),
    });
    expectSum(tester, payouts.first);
    expect(
      find.text(
        'The forecast does not have the records that are not sent yet.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('every payout below zero says by how much', (tester) async {
    final feed = withForecast(emptyFeed, usual: 2300, cautious: 2100);

    for (final (index, text) in [
      (0, null),
      (1, 'Short by 69.80 if income is cautious'),
      // Only the first one is marked in the feed.
      (2, 'Short by 349.80 if income is cautious'),
      (6, 'Short by 69.80 even with usual income'),
    ]) {
      await show(tester, feed, index: index);
      expect(
        find.textContaining('Short by'),
        text == null ? findsNothing : findsOneWidget,
      );
      if (text != null) expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('a delayed one says when it was expected', (tester) async {
    await show(tester, withForecast(emptyFeed, delayed: true), isDelayed: true);

    expect(find.text('Delayed'), findsOneWidget);
    expect(find.text('Expected on Dec 15, not confirmed yet.'), findsOneWidget);
  });
}
