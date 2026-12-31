import 'dart:math';

import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _lent = DebtKind.lent;
const _borrowed = DebtKind.borrowed;
const _returnedToMe = DebtKind.returnedToMe;
const _returnedByMe = DebtKind.returnedByMe;

/// 1000 on the card on December 10, payouts of 2000 on the 15th.
UserState _december(
  List<DebtRecord> debts, {
  List<PlanItem> plan = const [],
  List<Account> accounts = const [
    Account(id: card, type: AccountType.everyday),
  ],
  List<Transaction> transactions = const [],
}) => state(
  accounts: accounts,
  snapshots: [
    balance(1000, '12-03 10:00'),
    balance(0, '12-03 10:00', id: 'saved', account: savings),
  ],
  transactions: transactions,
  planItems: [
    item('schedule', const IncomeSchedule(day: 15, accountId: card)),
    item(
      'income',
      ExpectedIncome(
        usual: IncomeAmount(eur(2000)),
        cautious: IncomeAmount(eur(2000)),
      ),
    ),
    ...plan,
  ],
  periods: [initialPeriod('12-03', next: '12-15')],
  debts: debts,
);

FeedView _feed(List<DebtRecord> debts, [String now = '12-10 12:00']) =>
    FeedBuilder.build(_december(debts), at(now));

int _eur(Money amount) => amount.minor ~/ 100;

/// "Can spend" and what is free after the next payouts.
List<num> _free(FeedView feed) => [
  _eur(feed.canSpend.untilPayout),
  for (final payout in feed.payouts.take(3)) _eur(payout.freeBalance.usual),
];

/// The debts of a group, "who, when: how much".
List<String> _items(Iterable<CanSpendItem>? items) => [
  for (final CanSpendItem(:id, :occurrence, :amount) in items ?? const [])
    '$id, $occurrence: ${_eur(amount)}',
];

List<String> _mine(FeedView feed) => _items(
  feed.canSpend.terms
      .where((term) => term.kind == CanSpendTermKind.debts)
      .firstOrNull
      ?.items,
);

List<String> _ofPayout(FeedView feed, int index) => _items(
  feed.payouts[index].deductions
      .where((group) => group.kind == PayoutDeductionKind.debts)
      .firstOrNull
      ?.items,
);

/// "Balance: the open parts".
String _text(DebtView view) =>
    '${_eur(view.balance)}: ${[for (final DebtPart(:amount, :expectedDate) in view.parts) '${_eur(amount)} ${expectedDate ?? '-'}'].join(', ')}';

