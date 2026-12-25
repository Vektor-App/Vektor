import 'dart:math';

import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';
import 'package:vektor_server/src/engine/yearly_events.dart';

import '../support/user_state.dart';

const _event = 'event';
const _line = 'line';
const _toPeople = PeopleUnexpected();
const _toEvent = EventSpend(_event);

final _income = [
  item('schedule', const IncomeSchedule(day: 15, accountId: card)),
  item(
    'income',
    ExpectedIncome(
      usual: IncomeAmount(eur(2000)),
      cautious: IncomeAmount(eur(1500)),
    ),
  ),
];

PlanItem _lineOf(num amount) => item(_line, PeopleLine(eur(amount)));

YearlyEvent _gift(
  num amount, {
  String? date,
  String? month,
  bool repeats = false,
}) => YearlyEvent(
  name: 'Gift',
  amount: eur(amount),
  date: date == null ? null : day(date),
  month: month == null ? null : day(month),
  repeats: repeats,
);

/// The period from December 15 to the payout of January 15, with 2000 on the
/// card at its start.
UserState _regular({
  List<PlanItem> plan = const [],
  List<Transaction> transactions = const [],
  List<num> reserve = const [],
  List<ItemMark> marks = const [],
  List<Deviation> deviations = const [],
  List<Account> accounts = const [
    Account(id: card, type: AccountType.everyday),
  ],
}) => state(
  accounts: accounts,
  snapshots: [balance(2000, '12-15 10:00')],
  transactions: transactions,
  planItems: [..._income, ...plan],
  periods: [
    PeriodRef(
      id: 'initial',
      kind: PeriodKind.initial,
      start: day('12-03'),
      end: day('12-15'),
    ),
    PeriodRef(
      id: 'open',
      kind: PeriodKind.regular,
      start: day('12-15'),
      payoutId: 'payout',
      nextExpectedDate: day('2027-01-15'),
    ),
  ],
  itemMarks: marks,
  deviations: deviations,
  reserveEntries: [for (final amount in reserve) eur(amount)],
);

UserState _initial({
  required List<PlanItem> plan,
  String start = '12-03',
  String next = '12-15',
  List<Transaction> transactions = const [],
}) => state(
  snapshots: [balance(1000, '$start 10:00')],
  transactions: transactions,
  planItems: [..._income, ...plan],
  periods: [initialPeriod(start, next: next)],
);

FeedView _feed(UserState state, [String now = '12-24 12:00']) =>
    FeedBuilder.build(state, at(now));

/// The terms after the balances, in euros.
Map<String, num> _terms(FeedView feed) => {
  for (final CanSpendTerm(:kind, :amount) in feed.canSpend.terms)
    if (kind != CanSpendTermKind.balances) kind.name: amount.minor / 100,
};

/// The deductions of [kind] by the number of the payout, in euros.
Map<int, num> _deducted(FeedView feed, PayoutDeductionKind kind) => {
  for (final (k, payout) in feed.payouts.indexed)
    for (final deduction in payout.deductions)
      if (deduction.kind == kind) k: deduction.amount.minor / 100,
};

/// By how much [other] has less after each payout, the same in both variants.
List<num> _less(FeedView feed, FeedView other) => [
  for (final (k, payout) in feed.payouts.indexed)
    () {
      final now = other.payouts[k].freeBalance;
      final usual = payout.freeBalance.usual - now.usual;
      expect(payout.freeBalance.cautious - now.cautious, usual);

      return usual.minor / 100;
    }(),
];

