import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _income = 'income';
const _everyday = 'everyday';
const _rent = 'rent';

final _schedule = item(
  'schedule',
  const IncomeSchedule(day: 15, accountId: card),
);

ExpectedIncome _expected(num usual, num cautious) => ExpectedIncome(
  usual: IncomeAmount(eur(usual)),
  cautious: IncomeAmount(eur(cautious)),
);

PlanItem _everydayOf(num amount) =>
    item(_everyday, EverydaySpending(eur(amount)));

MandatoryPayment _once(num amount, String date) =>
    payment(amount, frequency: SpecificDates([day(date)]));

/// The initial period from December 3 to the payout of the 15th, with 1000 on
/// the card.
UserState _december({
  List<BalanceSnapshot> more = const [],
  List<Transaction> transactions = const [],
  PlanItem? schedule,
  required List<PlanItem> plan,
  List<ItemMark> marks = const [],
  String? next = '12-15',
}) => state(
  snapshots: [balance(1000, '12-03 10:00'), ...more],
  transactions: transactions,
  planItems: [schedule ?? _schedule, ...plan],
  periods: [initialPeriod('12-03', next: next)],
  itemMarks: marks,
);

List<PayoutView> _payouts(UserState state, [String now = '12-10 12:00']) =>
    FeedBuilder.build(state, at(now)).payouts;

/// "Usual / cautious" of each payout, in euros.
List<String> _free(List<PayoutView> payouts) => [
  for (final PayoutView(:freeBalance) in payouts) _text(freeBalance),
];

String _text(Corridor corridor) =>
    '${corridor.usual.minor / 100} / ${corridor.cautious.minor / 100}';

/// The deductions of one payout, in euros.
Map<String, num> _deductions(PayoutView payout) => {
  for (final deduction in payout.deductions)
    deduction.kind.name: deduction.amount.minor / 100,
};

/// The payouts with "short by N", by their dates.
Map<String, num> _short(List<PayoutView> payouts) => {
  for (final payout in payouts)
    for (final mark in payout.marks)
      if (mark case ShortBy(:final amount))
        '${payout.expectedDate}': amount.minor / 100,
};