void main() {
  test('S-9e: AC-56: my debt before the payout, and one to me', () {
    expect(_free(_feed(const [])), [1000, 3000, 5000, 7000]);

    final mine = _feed([debt(_borrowed, 150, '12-04', expected: '12-12')]);
    expect(_free(mine), [850, 2850, 4850, 6850]);
    expect(_mine(mine), ['robin, 2026-12-12: -150']);
    expect(_ofPayout(mine, 0), isEmpty);

    final toMe = _feed([debt(_lent, 150, '12-04', expected: '12-12')]);
    expect(_free(toMe), [1000, 3150, 5150, 7150]);
    expect(_mine(toMe), isEmpty);
    expect(_ofPayout(toMe, 0), ['robin, 2026-12-12: 150']);
  });

  test('a debt changes the payout of its date', () {
    // On the day of the payout it is not before it.
    final onPayday = _feed([debt(_borrowed, 150, '12-04', expected: '12-15')]);
    expect(_free(onPayday), [1000, 2850, 4850, 6850]);
    expect(_ofPayout(onPayday, 0), ['robin, 2026-12-15: -150']);

    final later = _feed([
      debt(_borrowed, 150, '12-04', expected: '2027-01-20'),
      debt(_lent, 40, '12-04', id: 'b', person: 'kim', expected: '2027-01-15'),
    ]);
    expect(_free(later), [1000, 3000, 4890, 6890]);
    expect(_ofPayout(later, 1), [
      'kim, 2027-01-15: 40',
      'robin, 2027-01-20: -150',
    ]);

    // Nobody knows when.
    final undated = _feed([
      debt(_borrowed, 150, '12-04'),
      debt(_lent, 40, '12-04', id: 'b', person: 'kim'),
    ]);
    expect(_free(undated), [1000, 3000, 5000, 7000]);
  });

  test('AC-106: after the expected date only my debt counts', () {
    List<num> on(String now, DebtKind kind) =>
        _free(_feed([debt(kind, 150, '12-04', expected: '12-12')], now));

    expect(on('12-12 12:00', _lent), [1000, 3150, 5150, 7150]);
    expect(on('12-13 12:00', _lent), [1000, 3000, 5000, 7000]);
    expect(on('12-12 12:00', _borrowed), [850, 2850, 4850, 6850]);
    expect(on('12-13 12:00', _borrowed), [850, 2850, 4850, 6850]);

    // While the payout is late, a debt after its day is still of the payout.
    final late = _feed([
      debt(_borrowed, 150, '12-04', expected: '12-18'),
    ], '12-17 12:00');
    expect(late.canSpend.delayed, isTrue);
    expect(_free(late).take(2), [1000, 2850]);
    // One of today is to be paid from what is there, like tomorrow.
    final onDay = _feed([
      debt(_borrowed, 150, '12-04', expected: '12-17'),
      debt(_lent, 40, '12-04', id: 'b', person: 'kim', expected: '12-17'),
    ], '12-17 12:00');
    expect(_mine(onDay), ['robin, 2026-12-17: -150']);
    expect(_ofPayout(onDay, 0), ['kim, 2026-12-17: 40']);
    expect(_free(onDay).take(2), [850, 2890]);
    // And an overdue one is not any more.
    final overdue = _feed([
      debt(_borrowed, 150, '12-04', expected: '12-16'),
    ], '12-17 12:00');
    expect(_free(overdue).take(2), [850, 2850]);
  });

  test('a part of a debt that is open changes the numbers', () {
    final feed = _feed([
      debt(_borrowed, 200, '12-04', expected: '12-12'),
      debt(_returnedByMe, 50, '12-05', id: 'b'),
    ]);
    expect(_free(feed), [850, 2850, 4850, 6850]);
    expect(_mine(feed), ['robin, 2026-12-12: -150']);
  });

  test('what is open with a person', () {
    for (final (records, text) in [
      (
        [
          debt(_lent, 300, '12-01', expected: '12-20'),
          debt(_returnedToMe, 100, '12-02', id: 'b'),
        ],
        '200: 200 2026-12-20',
      ),
      // S-21a.
      (
        [
          debt(_lent, 200, '12-01', expected: '12-20'),
          debt(_returnedToMe, 200, '12-02', id: 'b'),
        ],
        '0: ',
      ),
      // S-21b.
      (
        [
          debt(_lent, 200, '12-01', expected: '12-20'),
          debt(_returnedToMe, 250, '12-02', id: 'b', expected: '2027-02-01'),
        ],
        '-50: -50 2027-02-01',
      ),
      // The nearest date first, those without one last.
      (
        [
          debt(_borrowed, 100, '12-01'),
          debt(_borrowed, 100, '12-02', id: 'b', expected: '2027-03-01'),
          debt(_borrowed, 100, '12-03', id: 'c', expected: '2027-02-01'),
          debt(_returnedByMe, 130, '12-04', id: 'd'),
        ],
        '-170: -70 2027-03-01, -100 -',
      ),
      // A loan the other way closes the first one too.
      (
        [
          debt(_lent, 100, '12-01', expected: '12-20'),
          debt(_borrowed, 30, '12-02', id: 'b', expected: '12-25'),
        ],
        '70: 70 2026-12-20',
      ),
      // The repayment of a day comes after its loan.
      (
        [
          debt(_returnedToMe, 100, '12-01', id: 'a', expected: '12-30'),
          debt(_lent, 100, '12-01', id: 'b', expected: '12-20'),
        ],
        '0: ',
      ),
    ]) {
      expect(_text(_feed(records).debts.single), text);
    }
  });

  test('the order in which the records are entered changes nothing', () {
    final random = Random(62);

    for (var round = 0; round < 200; round++) {
      final records = [
        for (var i = 0; i < 6; i++)
          debt(
            DebtKind.values[random.nextInt(4)],
            1 + random.nextInt(4) * 50,
            '12-0${1 + random.nextInt(4)}',
            id: 'record $i',
            expected: random.nextInt(3) == 0
                ? null
                : '12-${11 + random.nextInt(9)}',
          ),
      ];
      final expected = _feed(records).toJson();
      final sum = records.fold<int>(
        0,
        (sum, record) =>
            sum + (record.kind.isGiven ? 1 : -1) * _eur(record.amount),
      );
      expect(_eur(_feed(records).debts.single.balance), sum);

      expect(_feed(records.reversed.toList()).toJson(), expected);
      expect(_feed([...records]..shuffle(random)).toJson(), expected);
    }
  });

  test('an archived person is in no sum', () {
    final feed = _feed([
      debt(_borrowed, 150, '12-04', expected: '12-12', isActive: false),
      debt(
        _lent,
        40,
        '12-04',
        id: 'b',
        person: 'kim',
        expected: '12-20',
        isActive: false,
      ),
    ]);

    expect(_free(feed), [1000, 3000, 5000, 7000]);
    expect(feed.debts.map(_text), [
      '-150: -150 2026-12-12',
      '40: 40 2026-12-20',
    ]);
  });

  test('a goal gets what comes back, and waits while the user pays back', () {
    LocalDate? reached(List<DebtRecord> debts) => FeedBuilder.build(
      _december(
        debts,
        accounts: const [
          Account(id: card, type: AccountType.everyday),
          Account(id: savings, type: AccountType.savings),
        ],
        plan: [
          item('everyday', EverydaySpending(eur(1900)), from: '12-15'),
          item(
            'trip',
            Goal(
              name: 'Trip',
              accountId: savings,
              kind: GoalKind.asap,
              target: eur(1600),
              contribution: eur(1000),
            ),
            from: '12-15',
          ),
        ],
      ),
      at('12-10 12:00'),
    ).savings.single.forecast?.usual;

    // The first payout leaves 1000 - 900 + 2000 - 1900.
    final none = reached(const []);
    expect(
      reached([debt(_lent, 600, '12-04', expected: '12-12')])!.compareTo(none!),
      isNegative,
    );
    expect(
      reached([debt(_borrowed, 600, '12-04', expected: '2027-01-02')])!
          .compareTo(none),
      isPositive,
    );
  });

  test('a hold of an archived account lends nothing until it is back', () {
    FeedView feed({required bool isActive}) => FeedBuilder.build(
      _december(
        [
          debt(_borrowed, 150, '12-04', expected: '12-12', transactionId: 'tx'),
          debt(_borrowed, 10, '12-04', id: 'b', expected: '12-12'),
        ],
        accounts: [
          const Account(id: card, type: AccountType.everyday),
          Account(id: cash, type: AccountType.everyday, isActive: isActive),
        ],
        transactions: [
          tx(
            150,
            '12-04 10:00',
            account: cash,
            status: TransactionStatus.hold,
            assignment: const Debt('debt'),
          ),
        ],
      ),
      at('12-10 12:00'),
    );

    expect(_mine(feed(isActive: true)), [
      'robin, 2026-12-12: -10',
      'robin, 2026-12-12: -150',
    ]);
    expect(_mine(feed(isActive: false)), ['robin, 2026-12-12: -10']);
  });
}
