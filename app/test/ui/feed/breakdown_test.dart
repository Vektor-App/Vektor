import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/feed/breakdown_screen.dart';
import 'package:vektor_app/src/ui/feed/can_spend.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../savings/savings_support.dart';

const _titles = {
  CanSpendTermKind.balances: 'Everyday accounts',
  CanSpendTermKind.reserve: 'Contingency reserve',
  CanSpendTermKind.contributions: 'Contributions not set aside',
  CanSpendTermKind.payments: 'Unpaid payments',
  CanSpendTermKind.events: 'Yearly events',
  CanSpendTermKind.line: 'For people and the unexpected',
  CanSpendTermKind.debts: 'Your debts',
};

typedef _Ids = ({
  SavingsIds savings,
  String cash,
  String gym,
  String gift,
  String line,
  String kim,
});

/// In minor units, as it is shown.
int _minor(String text) => int.parse(text.replaceAll(RegExp('[^0-9-]'), ''));

/// The amount at the end of [line].
int _amountOf(Finder line) => _minor(
  find
      .descendant(of: line, matching: find.byType(Text))
      .evaluate()
      .map((element) => (element.widget as Text).data ?? '')
      .last,
);

/// The amounts of the terms on the screen, checked against their lines and the
/// main number.
Map<CanSpendTermKind, int> _checkedSum(WidgetTester tester) {
  final terms = <CanSpendTermKind, int>{};
  final lines = <CanSpendTermKind, List<int>>{};
  late CanSpendTermKind kind;

  for (final element
      in find
          .descendant(
            of: find.byType(BreakdownScreen),
            matching: find.byWidgetPredicate(
              (widget) => widget is AmountLine || widget is Entry,
            ),
            skipOffstage: false,
          )
          .evaluate()) {
    final line = find.byWidget(element.widget, skipOffstage: false);

    switch (element.widget) {
      case AmountLine(:final label) when _titles.containsValue(label):
        kind = _titles.entries.firstWhere((entry) => entry.value == label).key;
        terms[kind] = _amountOf(line);
        lines[kind] = [];
      case AmountLine():
        lines[kind]!.add(_amountOf(line));
      case Entry(:final value?):
        expect(
          find.descendant(of: line, matching: find.text(value)),
          findsOneWidget,
        );
        lines[kind]!.add(-_minor(value));
    }
  }

  for (final MapEntry(key: kind, value: amounts) in lines.entries) {
    // The reserve and the line are one amount.
    if (amounts.isEmpty) continue;

    expect(amounts.reduce((a, b) => a + b), terms[kind], reason: '$kind');
  }

  expect(
    terms.values.reduce((a, b) => a + b),
    _amountOf(find.byType(MainNumber)),
  );

  return terms;
}

