import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _trip = SavingsTarget.goal('trip');

final _schedule = item(
  'schedule',
  const IncomeSchedule(day: 15, accountId: card),
);
final _income = item('income', _incomeOf(2000, 1500));
final _everyday = item('everyday', EverydaySpending(eur(300)));
final _rent = item('rent', payment(200));
final _tax = item(
  'tax',
  YearlyEvent(
    name: 'Tax',
    date: day('2027-01-20'),
    amount: eur(400),
    repeats: true,
  ),
);

/// Full after the payout of March by the usual income.
final _tripItem = item('trip', _goal(300, 100));
final _cushion = item(
  'cushion',
  Cushion(accountId: savings, size: eur(1000), contribution: eur(50)),
);

/// The contribution of a goal by a date is computed.
final _car = item(
  'car',
  Goal(
    name: 'Car',
    accountId: savings,
    kind: GoalKind.byDate,
    target: eur(600),
    date: day('2027-05-20'),
  ),
);

ExpectedIncome _incomeOf(num usual, num cautious) => ExpectedIncome(
  usual: IncomeAmount(eur(usual)),
  cautious: IncomeAmount(eur(cautious)),
);

Goal _goal(num target, num contribution) => Goal(
  name: 'Trip',
  accountId: savings,
  kind: GoalKind.asap,
  target: eur(target),
  contribution: eur(contribution),
);

IncomeChange _noIncome(String from) => IncomeChange(
  day(from),
  usual: IncomeAmount(eur(0)),
  cautious: IncomeAmount(eur(0)),
);

ExtraExpense _course(
  String from, {
  ExpenseRepeat repeat = ExpenseRepeat.everyPeriod,
}) => ExtraExpense(day(from), name: 'Course', amount: eur(100), repeat: repeat);

PlanAmountChange _amountOf(String id, num amount, String from) =>
    PlanAmountChange(day(from), itemId: id, amount: eur(amount));

ContributionChange _contribution(
  SavingsTarget target,
  num amount,
  String from,
) => ContributionChange(day(from), target: target, amount: eur(amount));

/// The feed on December 20 with 1000 on the card, and payouts on the 15th.
FeedView _feed(
  List<PlanItem> plan, [
  List<List<ScenarioChange>> scenarios = const [],
]) => FeedBuilder.build(
  state(
    accounts: const [
      Account(id: card, type: AccountType.everyday),
      Account(id: savings, type: AccountType.savings),
      Account(id: cash, type: AccountType.everyday, isActive: false),
    ],
    snapshots: [
      balance(1000, '12-20 08:00'),
      balance(0, '12-20 08:00', id: 'saved', account: savings),
    ],
    planItems: [...plan]..sort((a, b) => a.id.compareTo(b.id)),
    periods: [initialPeriod('12-20', next: '2027-01-15')],
    scenarios: [
      for (final (i, changes) in scenarios.indexed)
        Scenario(id: 'scenario $i', name: 'Scenario $i', changes: changes),
    ],
  ),
  at('12-20 12:00'),
);

ScenarioLayer _layer(List<PlanItem> plan, List<ScenarioChange> changes) =>
    _feed(plan, [changes]).layers.single;

/// The forecast of the feed in the form of a layer.
List<Object?> _forecast(FeedView feed) => [
  [
    for (final (i, payout) in feed.payouts.indexed)
      {'k': i + 1, ...payout.freeBalance.toJson()},
  ],
  [
    for (final SavingsView(:target, :forecast) in feed.savings)
      {'target': target.toJson(), ...forecast!.toJson()},
  ],
];

List<Object?> _shown(ScenarioLayer layer) => [
  [for (final payout in layer.payouts) payout.toJson()],
  [for (final dates in layer.goalDates) dates.toJson()],
];

/// What is free after the first payouts, usual and cautious.
List<(num, num)> _free(ScenarioLayer layer, [int count = 3]) => [
  for (final LayerPayout(:freeBalance) in layer.payouts.take(count))
    (freeBalance.usual.minor ~/ 100, freeBalance.cautious.minor ~/ 100),
];

Map<String, (String?, String?)> _dates(ScenarioLayer layer) => {
  for (final LayerDates(:target, :usual, :cautious) in layer.goalDates)
    target.itemId ?? 'cushion': (usual?.toString(), cautious?.toString()),
};

