import 'package:vektor_core/vektor_core.dart';

import 'app_harness.dart';
import 'forecast.dart';
import 'savings.dart';

/// With the layers of the scenarios [takes], by the id: in each, after every
/// payout there is so much less than after the one before it.
FeedView withLayers(
  FeedView feed,
  Map<String, ({String name, num takes})> scenarios, {
  Map<String, List<int>> notApplicable = const {},
  List<LayerDates> goalDates = const [],
}) => FeedView(
  rev: feed.rev,
  computedFor: feed.computedFor,
  current: feed.current,
  canSpend: feed.canSpend,
  payouts: feed.payouts,
  savings: feed.savings,
  layers: [
    for (final MapEntry(key: id, value: (:name, :takes)) in scenarios.entries)
      ScenarioLayer(
        scenarioId: id,
        name: name,
        payouts: [
          for (final (i, PayoutView(:freeBalance)) in feed.payouts.indexed)
            LayerPayout(
              i + 1,
              Corridor(
                usual: freeBalance.usual - euros(takes * (i + 1)),
                cautious: freeBalance.cautious - euros(takes * (i + 1)),
              ),
            ),
        ],
        goalDates: goalDates,
        notApplicable: notApplicable[id] ?? const [],
      ),
  ],
);

/// As the server counts those that are on: each takes 700 more after every
/// payout, and the cushion stays as it is.
FeedView Function(FeedView feed) withScenarios(
  AppHarness app, {
  List<SavingsView> savings = const [],
  Map<String, List<int>> notApplicable = const {},
}) =>
    (feed) => withLayers(
      withSavings(withForecast(feed), savings),
      {
        for (final MapEntry(key: id, value: row)
            in app.server.scenarios.entries)
          if (row['enabled'] == true)
            id: (name: row['name']! as String, takes: 700),
      },
      notApplicable: notApplicable,
      goalDates: [
        for (final SavingsView(:target, :forecast) in savings)
          LayerDates(
            target,
            usual: forecast?.usual,
            cautious: target.itemId == null ? forecast?.cautious : null,
          ),
      ],
    );

IncomeChange lessIncome({String from = '2027-02-15'}) => IncomeChange(
  LocalDate.parse(from),
  usual: IncomeAmount(euros(2000)),
  cautious: IncomeAmount(euros(1700)),
);

/// The ids of what a scenario can change.
typedef PlanIds = ({String rent, String gym, String everyday, String laptop});

/// With the module on and a plan: 2,800 or 2,400 on the 15th, the rent of 780,
/// the everyday spending of 900, 100 for "Laptop" and 250 for the cushion with
/// each payout. "Gym" is deleted from December 20 on.
PlanIds addPlan(AppHarness app) {
  final server = app.server..settings['modules'] = ['scenarios'];
  final card = server.addAccount('Card', minor: 98020);
  final pillow = server.addAccount('Pillow', type: 'savings', minor: 270000);
  MandatoryPayment payment(String name, num amount) => MandatoryPayment(
    name: name,
    amount: euros(amount),
    frequency: const EveryPeriod(5),
    accountId: card,
  );

  server
    ..addPlanVersion(IncomeSchedule(day: 15, accountId: card))
    ..addPlanVersion(
      ExpectedIncome(
        usual: IncomeAmount(euros(2800)),
        cautious: IncomeAmount(euros(2400)),
      ),
    );
  final cushion = server.addPlanVersion(
    Cushion(accountId: pillow, size: euros(3000), contribution: euros(250)),
  );
  final laptop = server.addPlanVersion(
    Goal(
      name: 'Laptop',
      accountId: pillow,
      kind: GoalKind.asap,
      target: euros(900),
      contribution: euros(100),
    ),
  );
  final gym = server.addPlanVersion(payment('Gym', 40));
  server
    ..addPlanVersion(null, itemId: gym, from: '2026-12-20')
    ..editFeed = withScenarios(
      app,
      savings: [
        savingsOf(
          cushion,
          pillow,
          isCushion: true,
          accumulated: 2400,
          size: 3000,
          contribution: 250,
          forecast: ForecastDates(
            usual: LocalDate(2027, 2, 15),
            cautious: LocalDate(2027, 2, 15),
          ),
        ),
        savingsOf(
          laptop,
          pillow,
          accumulated: 300,
          contribution: 100,
          forecast: ForecastDates(
            usual: LocalDate(2027, 6, 15),
            cautious: LocalDate(2027, 8, 15),
          ),
        ),
      ],
    );

  return (
    rent: server.addPlanVersion(payment('Rent', 780)),
    gym: gym,
    everyday: server.addPlanVersion(EverydaySpending(euros(900))),
    laptop: laptop,
  );
}