void main() {
  _Ids add(AppHarness app) {
    final savings = addSavings(app);
    final server = app.server;

    return (
      savings: savings,
      cash: server.addAccount('Cash', minor: 12000),
      gym: server.addPlanVersion(
        MandatoryPayment(
          name: 'Gym',
          amount: euros(40),
          frequency: const EveryPeriod(28),
          accountId: savings.card,
        ),
      ),
      gift: server.addPlanVersion(
        YearlyEvent(
          name: 'Gift',
          amount: euros(150),
          date: LocalDate(2027, 1, 9),
          repeats: true,
        ),
      ),
      line: server.addPlanVersion(PeopleLine(euros(300))),
      kim: server.addPerson('Kim'),
    );
  }

  /// Amounts in minor units; those that are null are not among the terms.
  FeedView feedOf(
    FeedView feed,
    _Ids ids, {
    int card = 168420,
    int cash = 12000,
    int? reserve,
    Map<String, int> contributions = const {},
    int? gym,
    int? gift,
    int? line,
    int? debt,
    PeriodKind kind = PeriodKind.regular,
    bool isDelayed = false,
  }) {
    Money money(int minor) => Money(minor, eur);
    CanSpendTerm term(CanSpendTermKind kind, List<CanSpendItem> items) =>
        CanSpendTerm(kind: kind, amount: money(0), items: items);
    final FeedView(:rev, :computedFor, :current, :canSpend, :payouts) =
        withForecast(feed, delayed: isDelayed);

    return FeedView(
      rev: rev,
      computedFor: computedFor,
      current: CurrentPeriodView(kind: kind, balances: current.balances),
      canSpend: canSpendOf(
        [
          term(CanSpendTermKind.balances, [
            CanSpendItem(id: ids.savings.card, amount: money(card)),
            CanSpendItem(id: ids.cash, amount: money(cash)),
          ]),
          if (reserve != null)
            term(CanSpendTermKind.reserve, [
              CanSpendItem(id: ids.savings.card, amount: money(-reserve)),
            ]),
          if (contributions.isNotEmpty)
            term(CanSpendTermKind.contributions, [
              for (final MapEntry(key: id, value: left)
                  in contributions.entries)
                CanSpendItem(
                  id: id,
                  amount: money(-left),
                  planned: money(25000),
                  spent: money(25000 - left),
                ),
            ]),
          if (gym != null)
            term(CanSpendTermKind.payments, [
              CanSpendItem(
                id: ids.gym,
                amount: money(-gym),
                occurrence: LocalDate(2026, 12, 28),
              ),
            ]),
          if (gift != null)
            term(CanSpendTermKind.events, [
              CanSpendItem(
                id: ids.gift,
                amount: money(-gift),
                occurrence: LocalDate(2027, 1, 9),
                planned: money(15000),
                spent: money(15000 - gift),
              ),
            ]),
          if (line != null)
            term(CanSpendTermKind.line, [
              CanSpendItem(
                id: ids.line,
                amount: money(-line),
                planned: money(30000),
                spent: money(30000 - line),
              ),
            ]),
          if (debt != null)
            term(CanSpendTermKind.debts, [
              CanSpendItem(
                id: ids.kim,
                amount: money(-debt),
                occurrence: LocalDate(2027, 1, 5),
              ),
            ]),
        ],
        payout: canSpend.nextExpectedPayout,
        delayed: isDelayed,
      ),
      payouts: payouts,
    );
  }

  Future<void> open(AppHarness app) async {
    await openSavings(app, isFeed: true);
    await app.waitFor(find.text('What it is made of'));
    await app.tap(find.text('What it is made of').first);
    await app.waitFor(find.text('Everyday accounts'));
    await app.waitFor(find.byType(Entry));
  }

  testApp('S-9 all seven terms add up to "can spend"', (tester, app) async {
    final ids = add(app);
    app.server.editFeed = (feed) => feedOf(
      feed,
      ids,
      reserve: 18000,
      contributions: {ids.savings.cushion: 25000, ids.savings.laptop: 15000},
      gym: 4000,
      gift: 3000,
      line: 18000,
      debt: 5000,
    );
    await open(app);

    expect(_checkedSum(tester), {
      CanSpendTermKind.balances: 180420,
      CanSpendTermKind.reserve: -18000,
      CanSpendTermKind.contributions: -40000,
      CanSpendTermKind.payments: -4000,
      CanSpendTermKind.events: -3000,
      CanSpendTermKind.line: -18000,
      CanSpendTermKind.debts: -5000,
    });
    // Why the lines are less than the plan says.
    expect(find.text('set aside 100.00 of 250.00'), findsOneWidget);
    expect(find.textContaining('of 250.00'), findsOneWidget);
    expect(find.text('Jan 9, 2027, spent 120.00 of 150.00'), findsOneWidget);
    expect(find.text('300.00 for the period, spent 120.00'), findsOneWidget);
  });

  testApp('S-9 a goal that needs less than its contribution does not say what '
      'is set aside', (tester, app) async {
    final ids = add(app);
    app.server.editFeed = (feed) {
      final view = feedOf(feed, ids);

      // 100 of 250 are there, but only 60 more are needed.
      return FeedView(
        rev: view.rev,
        computedFor: view.computedFor,
        current: view.current,
        canSpend: canSpendOf([
          ...view.canSpend.terms,
          CanSpendTerm(
            kind: CanSpendTermKind.contributions,
            amount: euros(0),
            items: [
              CanSpendItem(
                id: ids.savings.laptop,
                amount: euros(-60),
                planned: euros(250),
                spent: euros(100),
              ),
            ],
          ),
        ], payout: view.canSpend.nextExpectedPayout),
        payouts: view.payouts,
      );
    };
    await open(app);

    expect(find.text('60.00'), findsOneWidget);
    expect(find.textContaining('set aside 100.00'), findsNothing);
  });

  testApp('S-9 below zero the number and the terms still add up', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.editFeed = (feed) => feedOf(
      feed,
      ids,
      card: -5000,
      reserve: 18000,
      contributions: {ids.savings.cushion: 25000},
      line: 18000,
    );
    await open(app);

    final terms = _checkedSum(tester);
    expect(terms[CanSpendTermKind.balances], 7000);
    expect(_amountOf(find.byType(MainNumber)), -54000);
    expect(find.text('-24.55 per day, 22 days left'), findsOneWidget);
    expect(tester.widget<SunBlock>(find.byType(SunBlock)).isNegative, isTrue);
  });

  testApp('S-9 an initial period has the accounts and the payments only', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.editFeed = (feed) =>
        feedOf(feed, ids, gym: 4000, kind: PeriodKind.initial);
    await open(app);

    expect(_checkedSum(tester).keys, [
      CanSpendTermKind.balances,
      CanSpendTermKind.payments,
    ]);
    expect(find.textContaining('first payout in 22 days'), findsOneWidget);
  });

  testApp('S-9 while the payout is late the payments after it are not in it', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.editFeed = (feed) =>
        feedOf(feed, ids, line: 0, reserve: 18000, isDelayed: true);
    await open(app);

    expect(_checkedSum(tester)[CanSpendTermKind.line], 0);
    expect(find.text('Payout delayed, expected on Dec 15'), findsOneWidget);
    expect(
      find.text('Payments from Dec 15 on belong to the next period'),
      findsOneWidget,
    );
  });

  // Also what the pots and the cushion have given back: the account is higher
  // and nothing else is.
  testApp('S-9 whatever the terms are, they add up', (tester, app) async {
    final random = Random(42);
    final ids = add(app);
    late int step;
    app.server.editFeed = (feed) {
      final random = Random(step);
      int? some(int most) =>
          random.nextBool() ? 1 + random.nextInt(most) : null;

      return feedOf(
        feed,
        ids,
        card: random.nextInt(400000) - 100000,
        cash: random.nextInt(100000),
        reserve: some(50000),
        contributions: {
          for (final id in [
            ids.savings.cushion,
            ids.savings.trip,
            ids.savings.laptop,
          ])
            id: ?some(25000),
        },
        gym: 1 + random.nextInt(10000),
        gift: some(20000),
        line: some(30000),
        debt: some(30000),
        isDelayed: random.nextInt(4) == 0,
      );
    };
    step = 0;
    await open(app);
    final met = <CanSpendTermKind>{..._checkedSum(tester).keys};

    for (var i = 0; i < 25; i++) {
      final before = _amountOf(find.byType(MainNumber));
      step = random.nextInt(1 << 30);
      app.server.change();
      await app.goOnline();
      await app.waitUntil(
        () => _amountOf(find.byType(MainNumber)) != before,
        reason: 'the next numbers',
      );
      met.addAll(_checkedSum(tester).keys);
    }

    expect(met, CanSpendTermKind.values.toSet());
  });

  testApp('S-9 each warning of the server is in the feed', (tester, app) async {
    final ids = addSavings(app);
    final laptop = SavingsTarget.goal(ids.laptop);
    final byRule = app.server.addTransaction(
      ids.card,
      -10000,
      at: '2026-12-20T10:00:00.000Z',
      on: '2026-12-20',
    );
    app.server
      ..setAsideByRule(byRule, laptop)
      ..editFeed = (feed) => withSavings(
        withForecast(feed),
        // With [NotOnTrack] and [Undeposited].
        viewsOf(ids),
        warnings: [
          SetAsideMoreThanBalance(accountId: ids.pillow, amount: euros(200)),
          const LineNotSet(),
          SetAsideByRule(
            transactionId: byRule,
            target: laptop,
            amount: euros(100),
          ),
        ],
      );
    await openSavings(app, isFeed: true);
    await app.waitFor(find.text('Set aside by rule'));
    // The feed can be drawn before the names of the pots are read.
    await app.waitFor(find.text('Summer trip: not on track'));

    for (final text in [
      'Summer trip: not on track',
      'Laptop: not set aside yet',
      'Forecast without a contingency reserve, most likely overstated',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    expect(
      find.textContaining('Set aside more than is in the account: 200.00'),
      findsOneWidget,
    );
  });
}
