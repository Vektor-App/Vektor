import 'dart:math';

import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/contribution_policy.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _trip = SavingsTarget.goal('trip');
const _laptop = SavingsTarget.goal('laptop');
const _cushion = SavingsTarget.cushion;

const _accounts = [
  Account(id: card, type: AccountType.everyday),
  Account(id: savings, type: AccountType.savings),
];

final _schedule = item(
  'schedule',
  const IncomeSchedule(day: 15, accountId: card),
);

PlanItem _income(num usual, [num? cautious]) => item(
  'income',
  ExpectedIncome(
    usual: IncomeAmount(eur(usual)),
    cautious: IncomeAmount(eur(cautious ?? usual)),
  ),
);

Goal _byDate(num target, String date) => Goal(
  name: 'Trip',
  accountId: savings,
  kind: GoalKind.byDate,
  target: eur(target),
  date: day(date),
);

Goal _asap(num target, num contribution, {String account = savings}) => Goal(
  name: 'Laptop',
  accountId: account,
  kind: GoalKind.asap,
  target: eur(target),
  contribution: eur(contribution),
);

PlanItem _cushionOf(num size, num contribution) => item(
  'cushion',
  Cushion(accountId: savings, size: eur(size), contribution: eur(contribution)),
);

/// A transfer to the savings account of which only the credit is visible.
Transaction _deposit(String id, String when, Map<SavingsTarget, num> splits) =>
    tx(
      splits.values.reduce((a, b) => a + b),
      when,
      id: id,
      account: savings,
      assignment: ToSavings([
        for (final MapEntry(:key, :value) in splits.entries)
          Split(key, eur(value)),
      ]),
    );

SavingsEvent _event(
  SavingsEventKind kind,
  SavingsTarget target,
  num amount,
  String when, {
  String? transactionId,
}) => SavingsEvent(
  kind: kind,
  target: target,
  amount: eur(amount),
  at: at(when),
  transactionId: transactionId,
);

/// The regular period opened by the payout of January 15, with 1000 on the
/// card. The payouts are on the 15th.
UserState _january({
  List<PlanItem> plan = const [],
  List<Transaction> transactions = const [],
  List<Transfer> transfers = const [],
  List<SavingsEvent> events = const [],
  List<Deviation> deviations = const [],
  List<Money> reserve = const [],
  List<BalanceSnapshot> balances = const [],
  num onCard = 1000,
  num onSavings = 100000,
  String opened = '2027-01-15',
  String? actual,
  String? next = '2027-02-15',
}) => state(
  accounts: _accounts,
  snapshots: [
    balance(onCard, '2027-01-15 08:00'),
    balance(onSavings, '2027-01-15 08:00', id: 'saved', account: savings),
    ...balances,
  ],
  transactions: transactions,
  transfers: transfers,
  savingsEvents: events,
  deviations: deviations,
  reserveEntries: reserve,
  planItems: [_schedule, ...plan],
  payouts: [
    ConfirmedPayout(
      amount: eur(2000),
      id: 'payout',
      dates: (expected: day(opened), actual: day(actual ?? opened)),
    ),
  ],
  periods: [
    PeriodRef(
      id: 'period',
      kind: PeriodKind.regular,
      start: day(actual ?? opened),
      payoutId: 'payout',
      nextExpectedDate: next == null ? null : day(next),
    ),
  ],
);

FeedView _feed(UserState state, [String now = '2027-01-20 12:00']) =>
    FeedBuilder.build(state, at(now));

SavingsView _view(FeedView feed, SavingsTarget target) =>
    feed.savings.singleWhere((view) => view.target == target);

num _eur(Money amount) => amount.minor / 100;

/// The contributions that a payout deducts, by item.
Map<String, num> _contributions(PayoutView payout) => {
  for (final deduction in payout.deductions)
    if (deduction.kind == PayoutDeductionKind.contributions)
      for (final item in deduction.items) item.id: -_eur(item.amount),
};

Map<String, num> _undeposited(FeedView feed) => {
  for (final term in feed.canSpend.terms)
    if (term.kind == CanSpendTermKind.contributions)
      for (final item in term.items) item.id: -_eur(item.amount),
};

List<(SavingsTarget, num)> _undepositedWarnings(FeedView feed) => [
  for (final warning in feed.warnings)
    if (warning case Undeposited(:final target, :final amount))
      (target, _eur(amount)),
];

List<String> _notOnTrack(FeedView feed) => [
  for (final warning in feed.warnings)
    if (warning case NotOnTrack(:final goalId)) goalId,
];

Map<String, num> _setAsideMore(FeedView feed) => {
  for (final warning in feed.warnings)
    if (warning case SetAsideMoreThanBalance(:final accountId, :final amount))
      accountId: _eur(amount),
};

/// What is in the pot that a payout fills, by the date of the payout.
Map<String, num> _marks(FeedView feed) => {
  for (final payout in feed.payouts)
    for (final mark in payout.marks)
      if (mark case GoalReached(:final goalId, :final accumulated))
        '${payout.expectedDate} $goalId': _eur(accumulated)
      else if (mark case CushionFull(:final accumulated))
        '${payout.expectedDate}': _eur(accumulated),
};