void main() {
  test('S-8a: forecast arithmetic', () {
    // 600 of the 900 are spent.
    UserState with_({List<Transaction> transactions = const []}) => _december(
      more: [balance(400, '12-08 10:00', id: 'now')],
      transactions: transactions,
      plan: [
        item(_income, _expected(2000, 2000)),
        _everydayOf(900),
        item(_rent, _once(900, '12-20')),
        item('trip', _once(1600, '2027-01-20')),
      ],
    );

    final feed = FeedBuilder.build(with_(), at('12-10 12:00'));
    final [first, second, third, ...] = feed.payouts;

    expect(feed.canSpend.untilPayout, eur(400));
    expect(feed.current.everydayLeft, eur(300));
    // F0 = 400 - 300 = 100, F1 = 100 + 2000 - 1800.
    expect(_text(first.freeBalance), '300.0 / 300.0');
    expect(_deductions(first), {'payments': -900, 'everyday': -900});
    expect(first.marks, isEmpty);
    // 300 + 2000 - 2500.
    expect(_text(second.freeBalance), '-200.0 / -200.0');
    expect(_deductions(second), {'payments': -1600, 'everyday': -900});
    expect((second.marks.single as ShortBy).amount, eur(200));
    expect(_text(third.freeBalance), '900.0 / 900.0');

    // AC-9: a labelled expense is not everyday spending.
    final lower = _payouts(
      with_(
        transactions: [tx(-200, '12-09 10:00', assignment: const LargeOther())],
      ),
    );
    for (final (k, payout) in lower.indexed) {
      final before = feed.payouts[k].freeBalance;
      expect(payout.freeBalance.usual, before.usual - eur(200));
      expect(payout.freeBalance.cautious, before.cautious - eur(200));
    }
  });

  test('S-4b: income 0 from a date', () {
    final payouts = _payouts(
      _december(
        plan: [
          PlanItem(
            id: _income,
            versions: [
              added(_expected(2400, 1800), from: '01-01'),
              changed(_expected(0, 0), from: '2027-03-01'),
            ],
          ),
          _everydayOf(1000),
          item(_rent, payment(500, frequency: const EveryPeriod(20))),
        ],
      ),
    );

    expect(payouts, hasLength(12));
    expect(
      [for (final payout in payouts.take(5)) _text(payout.income)],
      [for (var i = 0; i < 3; i++) '2400.0 / 1800.0', '0.0 / 0.0', '0.0 / 0.0'],
    );
    // 1000 on the card are all for everyday spending: F0 = 0.
    expect(_free(payouts).take(5), [
      '900.0 / 300.0',
      '1800.0 / 600.0',
      '2700.0 / 900.0',
      '1200.0 / -600.0',
      '-300.0 / -2100.0',
    ]);
    // Only the first shortfall, of the cautious variant.
    expect(_short(payouts), {'2027-03-15': 600});
  });

  test('S-4g: one-off other income', () {
    UserState with_(List<Transaction> transactions) => _december(
      transactions: transactions,
      plan: [item(_income, _expected(2400, 1800)), _everydayOf(900)],
    );
    final before = FeedBuilder.build(with_([]), at('12-10 12:00'));
    final after = FeedBuilder.build(
      with_([tx(100, '12-09 10:00', assignment: const OtherIncome())]),
      at('12-10 12:00'),
    );

    expect(after.current.balances.single.available, eur(1100));
    expect(after.canSpend.untilPayout, before.canSpend.untilPayout + eur(100));
    expect(after.current.start, before.current.start);

    for (final (k, payout) in after.payouts.indexed) {
      final PayoutView(:expectedDate, :income, :freeBalance) =
          before.payouts[k];
      expect(payout.expectedDate, expectedDate);
      expect(_text(payout.income), _text(income));
      // The money is there, it is not income of a payout.
      expect(payout.freeBalance.usual, freeBalance.usual + eur(100));
    }
  });

  test('S-8b: payout delayed', () {
    final december = _december(
      plan: [
        item(_income, _expected(2400, 1800)),
        item(_rent, _once(100, '12-14')),
        item('phone', _once(200, '12-16')),
      ],
    );

    for (final (now, isDelayed) in [
      ('12-15 23:59', false),
      ('12-17 12:00', true),
    ]) {
      final feed = FeedBuilder.build(december, at(now));
      final payouts = feed.payouts;
      expect(payouts, hasLength(12));
      expect(payouts.first.expectedDate, day('12-15'));
      expect(payouts.last.expectedDate, day('2027-11-15'));
      expect(payouts.first.marks, hasLength(isDelayed ? 1 : 0), reason: now);
      expect(payouts.skip(1).expand((payout) => payout.marks), isEmpty);

      // AC-137: the 14th is in "can spend", the 16th after the payout.
      expect(feed.canSpend.untilPayout, eur(900));
      expect(_deductions(payouts.first), {'payments': -200});
      expect(_text(payouts.first.freeBalance), '3100.0 / 2500.0');
    }

    expect(_payouts(december, '12-17 12:00').first.marks, [isA<Delayed>()]);
  });

  test('S-9c: a payout that has not come', () {
    final december = _december(
      plan: [
        item(_income, _expected(2400, 1800)),
        item(_rent, _once(100, '12-14')),
        item('phone', _once(200, '12-16')),
        item(
          'party',
          YearlyEvent(
            name: 'Party',
            date: day('12-18'),
            amount: eur(300),
            repeats: false,
          ),
        ),
      ],
    );

    // AC-55: on the payday itself it is not delayed yet.
    for (final (now, isDelayed) in [
      ('12-15 00:00', false),
      ('12-15 23:59', false),
      ('12-16 00:00', true),
      ('12-17 12:00', true),
    ]) {
      final feed = FeedBuilder.build(december, at(now));
      expect(feed.canSpend.delayed, isDelayed, reason: now);
      expect(feed.canSpend.nextExpectedPayout, day('12-15'));

      // AC-137: what is after the expected date waits for the payout.
      expect(feed.canSpend.untilPayout, eur(900));
      expect(_deductions(feed.payouts.first), {
        'payments': -200,
        'events': -300,
      });
    }
  });

  test('S-8c: balance older than 3 days', () {
    final december = _december(plan: []);

    final fresh = FeedBuilder.build(december, at('12-06 10:00'));
    expect(fresh.canSpend.balanceAsOf, isNull);

    // The app counts "updated N days ago" from the moment of the balance.
    final old = FeedBuilder.build(december, at('12-06 10:01'));
    expect(old.canSpend.balanceAsOf, at('12-03 10:00'));
    expect(old.current.balances.single.asOf, at('12-03 10:00'));
  });

  test('each free balance is the sum of what the feed shows', () {
    final feed = FeedBuilder.build(
      _december(
        more: [balance(400, '12-08 10:00', id: 'now')],
        plan: [
          item(_income, _expected(2400, 1800)),
          _everydayOf(900),
          item(_rent, payment(500, frequency: const EveryPeriod(20))),
        ],
      ),
      at('12-10 12:00'),
    );
    final start = feed.canSpend.untilPayout - feed.current.everydayLeft!;
    var (usual, cautious) = (start, start);

    for (final payout in feed.payouts) {
      for (final PayoutDeduction(:amount) in payout.deductions) {
        usual += amount;
        cautious += amount;
      }
      usual += payout.income.usual;
      cautious += payout.income.cautious;

      expect(payout.freeBalance.usual, usual);
      expect(payout.freeBalance.cautious, cautious);
    }
    // 400 - 300 + 2400 - 500 - 900.
    expect(_free(feed.payouts).first, '1100.0 / 500.0');
  });

  test('a change applies to the payouts that are late (UC-3)', () {
    UserState from(String date) => _december(
      plan: [
        PlanItem(
          id: _income,
          versions: [
            added(_expected(2400, 1800), from: '01-01'),
            changed(_expected(1000, 500), from: date),
          ],
        ),
        PlanItem(
          id: _everyday,
          versions: [
            added(EverydaySpending(eur(900)), from: '01-01'),
            changed(EverydaySpending(eur(700)), from: date),
          ],
        ),
      ],
    );
    List<(String, num)> on(String now, String date) => [
      for (final payout in _payouts(from(date), now).take(3))
        (_text(payout.income), _deductions(payout)['everyday']!),
    ];
    const before = ('2400.0 / 1800.0', -900);
    const after = ('1000.0 / 500.0', -700);

    expect(on('12-17 12:00', '12-17'), [after, after, after]);
    expect(on('12-17 12:00', '12-18'), [before, after, after]);
    // It is not late yet.
    expect(on('12-14 12:00', '12-17'), [before, after, after]);
    // Two payouts are late.
    expect(on('2027-01-18 12:00', '2027-01-17'), [after, after, after]);
  });

  group('everyday spending', () {
    test('of the current period is not less than 0', () {
      // 950 are spent of 900.
      final payouts = _payouts(
        _december(
          more: [balance(50, '12-08 10:00', id: 'now')],
          plan: [item(_income, _expected(1000, 1000)), _everydayOf(900)],
        ),
      );

      expect(_free(payouts).first, '150.0 / 150.0');
    });

    test('that is left is known without a forecast', () {
      Money? left(List<PlanItem> plan, {String? next}) => FeedBuilder.build(
        _december(
          more: [balance(400, '12-08 10:00', id: 'now')],
          plan: plan,
          next: next,
        ),
        at('12-10 12:00'),
      ).current.everydayLeft;

      expect(left([_everydayOf(900)]), eur(300));
      expect(left([_everydayOf(900)], next: '12-15'), eur(300));
      expect(left([], next: '12-15'), isNull);
      expect(
        FeedBuilder.build(
          state(accounts: []),
          at('12-03 12:00'),
        ).current.everydayLeft,
        isNull,
      );
    });

    test('has the amount in force in each period', () {
      UserState from(String date) => _december(
        plan: [
          item(_income, _expected(1000, 1000)),
          PlanItem(
            id: _everyday,
            versions: [
              added(EverydaySpending(eur(900)), from: '01-01'),
              changed(EverydaySpending(eur(500)), from: date),
            ],
          ),
        ],
      );

      // F0 = 1000 - 900, then 1000 - 500 and so on.
      expect(_free(_payouts(from('12-15'))).take(2), [
        '600.0 / 600.0',
        '1100.0 / 1100.0',
      ]);
      // In force from today: already in this period.
      expect(_free(_payouts(from('12-10'))).first, '1000.0 / 1000.0');
      expect(_free(_payouts(from('12-16'))).take(2), [
        '200.0 / 200.0',
        '700.0 / 700.0',
      ]);

      // The payout is not confirmed: the current period is still that before
      // it.
      for (final now in ['12-15 12:00', '12-17 12:00']) {
        expect(
          _free(_payouts(from('12-15'), now)).first,
          '600.0 / 600.0',
          reason: now,
        );
      }
    });

    test('counts in a period that starts on its payout day', () {
      final payouts = _payouts(
        state(
          snapshots: [balance(1000, '12-15 10:00')],
          planItems: [
            _schedule,
            item(_income, _expected(1000, 1000), from: '12-15'),
            item(_everyday, EverydaySpending(eur(900)), from: '12-15'),
          ],
          periods: [initialPeriod('12-15', next: '12-15')],
        ),
        '12-15 12:00',
      );

      expect(_free(payouts).first, '200.0 / 200.0');
    });
  });

  group('payments', () {
    test('are in the period of their date, with its amount', () {
      final payouts = _payouts(
        _december(
          plan: [
            item(_income, _expected(1000, 1000)),
            PlanItem(
              id: _rent,
              versions: [
                added(
                  payment(300, frequency: const EveryPeriod(15)),
                  from: '01-01',
                ),
                changed(
                  payment(350, frequency: const EveryPeriod(15)),
                  from: '2027-01-15',
                ),
              ],
            ),
          ],
        ),
      );

      final [first, second, ...] = payouts;
      final CanSpendItem(:id, :amount, :occurrence) =
          first.deductions.single.items.single;
      expect((id, amount, occurrence), (_rent, eur(-300), day('12-15')));
      expect(second.deductions.single.amount, eur(-350));
      // The last period ends with the payout after it.
      expect(
        payouts.last.deductions.single.items.single.occurrence,
        day('2027-11-15'),
      );
    });

    test('are counted up to the payout after the last one', () {
      // From November 30 up to December 31.
      final last = _payouts(
        _december(
          next: '12-31',
          schedule: item(
            'schedule',
            const IncomeSchedule(day: 31, accountId: card),
          ),
          plan: [
            item(_income, _expected(1000, 1000)),
            item(_rent, payment(100, frequency: const EveryPeriod(30))),
          ],
        ),
      ).last;

      expect(last.expectedDate, day('2027-11-30'));
      expect(
        [for (final item in last.deductions.single.items) item.occurrence],
        [day('2027-11-30'), day('2027-12-30')],
      );
    });

    test('made in advance do not count again', () {
      // Paid while the payout is late.
      final payouts = _payouts(
        _december(
          plan: [
            item(_income, _expected(1000, 1000)),
            item(_rent, payment(200, frequency: const EveryPeriod(16))),
          ],
          transactions: [
            tx(-200, '12-17 09:00', assignment: const LargeOther()),
          ],
          marks: [
            ItemMark(item: ItemRef(_rent, day('12-16')), kind: MarkKind.paid),
          ],
        ),
        '12-17 12:00',
      );

      expect(payouts.first.deductions, isEmpty);
      expect(_free(payouts).take(2), ['1800.0 / 1800.0', '2600.0 / 2600.0']);
    });
  });

  group('the dates', () {
    List<String> dates(PlanItem schedule, {String? next = '12-15'}) => [
      for (final payout in _payouts(
        _december(
          schedule: schedule,
          next: next,
          plan: [item(_income, _expected(1000, 1000))],
        ),
      ))
        '${payout.expectedDate}',
    ];

    test('follow a change of the day that is planned for later', () {
      final all = dates(
        PlanItem(
          id: 'schedule',
          versions: [
            added(
              const IncomeSchedule(day: 15, accountId: card),
              from: '01-01',
            ),
            changed(
              const IncomeSchedule(day: 20, accountId: card),
              from: '2027-02-01',
            ),
          ],
        ),
      );

      expect(all, hasLength(12));
      expect(all.take(4), [
        '2026-12-15',
        '2027-01-15',
        '2027-02-20',
        '2027-03-20',
      ]);
    });

    test('end with the schedule, the last period takes a month', () {
      final ended = PlanItem(
        id: 'schedule',
        versions: [
          added(const IncomeSchedule(day: 15, accountId: card), from: '01-01'),
          PlanVersion(
            id: 'end',
            kind: PlanVersionKind.deleted,
            effectiveFrom: day('2027-02-01'),
          ),
        ],
      );
      expect(dates(ended), ['2026-12-15', '2027-01-15']);

      final last = _payouts(
        _december(
          schedule: ended,
          plan: [
            item(_income, _expected(1000, 1000)),
            item(_rent, payment(100, frequency: const EveryPeriod(14))),
          ],
        ),
      ).last;
      expect(last.deductions.single.items.single.occurrence, day('2027-02-14'));
    });

    test('are empty without a schedule or an income', () {
      expect(dates(_schedule, next: null), isEmpty);
      expect(_payouts(_december(plan: [_everydayOf(900)])), isEmpty);
      expect(
        FeedBuilder.build(state(accounts: []), at('12-03 12:00')).payouts,
        isEmpty,
      );

      // The income begins with the third payout.
      final later = _payouts(
        _december(
          plan: [item(_income, _expected(2400, 1800), from: '2027-02-01')],
        ),
      );
      expect(
        [for (final payout in later.take(3)) _text(payout.income)],
        ['0.0 / 0.0', '0.0 / 0.0', '2400.0 / 1800.0'],
      );
    });

    test('in the last year of the calendar are not counted', () {
      expect(dates(_schedule, next: '9999-01-15'), isEmpty);
      expect(dates(_schedule, next: '9998-12-15').last, '9999-11-15');
    });
  });
}