void main() {
  test('S-6a: event given by month', () {
    UserState with_(List<PlanItem> plan) =>
        _initial(plan: plan, start: '10-20', next: '11-15');
    final without = _feed(with_([]), '11-10 12:00');
    // AC-10: December 1 is in the period from November 15 to December 14.
    final feed = _feed(
      with_([item(_event, _gift(300, month: '12-01'))]),
      '11-10 12:00',
    );

    expect(feed.canSpend.untilPayout, without.canSpend.untilPayout);
    expect(_deducted(feed, PayoutDeductionKind.events), {0: -300});
    // The money stays spent: what is left goes from payout to payout.
    expect(_less(without, feed), List.filled(12, 300));

    final later = _feed(
      with_([item(_event, _gift(300, month: '2027-01-01'))]),
      '11-10 12:00',
    );
    expect(_deducted(later, PayoutDeductionKind.events), {1: -300});
    expect(_less(without, later), [0, ...List.filled(11, 300)]);
  });

  test('an event on the day of a payout is in the period of the payout', () {
    FeedView of(String date) =>
        _feed(_regular(plan: [item(_event, _gift(300, date: date))]));

    final before = of('2027-01-14');
    expect(_terms(before), {'events': -300});
    expect(_deducted(before, PayoutDeductionKind.events), isEmpty);

    final on = of('2027-01-15');
    expect(_terms(on), isEmpty);
    expect(_deducted(on, PayoutDeductionKind.events), {0: -300});

    // Wherever it is, the same is left after the payout.
    expect(_less(before, on), List.filled(12, 0));
  });

  test('an event repeats every year or happens once', () {
    FeedView of({required bool repeats}) => _feed(
      _regular(
        plan: [item(_event, _gift(300, date: '12-20', repeats: repeats))],
      ),
    );

    expect(_terms(of(repeats: false)), {'events': -300});
    expect(_deducted(of(repeats: false), PayoutDeductionKind.events), isEmpty);
    expect(_terms(of(repeats: true)), {'events': -300});
    // The payout of December 15, 2027.
    expect(_deducted(of(repeats: true), PayoutDeductionKind.events), {
      11: -300,
    });
  });

  test('an event of February 29 is on the 28th in a common year', () {
    final feed = _feed(
      _regular(
        plan: [
          item(
            _event,
            _gift(300, date: '2024-02-29', repeats: true),
            from: '2024-01-01',
          ),
        ],
      ),
    );
    final deduction = feed.payouts[1].deductions.singleWhere(
      (deduction) => deduction.kind == PayoutDeductionKind.events,
    );

    expect(deduction.items.single.occurrence, day('2027-02-28'));
    expect(_deducted(feed, PayoutDeductionKind.events), {1: -300});
  });

  test('the events after a late payout wait for it (AC-137)', () {
    final late = _feed(
      _initial(
        plan: [
          item(_event, _gift(300, date: '12-18')),
          item('before', _gift(50, date: '12-14')),
        ],
      ),
      '12-20 12:00',
    );

    expect(late.canSpend.delayed, isTrue);
    expect(_terms(late), {'events': -50});
    expect(_deducted(late, PayoutDeductionKind.events), {0: -300});
  });

  test('S-9d: events and payments partly settled', () {
    final rent = item(
      'rent',
      payment(500, frequency: SpecificDates([day('12-20')])),
    );
    FeedView spent(num amount) => _feed(
      _regular(
        plan: [
          item(_event, _gift(300, date: '2027-01-10')),
          rent,
        ],
        transactions: [
          tx(-amount, '12-18 10:00', id: 'a', assignment: _toEvent),
          tx(
            -500,
            '12-20 10:00',
            id: 'b',
            assignment: PaymentPaid('rent', day('12-20')),
          ),
        ],
        marks: [
          ItemMark(
            item: ItemRef('rent', day('12-20')),
            kind: MarkKind.paid,
            transactionId: 'b',
          ),
        ],
      ),
    );

    final part = spent(120);
    expect(_terms(part), {'events': -180});
    expect(part.canSpend.untilPayout, eur(2000 - 500 - 300));
    final event = part.canSpend.terms.last.items.single;
    expect((event.planned, event.spent), (eur(300), eur(120)));

    final more = spent(350);
    expect(_terms(more), {'events': 0});
    expect(more.canSpend.untilPayout, eur(2000 - 500 - 350));

    // It is not everyday spending.
    expect(more.current.everydaySpent, eur(0));
  });

  test('an expense ahead of the event lowers what is left to spend', () {
    FeedView of(List<Transaction> transactions) => _feed(
      _regular(
        plan: [item(_event, _gift(300, date: '2027-02-20'))],
        transactions: transactions,
      ),
    );
    final before = of([]);
    final after = of([tx(-120, '12-20 10:00', assignment: _toEvent)]);

    expect(_deducted(before, PayoutDeductionKind.events), {1: -300});
    expect(_deducted(after, PayoutDeductionKind.events), {1: -180});
    // 120 less until February, then the same.
    expect(_less(before, after), [120, ...List.filled(11, 0)]);
  });

  test('an expense is for the nearest event of a repeating one', () {
    FeedView of(String spentOn) => _feed(
      _regular(
        plan: [
          item(
            _event,
            _gift(300, date: '2025-12-20', repeats: true),
            from: '2025-01-01',
          ),
        ],
        transactions: [tx(-120, spentOn, assignment: _toEvent)],
      ),
    );

    // Of 2025, then of 2026.
    expect(_terms(of('2026-01-05 10:00')), {'events': -300});
    expect(_terms(of('12-16 10:00')), {'events': -180});
    expect(_deducted(of('12-16 10:00'), PayoutDeductionKind.events), {
      11: -300,
    });
  });

  test('an expense equally near two events is for the earlier one', () {
    // 366 days are between the events, 183 to the middle on June 20.
    Map<LocalDate, Money?> spent(String on) => {
      for (final CanSpendItem(:occurrence, :spent) in YearlyEvents.between(
        _regular(
          plan: [
            item(
              _event,
              _gift(300, date: '2023-12-20', repeats: true),
              from: '2023-01-01',
            ),
          ],
          transactions: [tx(-120, on, assignment: _toEvent)],
        ),
        day('2023-12-01'),
        day('2025-01-01'),
      ))
        occurrence!: spent,
    };
    final earlier = {day('2023-12-20'): eur(120), day('2024-12-20'): eur(0)};
    final later = {day('2023-12-20'): eur(0), day('2024-12-20'): eur(120)};

    expect(spent('2024-06-19 10:00'), earlier);
    expect(spent('2024-06-20 10:00'), earlier);
    expect(spent('2024-06-21 10:00'), later);
  });

  test('an expense of one event does not lower another one', () {
    final feed = _feed(
      _regular(
        plan: [
          item(_event, _gift(300, date: '2027-01-10')),
          item('other', _gift(200, date: '2027-01-10')),
        ],
        transactions: [tx(-120, '12-20 10:00', assignment: _toEvent)],
      ),
    );
    final events = feed.canSpend.terms.singleWhere(
      (term) => term.kind == CanSpendTermKind.events,
    );

    expect(
      {for (final CanSpendItem(:id, :amount) in events.items) id: amount},
      {_event: eur(-180), 'other': eur(-200)},
    );
    expect(feed.canSpend.untilPayout, eur(2000 - 300 - 200));
  });

  test('an archived event is not expected', () {
    FeedView of({required bool isArchived}) => _feed(
      _regular(
        plan: [
          for (final (id, date) in [
            (_event, '2027-01-10'),
            ('b', '2027-02-20'),
          ])
            PlanItem(
              id: id,
              isArchived: isArchived,
              versions: [added(_gift(300, date: date), from: '2026-01-01')],
            ),
        ],
      ),
    );

    expect(_terms(of(isArchived: false)), {'events': -300});
    expect(_terms(of(isArchived: true)), isEmpty);
    expect(
      _deducted(of(isArchived: true), PayoutDeductionKind.events),
      isEmpty,
    );
  });

  test('a skipped event is not expected, one can cost more once', () {
    Map<String, num> of(DeviationChange change) => _terms(
      _feed(
        _regular(
          plan: [item(_event, _gift(300, date: '2027-01-10'))],
          deviations: [
            Deviation(
              id: 'deviation',
              periodId: 'open',
              item: ItemRef(_event, day('2027-01-10')),
              change: change,
            ),
          ],
        ),
      ),
    );

    expect(of(const Skip()), isEmpty);
    expect(of(SetAmount(eur(400))), {'events': -400});
  });

  test('S-6c: line not set', () {
    List<Warning> of(List<PlanItem> plan) =>
        _feed(_regular(plan: plan)).warnings;

    expect(of([]).single, isA<LineNotSet>());
    expect(of([_lineOf(300)]), isEmpty);
    // It starts with the next payout, as a new plan item does.
    expect(
      of([item(_line, PeopleLine(eur(300)), from: '2027-01-15')]),
      isEmpty,
    );

    // It is over before the next payout, so the forecast has no line.
    expect(
      of([
        PlanItem(
          id: _line,
          versions: [
            added(PeopleLine(eur(300)), from: '2026-01-01'),
            PlanVersion(
              id: 'deleted',
              kind: PlanVersionKind.deleted,
              effectiveFrom: day('2027-01-15'),
            ),
          ],
        ),
      ]).single,
      isA<LineNotSet>(),
    );

    // There is no forecast to be too high.
    expect(_feed(state()).warnings, isEmpty);
  });

  test('the line is in every period except the initial one', () {
    final feed = _feed(_initial(plan: [_lineOf(300)]), '12-10 12:00');

    expect(_terms(feed), isEmpty);
    expect(feed.current.reserve!.line, isNull);
    expect(_deducted(feed, PayoutDeductionKind.line), {
      for (var k = 0; k < 12; k++) k: -300,
    });
    expect(feed.payouts.first.freeBalance.usual, eur(1000 + 2000 - 300));

    final next = _feed(_regular(plan: [_lineOf(300)]));
    expect(_terms(next), {'line': -300});
    expect(next.canSpend.untilPayout, eur(1700));

    // An expense of the initial period has nothing to be covered from.
    final spent = _feed(
      _initial(
        plan: [_lineOf(300)],
        transactions: [tx(-100, '12-05 10:00', assignment: _toPeople)],
      ),
      '12-10 12:00',
    );
    expect(spent.canSpend.untilPayout, eur(900));
    expect(spent.current.reserve!.expenses.single.byLine, eur(0));
  });

  /// The line of 300, [reserve] and one expense for people.
  FeedView covered(num expense, {required num reserve}) => _feed(
    _regular(
      plan: [_lineOf(300)],
      reserve: [reserve],
      transactions: [tx(-expense, '12-20 10:00', assignment: _toPeople)],
    ),
  );

  test('S-6e: large expense above the line', () {
    final feed = covered(400, reserve: 180);
    final ReserveView(:amount, :lineLeft, :expenses) = feed.current.reserve!;

    expect((lineLeft, amount), (eur(0), eur(80)));
    // AC-61: what it was covered from.
    expect(expenses.single.transactionId, 'tx');
    expect(expenses.single.byLine, eur(300));
    expect(expenses.single.byReserve, eur(100));
    expect(_terms(feed), {'reserve': -80, 'line': 0});
    // As before the expense: 2000 - 180 - 300.
    expect(feed.canSpend.untilPayout, eur(1520));
    expect(feed.current.everydaySpent, eur(0));

    final line = feed.canSpend.terms.last.items.single;
    expect((line.id, line.planned, line.spent), (_line, eur(300), eur(400)));
  });

  test('S-6g: expense larger than line and reserve', () {
    final feed = covered(500, reserve: 100);
    final ReserveView(:amount, :lineLeft, :expenses) = feed.current.reserve!;

    expect((lineLeft, amount), (eur(0), eur(0)));
    expect(expenses.single.byLine, eur(300));
    expect(expenses.single.byReserve, eur(100));
    expect(_terms(feed), {'line': 0});
    // 2000 - 100 - 300 without the expense: 100 of it are not covered.
    expect(feed.canSpend.untilPayout, eur(1500));
    expect(covered(0, reserve: 100).canSpend.untilPayout, eur(1600));
  });

  test('the earlier expense is covered first', () {
    final reserve = _feed(
      _regular(
        plan: [_lineOf(300)],
        reserve: [120, -20],
        transactions: [
          tx(-200, '12-22 10:00', id: 'a', assignment: _toPeople),
          tx(-250, '12-20 10:00', id: 'b', assignment: _toPeople),
        ],
      ),
    ).current.reserve!;

    expect(
      [
        for (final expense in reserve.expenses)
          (expense.transactionId, expense.byLine, expense.byReserve),
      ],
      [('b', eur(250), eur(0)), ('a', eur(50), eur(100))],
    );
  });

  test('the reserve is on the chosen account, or where the payouts come', () {
    String accountOf(List<PlanItem> plan) => _feed(
      _regular(
        accounts: const [
          Account(id: cash, type: AccountType.everyday),
          Account(id: card, type: AccountType.everyday),
        ],
        plan: [_lineOf(300), ...plan],
        reserve: [180],
      ),
    ).current.reserve!.accountId;

    expect(accountOf([]), card);
    expect(accountOf([item('reserve', const ReserveAccount(cash))]), cash);
  });

  test('a late payout keeps the line of its period', () {
    final feed = _feed(
      _regular(
        plan: [
          PlanItem(
            id: _line,
            versions: [
              added(PeopleLine(eur(300)), from: '2026-01-01'),
              changed(PeopleLine(eur(400)), from: '2027-01-15'),
            ],
          ),
        ],
      ),
      '2027-01-18 12:00',
    );

    expect(_terms(feed), {'line': -300});
    expect(_deducted(feed, PayoutDeductionKind.line).values.toSet(), {-400});
  });

  // An expense that the plan has money for does not change "can spend", the
  // rest of it does, and the forecast follows.
  test('what is covered does not change "can spend"', () {
    final random = Random(31);

    for (var i = 0; i < 300; i++) {
      final [line, saved, event, forEvent, first, second] = [
        for (var j = 0; j < 6; j++) random.nextInt(500),
      ];
      FeedView of(List<Transaction> transactions) => _feed(
        _regular(
          plan: [
            _lineOf(line + 1),
            item(_event, _gift(event + 1, date: '2027-01-10')),
          ],
          reserve: [saved],
          transactions: transactions,
        ),
      );
      final before = of([]);
      final after = of([
        tx(-forEvent, '12-20 10:00', id: 'a', assignment: _toEvent),
        tx(-first, '12-20 11:00', id: 'b', assignment: _toPeople),
        tx(-second, '12-21 11:00', id: 'c', assignment: _toPeople),
      ]);
      final uncovered =
          max(0, forEvent - event - 1) +
          max(0, first + second - line - 1 - saved);
      final ReserveView(:amount, :lineLeft) = after.current.reserve!;

      expect(
        before.canSpend.untilPayout - after.canSpend.untilPayout,
        eur(uncovered),
      );
      expect(_less(before, after), List.filled(12, uncovered));
      expect(amount + lineLeft, eur(max(0, line + 1 + saved - first - second)));
    }
  });
}