void main() {
  group('S-7b: contribution', () {
    test('of a goal by a date, with the payout on the date itself', () {
      for (final (date, payouts, contribution) in [
        ('2027-03-15', 3, 400),
        ('2027-03-14', 2, 600),
      ]) {
        final feed = _feed(
          _january(plan: [_income(2000), item('trip', _byDate(1200, date))]),
        );
        final view = _view(feed, _trip);

        expect(view.payoutsLeft, payouts);
        expect(view.contribution, eur(contribution));
        expect(view.left, eur(contribution));
        expect(_undeposited(feed), {'trip': contribution});
        expect(_undepositedWarnings(feed), [(_trip, contribution)]);
        expect(
          [for (final payout in feed.payouts) _contributions(payout)],
          [
            for (var k = 0; k < 12; k++)
              k < payouts - 1 ? {'trip': contribution} : isEmpty,
          ],
        );
      }
    });

    test('is rounded up, the last one is what is missing', () {
      UserState with_(List<Transaction> deposits) => _january(
        onCard: 433.34,
        plan: [_income(2000), item('trip', _byDate(1000, '2027-03-15'))],
        transactions: deposits,
      );

      final feed = _feed(with_([]), '2027-02-12 12:00');
      expect(_view(feed, _trip).contribution, eur(333.34));
      expect(
        [for (final payout in feed.payouts.take(3)) _contributions(payout)],
        [
          {'trip': 333.33},
          {'trip': 333.33},
          isEmpty,
        ],
      );
      expect(feed.canSpend.untilPayout, eur(100));
      expect(feed.canSpend.perDay(day('2027-02-12')), eur(33.33));

      // After both deposits only the last contribution is left.
      final last = _feed(
        _january(
          opened: '2027-03-15',
          next: '2027-04-15',
          plan: [_income(2000), item('trip', _byDate(1000, '2027-03-15'))],
          transactions: [
            _deposit('first', '2027-01-16', {_trip: 333.34}),
            _deposit('second', '2027-02-16', {_trip: 333.34}),
          ],
        ),
        '2027-03-16 12:00',
      );
      expect(_view(last, _trip).contribution, eur(333.32));
      expect(_view(last, _trip).payoutsLeft, 1);
    });

    test('stops when the goal is reached', () {
      final feed = _feed(
        _january(
          plan: [
            _income(2000),
            item('trip', _byDate(1200, '2027-03-15')),
            item('laptop', _asap(900, 300)),
          ],
          transactions: [
            _deposit('before', '2027-01-10', {_trip: 1250, _laptop: 800}),
          ],
        ),
      );

      final trip = _view(feed, _trip);
      expect((trip.contribution, trip.left), (eur(0), eur(0)));
      expect(trip.accumulated, eur(1250));
      expect(trip.status, SavingsStatus.reached);

      // 100 are missing.
      final laptop = _view(feed, _laptop);
      expect(laptop.contribution, eur(100));
      expect(_undeposited(feed), {'laptop': 100});
      expect(feed.payouts.map(_contributions), everyElement(isEmpty));

      // After the date it is reached too.
      final later = _feed(
        _january(
          opened: '2027-04-15',
          next: '2027-05-15',
          plan: [_income(2000), item('trip', _byDate(1200, '2027-03-15'))],
          transactions: [
            _deposit('before', '2027-01-10', {_trip: 1250}),
          ],
        ),
        '2027-04-20 12:00',
      );
      expect(_view(later, _trip).status, SavingsStatus.reached);
    });

    test('policy', () {
      Money byDate(num target, num accumulated, int payouts) =>
          ContributionPolicy.byDate(eur(target), eur(accumulated), payouts);

      expect(byDate(1000, 0, 3), eur(333.34));
      expect(byDate(1000, 666.68, 1), eur(333.32));
      expect(byDate(0.01, 0, 5), eur(0.01));
      expect(byDate(1200, 1250, 3), eur(0));
      expect(byDate(1200, 0, 0), eur(0));
      expect(ContributionPolicy.asap(eur(300), eur(100)), eur(100));
      expect(ContributionPolicy.asap(eur(300), eur(300)), eur(300));
      expect(ContributionPolicy.asap(eur(300), eur(-50)), eur(0));
    });
  });

  group('a pot that is full before the payout', () {
    test('is not filled by the payout of today', () {
      final full = _january(
        plan: [
          _income(2000),
          item('trip', _asap(300, 100)),
          _cushionOf(3000, 100),
        ],
        transactions: [
          _deposit('before', '2027-01-10', {_trip: 300, _cushion: 3500}),
        ],
      );

      for (final now in ['2027-01-20', '2027-02-15', '2027-02-17']) {
        final feed = _feed(full, '$now 12:00');
        expect(_marks(feed), isEmpty, reason: now);
        expect(_view(feed, _trip).forecast!.usual, day(now), reason: now);
      }
    });

    test('is not filled by the payout after the last contribution', () {
      final last = _january(
        plan: [
          _income(2000),
          item('trip', _asap(300, 100)),
          _cushionOf(3000, 100),
        ],
        transactions: [
          _deposit('before', '2027-01-10', {_trip: 200, _cushion: 2900}),
        ],
      );

      expect(_marks(_feed(last, '2027-02-15 12:00')), isEmpty);
    });

    test('leaves the mark of one that the payout of today fills', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), item('trip', _asap(300, 100))],
          transactions: [
            _deposit('before', '2027-01-10', {_trip: 100}),
          ],
        ),
        '2027-02-15 12:00',
      );

      expect(_marks(feed), {'2027-02-15 trip': 300});
    });
  });

  test('the payouts of a goal far ahead are counted at once', () {
    final plan = [_income(2000), item('trip', _byDate(1200, '9998-12-31'))];
    final watch = Stopwatch()..start();

    for (var i = 0; i < 50; i++) {
      // From January 2027 to December 9998.
      expect(
        _view(_feed(_january(plan: plan)), _trip).payoutsLeft,
        (9998 - 2027) * 12 + 12,
      );
    }

    // The list of them takes more than 10 seconds.
    expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
  });

  group('the current period', () {
    final plan = [
      _income(2000),
      item('trip', _byDate(1200, '2027-03-15')),
      item('laptop', _asap(900, 300)),
      _cushionOf(3000, 250),
    ];

    test('a deposit moves the money, "can spend" stays', () {
      final before = _feed(_january(plan: plan));
      final after = _feed(
        _january(
          plan: plan,
          // Both sides of one transfer.
          transactions: [
            tx(-700, '2027-01-16 10:00', id: 'debit', transferId: 'transfer'),
            tx(
              700,
              '2027-01-17 10:00',
              id: 'credit',
              account: savings,
              transferId: 'transfer',
            ),
          ],
          transfers: [
            Transfer(
              id: 'transfer',
              assignment: ToSavings([
                Split(_trip, eur(400)),
                Split(_laptop, eur(200)),
                Split(_cushion, eur(100)),
              ]),
            ),
          ],
        ),
      );

      expect(before.canSpend.untilPayout, eur(1000 - 400 - 300 - 250));
      expect(_undeposited(before), {
        'trip': 400,
        'laptop': 300,
        'cushion': 250,
      });
      expect(after.canSpend.untilPayout, before.canSpend.untilPayout);
      expect(_undeposited(after), {'laptop': 100, 'cushion': 150});
      expect(_undepositedWarnings(after), [(_cushion, 150), (_laptop, 100)]);

      final trip = _view(after, _trip);
      expect((trip.accumulated, trip.deposited), (eur(400), eur(400)));
      // Fixed when the period opened.
      expect((trip.contribution, trip.left), (eur(400), eur(0)));
      expect(
        after.payouts.first.freeBalance.usual,
        before.payouts.first.freeBalance.usual,
      );

      final laptop = after.canSpend.terms
          .singleWhere((term) => term.kind == CanSpendTermKind.contributions)
          .items
          .singleWhere((item) => item.id == 'laptop');
      expect((laptop.planned, laptop.spent), (eur(300), eur(200)));
    });

    test('a deposit above the contribution is not below 0', () {
      final feed = _feed(
        _january(
          plan: plan,
          transactions: [
            _deposit('more', '2027-01-16', {_trip: 500}),
          ],
        ),
      );

      expect(_view(feed, _trip).left, eur(0));
      expect(_undeposited(feed), {'laptop': 300, 'cushion': 250});
      // 700 are missing on two payouts.
      expect(_contributions(feed.payouts.first)['trip'], 350);
    });

    test('a deposit before the period is not of this period', () {
      final feed = _feed(
        _january(
          plan: plan,
          transactions: [
            _deposit('before', '2027-01-14', {_trip: 300}),
          ],
        ),
      );
      final trip = _view(feed, _trip);

      expect((trip.accumulated, trip.deposited), (eur(300), eur(0)));
      expect((trip.contribution, trip.left), (eur(300), eur(300)));
    });

    test('a transfer around the payout is of the day of its debit', () {
      final feed = _feed(
        _january(
          plan: plan,
          transactions: [
            tx(-300, '2027-01-14 10:00', id: 'debit', transferId: 'transfer'),
            tx(
              300,
              '2027-01-16 10:00',
              id: 'credit',
              account: savings,
              transferId: 'transfer',
            ),
          ],
          transfers: [
            Transfer(
              id: 'transfer',
              assignment: ToSavings([Split(_trip, eur(300))]),
            ),
          ],
        ),
      );

      expect(_view(feed, _trip).deposited, eur(0));
      expect(_view(feed, _trip).accumulated, eur(300));
    });

    test('what does not count adds nothing', () {
      final feed = _feed(
        _january(
          plan: plan,
          transactions: [
            tx(
              300,
              '2027-01-16',
              account: savings,
              isDeleted: true,
              assignment: ToSavings([Split(_trip, eur(300))]),
            ),
            tx(
              200,
              '2027-01-16',
              id: 'own',
              account: savings,
              assignment: const OwnTransfer(),
            ),
          ],
        ),
      );

      expect(_view(feed, _trip).accumulated, eur(0));
    });

    test('the initial period has no contributions', () {
      final feed = FeedBuilder.build(
        state(
          accounts: _accounts,
          snapshots: [balance(1000, '2027-01-15 08:00')],
          transactions: [
            _deposit('own', '2027-01-16', {_trip: 200}),
          ],
          planItems: [_schedule, ...plan],
          periods: [initialPeriod('2027-01-15', next: '2027-02-15')],
        ),
        at('2027-01-20 12:00'),
      );
      final trip = _view(feed, _trip);

      expect(feed.canSpend.untilPayout, eur(1000));
      expect(_undeposited(feed), isEmpty);
      expect(_undepositedWarnings(feed), isEmpty);
      expect((trip.contribution, trip.left), (eur(0), eur(0)));
      expect((trip.accumulated, trip.deposited), (eur(200), eur(200)));
      // February and March.
      expect(trip.payoutsLeft, 2);
      expect(_contributions(feed.payouts.first)['trip'], 500);
    });

    test('a deviation changes this period only', () {
      Deviation of(String itemId, DeviationChange change, [String? period]) =>
          Deviation(
            id: 'deviation',
            periodId: period ?? 'period',
            item: ItemRef(itemId),
            change: change,
          );
      final feed = _feed(
        _january(
          plan: plan,
          deviations: [
            of('trip', const Skip()),
            of('laptop', SetAmount(eur(50))),
            of('cushion', ExtraContribution(eur(200))),
            of('cushion', const Skip(), 'closed'),
          ],
        ),
      );

      expect(_undeposited(feed), {'laptop': 50, 'cushion': 450});
      // The app says what comes back.
      expect(
        {
          for (final view in feed.savings)
            view.itemId: (view.contribution, view.planned),
        },
        {
          'trip': (eur(0), eur(400)),
          'laptop': (eur(50), eur(300)),
          'cushion': (eur(450), eur(250)),
        },
      );
      expect(_contributions(feed.payouts.first), {
        // It is caught up (AC-26), the others are not (AC-25).
        'trip': 600,
        'laptop': 300,
        'cushion': 250,
      });
    });

    test('money that came from another pot leaves less to deposit', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), item('laptop', _asap(900, 300))],
          events: [
            _event(SavingsEventKind.move, _laptop, 800, '2027-01-16 10:00'),
          ],
        ),
      );
      final laptop = _view(feed, _laptop);

      expect((laptop.accumulated, laptop.deposited), (eur(800), eur(0)));
      expect((laptop.contribution, laptop.left), (eur(300), eur(100)));
    });

    test('a deleted transfer after a spend leaves 0, not less', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), item('laptop', _asap(900, 300))],
          events: [
            _event(SavingsEventKind.spent, _laptop, -200, '2027-01-10 10:00'),
          ],
        ),
      );
      final laptop = _view(feed, _laptop);

      expect((laptop.accumulated, laptop.contribution), (eur(0), eur(300)));
      expect(laptop.forecast!.usual, day('2027-03-15'));
    });

    test('S-7: what was there at the start is not a contribution', () {
      FeedView with_(List<SavingsEvent> events) => _feed(
        _january(
          plan: [
            _income(2000),
            item('trip', _byDate(1200, '2027-04-15')),
            _cushionOf(3000, 100),
          ],
          events: events,
        ),
      );
      final feed = with_([
        _event(SavingsEventKind.opening, _trip, 400, '2027-01-20 11:00'),
        _event(SavingsEventKind.opening, _cushion, 500, '2027-01-20 11:00'),
      ]);
      final trip = _view(feed, _trip);

      // As if it had been there before the period: 800 for four payouts.
      expect((trip.accumulated, trip.contribution), (eur(400), eur(200)));
      expect((trip.deposited, trip.left), (eur(0), eur(200)));

      // Nothing of it is taken from "can spend".
      final cushion = _view(feed, _cushion);
      expect((cushion.accumulated, cushion.left), (eur(500), eur(100)));
      expect(feed.canSpend.untilPayout, eur(700));
      expect(with_(const []).canSpend.untilPayout, eur(600));
    });

    test('a spend does not change the contribution, the next ones do', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), item('trip', _byDate(1200, '2027-03-15'))],
          transactions: [
            _deposit('before', '2027-01-10', {_trip: 600}),
          ],
          events: [
            _event(SavingsEventKind.spent, _trip, -100, '2027-01-18 10:00'),
          ],
        ),
      );
      final trip = _view(feed, _trip);

      expect(trip.accumulated, eur(500));
      expect((trip.contribution, trip.left), (eur(200), eur(200)));
      expect(_contributions(feed.payouts.first)['trip'], 250);
    });
  });

  group('statuses', () {
    test('S-7c: a goal is not on track', () {
      // 1800 of the cautious income, 1730 are for what ranks higher.
      UserState with_(num everyday, [List<PlanItem> more = const []]) =>
          _january(
            onCard: 50000,
            plan: [
              _income(2400, 1800),
              item('everyday', EverydaySpending(eur(everyday))),
              item('trip', _byDate(450, '2027-04-15')),
              ...more,
            ],
          );

      final feed = _feed(with_(1730));
      final trip = _view(feed, _trip);
      expect(trip.contribution, eur(112.50));
      expect(trip.status, SavingsStatus.notOnTrack);
      expect(_notOnTrack(feed), ['trip']);
      // The date and the amount stay.
      expect((trip.date, trip.size), (day('2027-04-15'), eur(450)));

      final ContributionShortfall(:payout, :left, :contribution) =
          trip.shortfall!;
      expect(payout, day('2027-02-15'));
      expect((left, contribution), (eur(70), eur(112.50)));

      // Exactly enough.
      final enough = _feed(with_(1687.50));
      expect(_view(enough, _trip).status, SavingsStatus.building);
      expect(_notOnTrack(enough), isEmpty);

      // Nothing is left: not below 0.
      expect(_view(_feed(with_(1900)), _trip).shortfall!.left, eur(0));

      // One payout is enough, here the last one.
      final once = _feed(
        with_(1000, [
          item(
            'rent',
            payment(900, frequency: SpecificDates([day('2027-04-20')])),
          ),
        ]),
      );
      expect(_view(once, _trip).shortfall!.payout, day('2027-04-15'));

      // After the date of the goal it does not matter.
      final later = _feed(
        with_(1000, [
          item(
            'rent',
            payment(900, frequency: SpecificDates([day('2027-05-20')])),
          ),
        ]),
      );
      expect(_view(later, _trip).shortfall, isNull);
    });

    test('S-7c: priorities decide which of two goals is short', () {
      List<String> short(List<PriorityRef> order) => _notOnTrack(
        _feed(
          _january(
            plan: [
              _income(1000),
              item('everyday', EverydaySpending(eur(700))),
              item('trip', _byDate(800, '2027-04-15')),
              item('house', _byDate(800, '2027-04-15')),
              item('order', Priorities(order)),
            ],
          ),
        ),
      );
      const trip = PriorityRef.goal('trip');
      const house = PriorityRef.goal('house');

      // 300 are left for 200 and 200.
      expect(short([PriorityRef.everyday, trip, house]), ['house']);
      expect(short([PriorityRef.everyday, house, trip]), ['trip']);
      expect(short([trip, house, PriorityRef.everyday]), isEmpty);
      // What is not in the order comes after it.
      expect(short([PriorityRef.everyday, house]), ['trip']);
      expect(short([trip]), ['house']);
      // A goal that is no longer there.
      expect(short([PriorityRef.goal('gone'), PriorityRef.everyday, trip]), [
        'house',
      ]);
    });

    test('deadline passed: no contribution until a new date', () {
      UserState after(PlanItem trip) => _january(
        opened: '2027-04-15',
        next: '2027-05-15',
        plan: [_income(2000), trip],
        transactions: [
          _deposit('before', '2027-02-10', {_trip: 800}),
        ],
      );

      final feed = _feed(
        after(item('trip', _byDate(1200, '2027-04-14'))),
        '2027-04-20 12:00',
      );
      final trip = _view(feed, _trip);
      expect(trip.status, SavingsStatus.deadlinePassed);
      expect((trip.accumulated, trip.size), (eur(800), eur(1200)));
      expect((trip.contribution, trip.payoutsLeft), (eur(0), 0));
      expect(feed.payouts.map(_contributions), everyElement(isEmpty));
      expect(_notOnTrack(feed), isEmpty);

      final moved = _feed(
        after(
          PlanItem(
            id: 'trip',
            versions: [
              added(_byDate(1200, '2027-04-14'), from: '01-01'),
              changed(_byDate(1200, '2027-05-15'), from: '2027-04-18'),
            ],
          ),
        ),
        '2027-04-20 12:00',
      );
      expect(_view(moved, _trip).status, SavingsStatus.building);
      expect(_view(moved, _trip).contribution, eur(200));
    });

    test('the last payout counts when it is late', () {
      final goal = item('trip', _byDate(1200, '2027-02-20'));

      // Expected on the 15th, not confirmed on the 25th.
      final waiting = _feed(
        _january(plan: [_income(2000), goal]),
        '2027-02-25 12:00',
      );
      expect(_view(waiting, _trip).payoutsLeft, 2);
      expect(_view(waiting, _trip).status, SavingsStatus.building);
      expect(_contributions(waiting.payouts.first), {'trip': 600});

      // It came on the 25th.
      final late = _feed(
        _january(
          opened: '2027-02-15',
          actual: '2027-02-25',
          next: '2027-03-15',
          plan: [_income(2000), goal],
        ),
        '2027-02-26 12:00',
      );
      expect(_view(late, _trip).contribution, eur(1200));
      expect(_view(late, _trip).status, SavingsStatus.building);
    });

    test('before the first payout no deadline has passed', () {
      FeedView with_({String? next}) => FeedBuilder.build(
        state(
          accounts: _accounts,
          snapshots: [balance(1000, '2027-01-15 08:00')],
          planItems: [
            if (next != null) _schedule,
            _income(2000),
            item('trip', _byDate(1200, '2027-02-10')),
          ],
          periods: [initialPeriod('2027-01-15', next: next)],
        ),
        at('2027-01-20 12:00'),
      );

      // No payout comes before the date.
      expect(
        _view(with_(next: '2027-02-15'), _trip).status,
        SavingsStatus.notOnTrack,
      );
      expect(_notOnTrack(with_(next: '2027-02-15')), ['trip']);
      expect(_view(with_(next: '2027-02-15'), _trip).shortfall, isNull);
      // The payouts are not known yet.
      expect(_view(with_(), _trip).status, SavingsStatus.building);
      expect(_view(with_(), _trip).forecast, isNull);
    });

    test('S-7f: cushion full', () {
      FeedView with_(num before, {num deposited = 0}) => _feed(
        _january(
          plan: [_income(2000), _cushionOf(3000, 250)],
          transactions: [
            _deposit('before', '2027-01-10', {_cushion: before}),
            if (deposited > 0)
              _deposit('now', '2027-01-16', {_cushion: deposited}),
          ],
        ),
      );

      final full = with_(3000);
      expect(_view(full, _cushion).status, SavingsStatus.full);
      expect(_view(full, _cushion).contribution, eur(250));
      expect(_undeposited(full), {'cushion': 250});
      expect(full.payouts.map(_contributions), everyElement({'cushion': 250}));
      expect(_marks(full), isEmpty);

      final more = with_(3000, deposited: 250);
      expect(_view(more, _cushion).accumulated, eur(3250));
      expect(_view(more, _cushion).status, SavingsStatus.full);

      final building = with_(2400);
      expect(_view(building, _cushion).status, SavingsStatus.building);
      // 2650 in this period, 2900, 3150.
      expect(_view(building, _cushion).forecast!.usual, day('2027-03-15'));
      expect(_marks(building), {'2027-03-15': 3150});
    });

    test('the cushion recovers after a withdrawal', () {
      SavingsView with_(List<SavingsEvent> events, {num deposited = 0}) =>
          _view(
            _feed(
              _january(
                plan: [_income(2000), _cushionOf(3000, 250)],
                transactions: [
                  _deposit('before', '2027-01-10', {_cushion: 3150}),
                  if (deposited > 0)
                    _deposit('now', '2027-01-19', {_cushion: deposited}),
                ],
                events: events,
              ),
            ),
            _cushion,
          );
      final withdrawal = _event(
        SavingsEventKind.withdrawal,
        _cushion,
        -500,
        '2027-01-18 10:00',
        transactionId: 'gearbox',
      );

      final after = with_([withdrawal]);
      expect(after.accumulated, eur(2650));
      expect(after.status, SavingsStatus.recovering);
      expect(after.contribution, eur(250));
      expect(after.forecast!.usual, day('2027-02-15'));

      expect(with_([withdrawal], deposited: 350).status, SavingsStatus.full);

      final cancelled = with_([
        withdrawal,
        _event(
          SavingsEventKind.cancel,
          _cushion,
          500,
          '2027-01-19 10:00',
          transactionId: 'gearbox',
        ),
      ]);
      expect(cancelled.accumulated, eur(3150));
      expect(cancelled.status, SavingsStatus.full);
    });

    test('a cancelled withdrawal leaves no trace in the status', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), _cushionOf(3000, 250)],
          transactions: [
            _deposit('before', '2027-01-10', {_cushion: 1000}),
          ],
          events: [
            for (final (kind, amount) in [
              (SavingsEventKind.withdrawal, -500),
              (SavingsEventKind.cancel, 500),
            ])
              _event(
                kind,
                _cushion,
                amount,
                '2027-01-18 10:00',
                transactionId: 'gearbox',
              ),
          ],
        ),
      );

      expect(_view(feed, _cushion).status, SavingsStatus.building);
    });

    test('an archived goal is not there, a later one is', () {
      final feed = _feed(
        _january(
          plan: [
            _income(2000),
            PlanItem(
              id: 'trip',
              isArchived: true,
              versions: [added(_byDate(1200, '2027-03-15'), from: '01-01')],
            ),
            item('laptop', _asap(900, 300), from: '2027-03-01'),
          ],
          transactions: [
            _deposit('before', '2027-01-10', {_trip: 300}),
          ],
        ),
      );

      final laptop = feed.savings.single;
      expect(laptop.target, _laptop);
      expect((laptop.contribution, laptop.left), (eur(0), eur(0)));
      expect(laptop.forecast!.usual, day('2027-05-15'));
      expect(
        [for (final payout in feed.payouts.take(5)) _contributions(payout)],
        [
          isEmpty,
          {'laptop': 300},
          {'laptop': 300},
          {'laptop': 300},
          isEmpty,
        ],
      );
    });

    test('a goal that is deleted from a date has no contribution after it', () {
      final feed = _feed(
        _january(
          plan: [
            _income(2000),
            PlanItem(
              id: 'laptop',
              versions: [
                added(_asap(900, 100), from: '01-01'),
                PlanVersion(
                  id: 'end',
                  kind: PlanVersionKind.deleted,
                  effectiveFrom: day('2027-03-01'),
                ),
              ],
            ),
          ],
        ),
      );

      expect(
        [for (final payout in feed.payouts.take(2)) _contributions(payout)],
        [
          {'laptop': 100},
          isEmpty,
        ],
      );
      expect(_view(feed, _laptop).forecast!.usual, isNull);
    });
  });

  group('S-7e: dates', () {
    test('of an asap goal, usual and cautious', () {
      FeedView with_(num cautious, {num onCard = 1000, num target = 900}) =>
          _feed(
            _january(
              onCard: onCard,
              plan: [
                _income(2000, cautious),
                item('everyday', EverydaySpending(eur(1500))),
                item('laptop', _asap(target, 100)),
              ],
              transactions: [
                _deposit('now', '2027-01-16', {_laptop: 100}),
              ],
            ),
          );
      // 800 are missing: eight payouts.
      final enough = _view(with_(1600, onCard: 1500), _laptop).forecast!;
      expect(enough.usual, day('2027-09-15'));
      expect(enough.cautious, day('2027-09-15'));

      // 50 of each cautious payout are left.
      final slower = _view(with_(1550, onCard: 1500), _laptop).forecast!;
      expect(slower.usual, day('2027-09-15'));
      expect(slower.cautious, isNull);

      // What is free already pays too.
      final helped = _view(with_(1550, onCard: 1700), _laptop).forecast!;
      expect(helped.cautious, day('2028-01-15'));

      // "Not earlier than in 12 payouts", usual too.
      final far = with_(1600, target: 1500);
      expect(_view(far, _laptop).forecast!.usual, isNull);
      expect(_marks(far), isEmpty);
      final twelfth = with_(1600, onCard: 1500, target: 1300);
      expect(_view(twelfth, _laptop).forecast!.usual, day('2028-01-15'));

      expect(_marks(with_(1600, onCard: 1500)), {'2027-09-15 laptop': 900});
    });

    test('the contribution of this period can be the last one', () {
      final feed = _feed(
        _january(plan: [_income(2000), item('laptop', _asap(300, 300))]),
      );

      final ForecastDates(:usual, :cautious) = _view(feed, _laptop).forecast!;
      expect((usual, cautious), (day('2027-01-20'), day('2027-01-20')));
      expect(_marks(feed), isEmpty);
    });

    test('the more important pot gets the scarce money', () {
      List<String?> dates(List<PriorityRef> order) {
        final feed = _feed(
          _january(
            onCard: 1000,
            plan: [
              _income(1000, 900),
              item('everyday', EverydaySpending(eur(800))),
              item('laptop', _asap(400, 100)),
              _cushionOf(400, 100),
              item('order', Priorities(order)),
            ],
          ),
        );

        return [
          for (final target in [_laptop, _cushion])
            _view(feed, target).forecast!.cautious?.toString(),
        ];
      }

      const laptop = PriorityRef.goal('laptop');
      // Before the everyday spending, both get their contributions.
      expect(dates([laptop, PriorityRef.cushion]), [
        '2027-04-15',
        '2027-04-15',
      ]);
      // After it, 100 of each cautious payout are left for two contributions:
      // the second pot gets them when the first one is reached.
      expect(dates([PriorityRef.everyday, laptop, PriorityRef.cushion]), [
        '2027-04-15',
        '2027-07-15',
      ]);
      expect(dates([PriorityRef.everyday, PriorityRef.cushion, laptop]), [
        null,
        '2027-04-15',
      ]);
    });

    test('a larger amount from a payout on moves the date', () {
      FeedView with_(String from, num onStart) => _feed(
        _january(
          plan: [
            _income(2000),
            PlanItem(
              id: 'laptop',
              versions: [
                added(_asap(300, 100), from: '2027-01-01'),
                changed(_asap(500, 100), from: from),
              ],
            ),
          ],
          events: [
            _event(SavingsEventKind.move, _laptop, onStart, '2027-01-01 10:00'),
          ],
        ),
      );

      // It has 300 today, and needs 200 more from the payout on.
      final full = with_('2027-02-15', 300);
      expect(_view(full, _laptop).forecast!.usual, day('2027-03-15'));
      expect(_marks(full), {'2027-03-15 laptop': 500});

      // It gets to 300 on February 15, before the change.
      final later = with_('2027-04-15', 100);
      expect(_view(later, _laptop).forecast!.usual, day('2027-05-15'));
      expect(_marks(later), containsPair('2027-05-15 laptop', 500));
    });

    test('on February 29 and with the last day of a month', () {
      final feed = FeedBuilder.build(
        state(
          accounts: _accounts,
          snapshots: [balance(1000, '2027-12-31 08:00')],
          planItems: [
            item('schedule', const IncomeSchedule(day: 31, accountId: card)),
            _income(2000),
            item('trip', _byDate(900, '2028-02-29')),
          ],
          payouts: [
            ConfirmedPayout(
              amount: eur(2000),
              id: 'payout',
              dates: (expected: day('2027-12-31'), actual: day('2027-12-31')),
            ),
          ],
          periods: [
            PeriodRef(
              id: 'period',
              kind: PeriodKind.regular,
              start: day('2027-12-31'),
              payoutId: 'payout',
              nextExpectedDate: day('2028-01-31'),
            ),
          ],
        ),
        at('2028-01-05 12:00'),
      );

      // December 31, January 31 and February 29.
      expect(_view(feed, _trip).payoutsLeft, 3);
      expect(_view(feed, _trip).contribution, eur(300));
      expect(_marks(feed), {'2028-02-29 trip': 900});
    });

    test('of a goal far beyond the forecast', () {
      final feed = _feed(
        _january(
          plan: [_income(2000), item('trip', _byDate(1200, '2036-12-31'))],
        ),
      );
      final trip = _view(feed, _trip);

      // Ten years.
      expect((trip.payoutsLeft, trip.contribution), (120, eur(10)));
      expect(feed.payouts.map(_contributions), everyElement({'trip': 10}));
      expect(trip.forecast!.usual, isNull);
      expect(trip.status, SavingsStatus.building);
    });

    test('without payouts there is no forecast', () {
      final feed = _feed(_january(plan: [item('laptop', _asap(900, 300))]));

      expect(feed.payouts, isEmpty);
      expect(_view(feed, _laptop).forecast, isNull);
      expect(_undeposited(feed), {'laptop': 300});
    });

    test('a contribution planned for later applies from its payout', () {
      final feed = _feed(
        _january(
          plan: [
            _income(2000),
            PlanItem(
              id: 'cushion',
              versions: [
                for (final (index, contribution) in [250, 0, 100].indexed)
                  (index == 0 ? added : changed)(
                    Cushion(
                      accountId: savings,
                      size: eur(3000),
                      contribution: eur(contribution),
                    ),
                    from: '2027-0${index + 1}-01',
                  ),
              ],
            ),
          ],
        ),
      );

      expect(_undeposited(feed), {'cushion': 250});
      expect(
        [for (final payout in feed.payouts.take(3)) _contributions(payout)],
        [
          isEmpty,
          {'cushion': 100},
          {'cushion': 100},
        ],
      );
    });
  });

  group('S-7i: set aside more than is in the account', () {
    final plan = [
      _income(2000),
      item('laptop', _asap(5000, 100)),
      _cushionOf(3000, 100),
    ];

    test('counts all pots of the account', () {
      num? more(num onSavings) => _setAsideMore(
        _feed(
          _january(
            onSavings: onSavings,
            plan: plan,
            transactions: [
              _deposit('a', '2027-01-10', {_laptop: 400}),
              _deposit('b', '2027-01-10', {_cushion: 300}),
            ],
          ),
        ),
      )[savings];

      expect(more(500), 200);
      expect(more(700), isNull);
      expect(more(-50), 750);
    });

    test('nothing is set aside: no warning, whatever the balance', () {
      expect(
        _setAsideMore(_feed(_january(onSavings: -50, plan: plan))),
        isEmpty,
      );
    });

    test('the reserve is on its account', () {
      final feed = _feed(
        _january(
          onCard: 60,
          plan: [_income(2000), item('line', PeopleLine(eur(300)))],
          reserve: [eur(80)],
        ),
      );

      expect(_setAsideMore(feed), {card: 20});
    });

    test('a transfer that the savings account does not show yet', () {
      Map<String, num> more({
        String when = '2027-01-16 10:00',
        List<BalanceSnapshot> balances = const [],
      }) => _setAsideMore(
        _feed(
          _january(
            onSavings: 0,
            plan: plan,
            balances: balances,
            transactions: [
              tx(
                -100,
                when,
                assignment: ToSavings([Split(_cushion, eur(100))]),
              ),
            ],
          ),
        ),
      );

      expect(more(), isEmpty);
      // On the day of the balance it is not known which was first.
      expect(more(when: '2027-01-15 07:00'), isEmpty);
      expect(more(when: '2027-01-14 10:00'), {savings: 100});
      expect(
        more(
          balances: [
            balance(0, '2027-01-18 10:00', id: 'new', account: savings),
          ],
        ),
        {savings: 100},
      );
    });

    test('a transfer that the savings account shows is in its balance', () {
      final feed = _feed(
        _january(
          onSavings: 300,
          plan: plan,
          transactions: [
            _deposit('before', '2027-01-10', {_laptop: 400}),
            _deposit('after', '2027-01-16', {_cushion: 100}),
          ],
        ),
      );

      expect(_setAsideMore(feed), {savings: 100});
    });

    test('an account without a balance is not compared', () {
      final feed = FeedBuilder.build(
        state(
          accounts: _accounts,
          transactions: [
            _deposit('a', '2027-01-10', {_laptop: 400}),
          ],
          planItems: [_schedule, ...plan],
          periods: [initialPeriod('2027-01-05', next: '2027-01-15')],
        ),
        at('2027-01-12 12:00'),
      );

      expect(_setAsideMore(feed), isEmpty);
    });
  });

  test('hint: the cushion is for three periods', () {
    Money? hint(List<PlanItem> plan) =>
        _feed(_january(plan: plan)).hints.cushionSize;

    expect(hint([]), isNull);
    expect(
      hint([
        item('rent', payment(500)),
        item('everyday', EverydaySpending(eur(900))),
        item('line', PeopleLine(eur(300))),
        // Not in it: an event and a contribution.
        _cushionOf(1000, 100),
      ]),
      eur(3 * (500 + 900 + 300)),
    );
    // Twelve times a year on every day of a month.
    for (final dayOfMonth in [1, 31]) {
      expect(
        hint([item('gym', payment(40, frequency: EveryPeriod(dayOfMonth)))]),
        eur(120),
      );
    }
    // A quarter of a yearly payment.
    expect(
      hint([
        item(
          'tax',
          payment(1000.01, frequency: const OnceAYear(month: 6, day: 10)),
        ),
      ]),
      eur(250.01),
    );
    // Every third period, whatever the month.
    expect(
      hint([
        item(
          'water',
          payment(
            90,
            frequency: const EveryNPeriods(periods: 3, day: 31),
            from: day('2026-02-01'),
          ),
        ),
      ]),
      eur(90),
    );
  });

  test('random plans: the numbers of the feed agree', () {
    final random = Random(33);
    num amount(int max) => random.nextInt(max * 100) / 100;

    for (var i = 0; i < 300; i++) {
      final targets = [_trip, _laptop, _cushion];
      final deposits = [
        for (var n = 0; n < random.nextInt(5); n++)
          _deposit(
            'd$n',
            '2027-01-${10 + random.nextInt(10)}',
            {
              for (final target in targets.where((_) => random.nextBool()))
                target: amount(400) + 0.01,
              if (n == 0) targets.first: 1,
            }..putIfAbsent(_cushion, () => 0.01),
          ),
      ];
      final order = [
        PriorityRef.payments,
        PriorityRef.everyday,
        PriorityRef.cushion,
        const PriorityRef.goal('trip'),
        const PriorityRef.goal('laptop'),
      ]..shuffle(random);
      final usual = amount(3000);
      final date = '2027-0${1 + random.nextInt(9)}-${10 + random.nextInt(19)}';
      UserState with_(List<PlanItem> pots) => _january(
        onCard: amount(3000),
        plan: [
          _income(usual, usual * 0.75),
          item('everyday', EverydaySpending(eur(900))),
          item('rent', payment(300)),
          ...pots,
        ],
        transactions: deposits,
      );
      final pots = [
        item('trip', _byDate(amount(3000) + 1, date)),
        item('laptop', _asap(amount(3000) + 1, amount(300) + 1)),
        _cushionOf(amount(3000) + 1, amount(300)),
        item('order', Priorities(order.take(random.nextInt(6)).toList())),
      ];
      final feed = _feed(with_(pots));
      final reason = 'plan $i';

      // Each number is the sum of what the feed shows.
      expect(
        feed.canSpend.untilPayout,
        feed.canSpend.terms.fold(eur(0), (sum, term) => sum + term.amount),
        reason: reason,
      );
      var free = feed.canSpend.untilPayout - feed.current.everydayLeft!;
      final saved = {
        for (final view in feed.savings)
          view.itemId: view.accumulated + view.left,
      };

      for (final payout in feed.payouts) {
        free = payout.deductions.fold(
          free + payout.income.usual,
          (sum, deduction) => sum + deduction.amount,
        );
        expect(payout.freeBalance.usual, free, reason: reason);

        for (final MapEntry(:key, :value) in _contributions(payout).entries) {
          expect(value, greaterThan(0), reason: reason);
          saved[key] = saved[key]! + eur(value);
        }
      }

      for (final view in feed.savings) {
        final SavingsView(:itemId, :size, :status, :forecast, :shortfall) =
            view;
        final end = saved[itemId]!;

        expect(view.left.isNegative, isFalse, reason: reason);
        expect(
          status == SavingsStatus.notOnTrack,
          _notOnTrack(feed).contains(itemId),
          reason: reason,
        );
        // A goal never gets more than is missing by the plan.
        if (view.target != _cushion && view.accumulated.minor < size.minor) {
          expect(end.minor, lessThanOrEqualTo(size.minor), reason: reason);
        }
        // The cautious date is never earlier.
        if (forecast!.cautious case final cautious?) {
          expect(
            forecast.usual!.compareTo(cautious),
            lessThanOrEqualTo(0),
            reason: reason,
          );
        }
        if (shortfall != null) {
          expect(
            shortfall.contribution.minor,
            greaterThan(shortfall.left.minor),
            reason: reason,
          );
        }
        // The plan brings a goal "by a date" to its amount in time.
        if (view.date case final date?
            when view.payoutsLeft! > 0 && !end.isNegative) {
          expect(end.minor, greaterThanOrEqualTo(size.minor), reason: reason);
          expect(feed.payouts.last.expectedDate.compareTo(date), isPositive);
        }
      }
    }
  });

  group('S-7g: what a rule has set aside', () {
    List<(String, SavingsTarget, num)> byRule(
      String? applied, {
      String made = '2027-01-10',
    }) => [
      for (final warning in _feed(
        _january(
          plan: [_income(1000), item('trip', _byDate(4000, '2027-05-01'))],
          transactions: [
            tx(500, made, id: 'credit', account: savings, transferId: 't'),
            tx(-500, made, id: 'debit', transferId: 't'),
          ],
          transfers: [
            Transfer(
              id: 't',
              debitId: 'debit',
              creditId: 'credit',
              assignment: ToSavings([
                Split(_trip, eur(300)),
                Split(_cushion, eur(200)),
              ]),
              ruleAppliedAt: applied == null ? null : at(applied),
            ),
          ],
        ),
      ).warnings)
        if (warning case SetAsideByRule(
          :final transactionId,
          :final target,
          :final amount,
        ))
          (transactionId, target, _eur(amount)),
    ];

    test('is shown for each part, once', () {
      final [(first, goal, trip), (second, other, cushion)] = byRule(
        '2027-01-16 10:00',
      );

      expect([goal, trip, other, cushion], [_trip, 300, _cushion, 200]);
      expect({first, second}, hasLength(1));
      expect(['credit', 'debit'], contains(first));
    });

    test('is by the moment of the rule, not by the transaction', () {
      // The period is from January 15.
      expect(byRule('2027-01-15 00:00'), hasLength(2));
      expect(byRule('2027-01-14 23:59', made: '2027-01-16'), isEmpty);
    });

    test('is not shown when the user has set it aside', () {
      expect(byRule(null), isEmpty);
    });
  });

  test('a withdrawal again after a cancelled one makes it recover', () {
    SavingsStatus status(List<(SavingsEventKind, num)> events) => _view(
      _feed(
        _january(
          plan: [_cushionOf(3150, 350)],
          transactions: [
            _deposit('old', '2027-01-10', {_cushion: 3150}),
          ],
          events: [
            for (final (i, (kind, amount)) in events.indexed)
              _event(
                kind,
                _cushion,
                amount,
                '2027-01-${16 + i} 10:00',
                transactionId: 'doctor',
              ),
          ],
        ),
        '2027-01-20 12:00',
      ),
      _cushion,
    ).status;
    const spent = (SavingsEventKind.withdrawal, -500);
    const cancelled = (SavingsEventKind.cancel, 500);

    expect(status([spent]), SavingsStatus.recovering);
    expect(status([spent, cancelled]), isNot(SavingsStatus.recovering));
    expect(status([spent, cancelled, spent]), SavingsStatus.recovering);
  });
}