void main() {
  final plan = [_schedule, _income];

  test('AC-45: income 0 from a date changes only the layer', () {
    final without = _feed([...plan, _everyday, _rent, _tripItem]);
    final feed = _feed(
      [...plan, _everyday, _rent, _tripItem],
      [
        [_noIncome('2027-02-01')],
        const [],
      ],
    );

    expect({...feed.toJson(), 'layers': <Object?>[]}, without.toJson());

    final [changed, same] = feed.layers;
    expect([changed.scenarioId, changed.name], ['scenario 0', 'Scenario 0']);
    expect(changed.payouts.map((payout) => payout.k), [
      for (var k = 1; k <= 12; k++) k,
    ]);
    expect(_shown(same), _forecast(without));
    expect(_shown(changed), isNot(_forecast(without)));
  });

  group('the layer of', () {
    test('another income', () {
      expect(_free(_layer(plan, const [])), [
        (3000, 2500),
        (5000, 4000),
        (7000, 5500),
      ]);
      expect(_free(_layer(plan, [_noIncome('2027-02-01')])), [
        (3000, 2500),
        (3000, 2500),
        (3000, 2500),
      ]);

      final rate = IncomeChange(
        day('2027-02-01'),
        usual: IncomeRate(
          rate: Decimal.parse('25'),
          hours: Decimal.parse('100'),
          currency: currencies['EUR']!,
        ),
        cautious: IncomeAmount(eur(1000)),
      );
      expect(_free(_layer(plan, [rate])), [
        (3000, 2500),
        (5500, 3500),
        (8000, 4500),
      ]);
    });

    test('an extra expense every period, on the day of its start', () {
      // January 20 is in the period of the first payout.
      expect(_free(_layer(plan, [_course('2027-01-20')])), [
        (2900, 2400),
        (4800, 3800),
        (6700, 5200),
      ]);
      expect(_free(_layer(plan, [_course('2027-02-20')])), [
        (3000, 2500),
        (4900, 3900),
        (6800, 5300),
      ]);
    });

    test('an extra expense once', () {
      final once = _course('2027-02-20', repeat: ExpenseRepeat.once);

      expect(_free(_layer(plan, [once])), [
        (3000, 2500),
        (4900, 3900),
        (6900, 5400),
      ]);

      // January 10 comes again in the period of the last payout.
      final first = _course('2027-01-10', repeat: ExpenseRepeat.once);
      expect(_free(_layer(plan, [first]), 12).last, (24900, 18900));
    });

    test('another amount of a payment, an event and the everyday', () {
      final items = [...plan, _everyday, _rent, _tax];

      // 200 of the rent on January 8 is before the payout, like the everyday.
      expect(_free(_layer(items, const [])), [
        (1600, 1100),
        (3100, 2100),
        (4600, 3100),
      ]);
      expect(_free(_layer(items, [_amountOf('rent', 0, '2027-02-09')])), [
        (1600, 1100),
        (3300, 2300),
        (5000, 3500),
      ]);
      expect(_free(_layer(items, [_amountOf('tax', 50, '2027-01-16')])), [
        (1950, 1450),
        (3450, 2450),
        (4950, 3450),
      ]);
      expect(_free(_layer(items, [_amountOf('everyday', 500, '2027-02-01')])), [
        (1600, 1100),
        (2900, 1900),
        (4200, 2700),
      ]);
    });

    test('another contribution, with the dates of the goals', () {
      final items = [...plan, _tripItem, _cushion];

      final same = _layer(items, const []);
      expect(_free(same), [(2850, 2350), (4700, 3700), (6550, 5050)]);
      expect(_dates(same), {
        'trip': ('2027-03-15', '2027-03-15'),
        'cushion': (null, null),
      });

      final faster = _layer(items, [
        _contribution(_trip, 200, '2027-02-01'),
        _contribution(SavingsTarget.cushion, 500, '2027-02-01'),
      ]);
      expect(_free(faster), [(2850, 2350), (4150, 3150), (5650, 4150)]);
      expect(_dates(faster), {
        'trip': ('2027-02-15', '2027-02-15'),
        'cushion': ('2027-03-15', '2027-03-15'),
      });
    });

    test('no income for a while, with later dates of the goals', () {
      // The everyday spending is more important than the trip.
      final items = [
        ...plan,
        item('everyday', EverydaySpending(eur(1000))),
        _tripItem,
      ];
      final again = IncomeChange(
        day('2027-06-01'),
        usual: IncomeAmount(eur(2000)),
        cautious: IncomeAmount(eur(1500)),
      );

      expect(_dates(_layer(items, const [])), {
        'trip': ('2027-03-15', '2027-03-15'),
      });
      expect(_dates(_layer(items, [_noIncome('2027-02-01'), again])), {
        'trip': ('2027-10-15', null),
      });
    });
  });

  test('the layer is the forecast of the plan with the changes', () {
    final items = [...plan, _everyday, _rent, _tripItem, _tax];
    final changes = [
      // Also in the current period, which "can spend" is for.
      _amountOf('rent', 250, '12-21'),
      _amountOf('everyday', 350, '12-21'),
      _noIncome('2027-03-01'),
      _contribution(_trip, 150, '2027-02-01'),
      // The last one of a day counts.
      _amountOf('tax', 10, '2027-01-02'),
      _amountOf('tax', 500, '2027-01-02'),
      _course('12-25', repeat: ExpenseRepeat.once),
      _course('2027-01-05'),
    ];
    PlanItem with_(PlanItem item, String from, PlanItemData data) => PlanItem(
      id: item.id,
      versions: [
        ...item.made,
        changed(data, from: from),
      ],
    );
    final byHand = [
      _schedule,
      with_(_income, '2027-03-01', _incomeOf(0, 0)),
      with_(_everyday, '12-21', EverydaySpending(eur(350))),
      with_(_rent, '12-21', payment(250)),
      with_(_tripItem, '2027-02-01', _goal(300, 150)),
      with_(
        _tax,
        '2027-01-02',
        YearlyEvent(
          name: 'Tax',
          date: day('2027-01-20'),
          amount: eur(500),
          repeats: true,
        ),
      ),
      item(
        'once',
        YearlyEvent(
          name: 'Course',
          date: day('12-25'),
          amount: eur(100),
          repeats: false,
        ),
        from: '12-25',
      ),
      item(
        'course',
        payment(100, frequency: const EveryPeriod(5), from: day('2027-01-05')),
        from: '2027-01-05',
      ),
    ];

    expect(_shown(_layer(items, changes)), _forecast(_feed(byHand)));
  });

  test('what is planned for later stays, an item starts on its day', () {
    final raised = PlanItem(
      id: 'income',
      versions: [
        added(_incomeOf(2000, 2000), from: '2026-01-01'),
        changed(_incomeOf(3000, 3000), from: '2027-03-01'),
      ],
    );
    expect(_free(_layer([_schedule, raised], [_noIncome('2027-02-01')])), [
      (3000, 3000),
      (3000, 3000),
      (6000, 6000),
    ]);

    final later = item('rent', payment(200), from: '2027-02-20');
    expect(
      _free(_layer([...plan, later], [_amountOf('rent', 100, '2027-01-16')])),
      // From March 8 on, which is of the payout of February.
      [(3000, 2500), (4900, 3900), (6800, 5300)],
    );
  });

  test('AC-108: a change that is not applicable is left out', () {
    PlanItem deleted(PlanItem item, String from) => PlanItem(
      id: item.id,
      versions: [
        ...item.made,
        PlanVersion(
          id: 'deletion',
          kind: PlanVersionKind.deleted,
          effectiveFrom: day(from),
        ),
      ],
    );
    final archived = PlanItem(
      id: 'trip',
      isArchived: true,
      versions: _tripItem.made,
    );

    final moved = PlanItem(
      id: 'rent',
      versions: [
        added(
          MandatoryPayment(
            name: 'Rent',
            amount: eur(200),
            frequency: const EveryPeriod(8),
            accountId: cash,
          ),
          from: '2026-01-01',
        ),
        changed(payment(200), from: '12-25'),
      ],
    );

    const from = '2027-02-01';

    for (final (items, change) in [
      ([...plan, deleted(_rent, from)], _amountOf('rent', 1, from)),
      ([...plan, archived], _contribution(_trip, 1, from)),
      (
        [...plan, _car],
        _contribution(const SavingsTarget.goal('car'), 1, from),
      ),
      (plan, _contribution(SavingsTarget.cushion, 1, from)),
      ([_schedule, deleted(_income, '2027-01-20')], _noIncome(from)),
      ([deleted(_schedule, '2027-01-20'), _income], _course(from)),
      // The account of that day is in the archive.
      ([...plan, moved], _amountOf('rent', 1, '12-21')),
      (
        [
          item('schedule', const IncomeSchedule(day: 15, accountId: cash)),
          _income,
        ],
        _course(from),
      ),
    ]) {
      final once = _course('12-28', repeat: ExpenseRepeat.once);
      final layer = _layer(items, [change, once]);

      expect(layer.notApplicable, [0], reason: '${change.toJson()}');
      expect(layer.payouts, isNotEmpty);
      expect(_shown(layer), _shown(_layer(items, [once])));
    }

    // From the day on which it has moved.
    expect(
      _layer([...plan, moved], [_amountOf('rent', 1, '12-25')]).notApplicable,
      isEmpty,
    );

    // Until its deletion the item is there.
    expect(
      _layer(
        [...plan, deleted(_rent, '2027-03-01')],
        [_amountOf('rent', 1, from)],
      ).notApplicable,
      isEmpty,
    );
  });

  test('sums out of range take nothing from the feed', () {
    final huge = ExtraExpense(
      day('12-25'),
      name: 'Course',
      amount: Money(maxAmountMinor, currencies['EUR']!),
      repeat: ExpenseRepeat.everyPeriod,
    );
    final feed = _feed(plan, [
      [huge, _amountOf('rent', 1, '12-25')],
      const [],
    ]);

    expect(feed.payouts, hasLength(12));
    expect(feed.layers.first.payouts, isEmpty);
    expect(feed.layers.first.notApplicable, [1]);
    expect(feed.layers.last.payouts, hasLength(12));
  });
}
