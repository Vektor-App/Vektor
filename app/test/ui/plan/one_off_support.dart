import 'package:flutter_test/flutter_test.dart' hide Skip;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/fake_server.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';

typedef OneOffItems = ({
  String period,
  String gym,
  String gift,
  String everyday,
  String line,
  String cushion,
  String trip,
  String laptop,
});

final gymDay = LocalDate(2026, 12, 28);
final giftDay = LocalDate(2027, 1, 9);

/// The period from December 15 to January 14: the gym of 40 on December 28, a
/// gift of 150 on January 9, everyday 900, the line 300, the cushion 250, a trip
/// "by a date" 112.50 and a laptop "as soon as possible" 100. The feed counts
/// what is changed for the period only, as the server does.
OneOffItems addOneOffPlan(
  FakeServer server, {
  num laptopDeposited = 0,
  num? free,
  bool isDelayed = false,
  bool isInitial = false,
  LocalDate? gift,
}) {
  final card = server.addAccount('Card', minor: 98020);
  final pillow = server.addAccount('Pillow', type: 'savings', minor: 345000);
  String add(PlanItemData data) =>
      server.addPlanVersion(data, from: '2026-11-01');

  add(IncomeSchedule(day: 15, accountId: card));
  final ids = (
    period: server.addOpenPeriod(
      '2026-12-15',
      kind: isInitial ? 'initial' : 'regular',
    ),
    gym: add(
      MandatoryPayment(
        name: 'Gym',
        amount: euros(40),
        frequency: const EveryPeriod(28),
        accountId: card,
      ),
    ),
    gift: add(
      YearlyEvent(
        name: 'Birthday gift',
        amount: euros(150),
        date: gift ?? giftDay,
        repeats: true,
      ),
    ),
    everyday: add(EverydaySpending(euros(900))),
    line: add(PeopleLine(euros(300))),
    cushion: add(
      Cushion(accountId: pillow, size: euros(3000), contribution: euros(250)),
    ),
    trip: add(
      Goal(
        name: 'Summer trip',
        accountId: pillow,
        kind: GoalKind.byDate,
        target: euros(1200),
        date: LocalDate(2027, 7, 1),
      ),
    ),
    laptop: add(
      Goal(
        name: 'Laptop',
        accountId: pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
    ),
  );

  server.editFeed = (feed) => _feed(
    server,
    withForecast(feed, delayed: isDelayed),
    ids,
    pillow,
    laptopDeposited: laptopDeposited,
    free: free,
    isInitial: isInitial,
    gift: gift,
  );

  return ids;
}

FeedView _feed(
  FakeServer server,
  FeedView feed,
  OneOffItems ids,
  String pillow, {
  required num laptopDeposited,
  required num? free,
  required bool isInitial,
  required LocalDate? gift,
}) {
  final period = server.periods.last['id'];
  Iterable<DeviationChange> changes(String id) => [
    for (final row in server.deviations)
      if (row['item_id'] == id && row['period_id'] == period)
        DeviationChange.fromJson(row['change']),
  ];
  num amountOf(String id, num planned) => changes(id).fold(
    planned,
    (amount, change) => switch (change) {
      Skip() => 0,
      SetAmount(:final amount) => amount.minor / 100,
      MoveDate() => amount,
      ExtraContribution(amount: final extra) => amount + extra.minor / 100,
    },
  );
  final giftNow =
      changes(ids.gift).whereType<MoveDate>().firstOrNull?.date ??
      gift ??
      giftDay;
  final payout = feed.canSpend.nextExpectedPayout!;
  SavingsView pot(String id, num planned, {num deposited = 0}) => savingsOf(
    id,
    pillow,
    isCushion: id == ids.cushion,
    accumulated: 300 + deposited,
    size: id == ids.cushion ? 3000 : 1200,
    contribution: isInitial ? 0 : amountOf(id, planned),
    planned: isInitial ? 0 : planned,
    deposited: deposited,
  );

  final added = [
    CanSpendTerm(
      kind: CanSpendTermKind.payments,
      amount: euros(-amountOf(ids.gym, 40)),
      items: [
        CanSpendItem(
          id: ids.gym,
          amount: euros(-amountOf(ids.gym, 40)),
          occurrence: gymDay,
        ),
      ],
    ),
    if (changes(ids.gift).whereType<Skip>().isEmpty &&
        giftNow.compareTo(payout) < 0)
      CanSpendTerm(
        kind: CanSpendTermKind.events,
        amount: euros(-amountOf(ids.gift, 150)),
        items: [
          CanSpendItem(
            id: ids.gift,
            amount: euros(-amountOf(ids.gift, 150)),
            occurrence: gift ?? giftDay,
            planned: euros(amountOf(ids.gift, 150)),
            spent: euros(0),
          ),
        ],
      ),
  ];
  final next = withSavings(
    FeedView(
      rev: feed.rev,
      computedFor: feed.computedFor,
      current: CurrentPeriodView(
        kind: isInitial ? PeriodKind.initial : PeriodKind.regular,
        start: LocalDate(2026, 12, 15),
        balances: feed.current.balances,
        everydaySpent: euros(850),
        payments: [
          PaymentView(
            itemId: ids.gym,
            occurrence: gymDay,
            amount: euros(amountOf(ids.gym, 40)),
            mark: PaymentMark.unpaid,
          ),
        ],
        allocation: free == null
            ? null
            : AllocationView(
                payout: euros(2800),
                deductions: const [],
                free: euros(free),
              ),
      ),
      canSpend: CanSpendView(
        untilPayout: added.fold(
          feed.canSpend.untilPayout,
          (sum, term) => sum + term.amount,
        ),
        terms: [...feed.canSpend.terms, ...added],
        nextExpectedPayout: payout,
        delayed: feed.canSpend.delayed,
      ),
      payouts: feed.payouts,
    ),
    [
      pot(ids.cushion, 250),
      pot(ids.trip, 112.5),
      pot(ids.laptop, 100, deposited: laptopDeposited),
    ],
  );

  return next;
}

Future<OneOffItems> openOneOffs(
  AppHarness app, {
  num laptopDeposited = 0,
  num? free,
  bool isDelayed = false,
  bool isInitial = false,
  LocalDate? gift,
  void Function(OneOffItems ids)? before,
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final ids = addOneOffPlan(
    app.server,
    laptopDeposited: laptopDeposited,
    free: free,
    isDelayed: isDelayed,
    isInitial: isInitial,
    gift: gift,
  );
  before?.call(ids);
  await app.show(
    locale: locale,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await app.signIn();

  return ids;
}

Future<void> openBreakdown(AppHarness app) async {
  await app.waitFor(find.text('What it is made of'));
  await app.tap(find.text('What it is made of').first);
  await app.waitFor(find.text('Everyday accounts'));
}

/// From the Plan section: the question what to change.
Future<void> openPlanItem(AppHarness app, String name) async {
  await app.tap(find.byIcon(Icons.article_outlined));
  await app.waitFor(find.text(name));
  // A payment of this period is there too, above the ones of the plan.
  await app.tap(find.text(name).last);
  await app.waitFor(find.text('What to change?'));
}

/// From the Savings section: the question what to change.
Future<void> openPotItem(AppHarness app, String name) async {
  await app.tap(find.text('Savings'));
  await app.tap(find.text(name));
  await app.tap(find.text('Edit'));
  await app.waitFor(find.text('What to change?'));
}
