import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_server/src/engine/everyday_spending.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

const _pot = ToSavings([]);
const _accounts = [
  Account(id: card, type: AccountType.everyday),
  Account(id: cash, type: AccountType.everyday),
  Account(id: savings, type: AccountType.savings),
];

/// From the payout of November 15, confirmed on that day.
final _regular = PeriodRef(
  id: 'regular',
  kind: PeriodKind.regular,
  start: day('11-15'),
  end: day('12-15'),
);

/// The numbers of AC-78 on the card, and an empty cash account.
UserState _month({
  List<Transaction> more = const [],
  List<Transfer> transfers = const [],
  List<SharedRecord> shared = const [],
}) => state(
  accounts: _accounts,
  snapshots: [
    balance(1000, '11-14 20:00'),
    balance(0, '11-14 20:00', account: cash),
    balance(5000, '11-14 20:00', account: savings),
    balance(1500, '12-14 20:00'),
  ],
  transactions: [
    tx(2000, '11-15 09:00', id: 'payout', assignment: const Payout('p')),
    tx(-300, '11-20 10:00', id: 'pot', transferId: 'pot'),
    tx(300, '11-20 10:00', id: 'in', account: savings, transferId: 'pot'),
    tx(-400, '11-21 10:00', id: 'tv', assignment: const LargeOther()),
    tx(20, '11-22 10:00', id: 'refund'),
    ...more,
  ],
  transfers: [
    const Transfer(id: 'pot', assignment: _pot),
    ...transfers,
  ],
  shared: shared,
);

/// A record of a ledger: the joint payer owes the user [claim] more.
SharedRecord _record(num claim, String date, {String? of}) => SharedRecord(
  id: 'record',
  pairId: 'pair',
  claim: eur(claim),
  date: day(date),
  transactionId: of,
);

void main() {
  test("S-5b: period's actual everyday spending", () {
    expect(EverydaySpending.actual(_month(), _regular), eur(800));

    // 100 to the cash account and back.
    final moved = _month(
      more: [
        for (final (id, amount, moment) in [
          ('there', 100, '11-23 10:00'),
          ('back', -100, '11-25 10:00'),
        ]) ...[
          tx(-amount, moment, id: '$id card', transferId: id),
          tx(amount, moment, id: '$id cash', account: cash, transferId: id),
        ],
      ],
      transfers: const [
        Transfer(id: 'there', assignment: OwnTransfer()),
        Transfer(id: 'back', assignment: OwnTransfer()),
      ],
    );
    expect(EverydaySpending.actual(moved, _regular), eur(800));

    // One way: the money lies on the other everyday account.
    final oneWay = _month(
      more: [
        tx(-100, '12-14 21:00', id: 'out', transferId: 'x'),
        tx(100, '12-14 21:00', id: 'in2', account: cash, transferId: 'x'),
      ],
      transfers: const [Transfer(id: 'x', assignment: OwnTransfer())],
    );
    expect(EverydaySpending.actual(oneWay, _regular), eur(800));
  });

  test('what is not reviewed and what is marked everyday is everyday', () {
    final state = _month(
      more: [
        tx(-50, '12-14 21:00', id: 'a'),
        tx(-30, '12-14 21:00', id: 'b', assignment: const Everyday()),
      ],
    );

    expect(EverydaySpending.actual(state, _regular), eur(880));
  });

  group('AC-66: with a joint payer', () {
    // (what, transactions, record, how much more is spent)
    for (final (name, more, record, spent) in [
      (
        'a purchase of 100, a half of it each',
        [tx(-100, '12-14 21:00', id: 'a', assignment: const Shared('record'))],
        _record(50, '12-14', of: 'a'),
        50,
      ),
      (
        'one from a savings account',
        [
          tx(
            -100,
            '12-14 21:00',
            id: 'a',
            account: savings,
            assignment: const Shared('record'),
          ),
        ],
        _record(50, '12-14', of: 'a'),
        0,
      ),
      (
        'a settlement that was sent',
        [
          tx(
            -80,
            '12-14 21:00',
            id: 'a',
            assignment: const Settlement('record'),
          ),
        ],
        _record(80, '12-14', of: 'a'),
        0,
      ),
      (
        'one that came less a fee of 1',
        [
          tx(
            79,
            '12-14 21:00',
            id: 'a',
            assignment: const Settlement('record'),
          ),
        ],
        _record(-80, '12-14', of: 'a'),
        0,
      ),
      (
        'one that was sent with a fee of 1',
        [
          tx(
            -81,
            '12-14 21:00',
            id: 'a',
            assignment: const Settlement('record'),
          ),
        ],
        _record(80, '12-14', of: 'a'),
        1,
      ),
      (
        'one that was sent with less than it says',
        [
          tx(
            -30,
            '12-14 21:00',
            id: 'a',
            assignment: const Settlement('record'),
          ),
        ],
        _record(80, '12-14', of: 'a'),
        0,
      ),
      (
        'a purchase that was less than the part of the other one',
        [tx(-30, '12-14 21:00', id: 'a', assignment: const Shared('record'))],
        _record(50, '12-14', of: 'a'),
        0,
      ),
      // The transaction is where the money is counted, not the record.
      (
        'a record of another day than its transaction',
        [tx(-100, '12-14 21:00', id: 'a', assignment: const Shared('record'))],
        _record(50, '12-20', of: 'a'),
        50,
      ),
      (
        'what the other one has paid',
        <Transaction>[],
        _record(-30, '11-15'),
        30,
      ),
      ('that before the period', <Transaction>[], _record(-30, '11-14'), 0),
      ('that after the period', <Transaction>[], _record(-30, '12-15'), 0),
      // The other one has deleted it, or says it was paid the other way round.
      (
        'a purchase without its record',
        [tx(-100, '12-14 21:00', id: 'a', assignment: const Shared('gone'))],
        _record(-30, '12-14'),
        130,
      ),
      (
        'a purchase that the other one says to have paid',
        [tx(-100, '12-14 21:00', id: 'a', assignment: const Shared('record'))],
        _record(-50, '12-14', of: 'a'),
        150,
      ),
      // It is there as another record of the bank, which counts.
      (
        'a purchase that may be known already',
        [tx(-100, '12-14 21:00', id: 'a')],
        _record(50, '12-14', of: 'a'),
        50,
      ),
      (
        'one whose transaction is not known here',
        <Transaction>[],
        _record(50, '12-14', of: 'a'),
        0,
      ),
    ]) {
      test(name, () {
        final state = _month(more: more, shared: [record]);

        expect(EverydaySpending.actual(state, _regular), eur(800 + spent));
      });
    }
  });

  test('S-24f: a ledger in another currency is in no sum', () {
    final state = _month(
      shared: [
        _record(-50, '12-14'),
        SharedRecord(
          id: 'other',
          pairId: 'another',
          claim: Money(-7000, currencies['CZK']!),
          date: day('12-14'),
        ),
      ],
    );

    expect(EverydaySpending.actual(state, _regular), eur(850));
  });

  test('what is outside the period does not count', () {
    final state = _month(
      more: [
        tx(-7, '11-14 23:59', id: 'a', assignment: const LargeOther()),
        tx(-11, '11-14 23:59', id: 'b'),
        tx(-13, '12-15 00:00', id: 'c', assignment: const LargeOther()),
        tx(-17, '12-15 00:00', id: 'd'),
      ],
    );

    // The two of the 14th make the balance at the start 982.
    expect(EverydaySpending.actual(state, _regular), eur(782));
  });

  test('the open period ends with the current balance', () {
    final open = PeriodRef(
      id: 'open',
      kind: PeriodKind.regular,
      start: day('12-15'),
    );
    final state = _month(
      more: [
        tx(1000, '12-15 09:00', id: 'a', assignment: const Payout('p2')),
        tx(-25, '12-16 09:00', id: 'b'),
      ],
    );

    expect(EverydaySpending.actual(state, open), eur(25));
  });

  test('the initial period starts from the entered balances', () {
    final entered = state(
      accounts: _accounts,
      snapshots: [
        balance(1000, '12-03 10:00'),
        // Created later.
        balance(200, '12-10 10:00', account: cash),
      ],
      transactions: [
        tx(-60, '12-04 10:00', id: 'a'),
        tx(-400, '12-05 10:00', id: 'b', assignment: const LargeOther()),
        // In the entered balances already.
        tx(-500, '12-02', id: 'c', assignment: const LargeOther()),
        tx(-5, '12-11 10:00', id: 'd', account: cash),
      ],
    );

    expect(EverydaySpending.actual(entered, initialPeriod('12-03')), eur(65));
  });

  test('an account created in the period starts from its first balance', () {
    final created = state(
      accounts: _accounts,
      snapshots: [
        balance(150, '12-10 10:00', account: cash),
        balance(200, '12-05 12:00', account: cash, transactionId: 'gift'),
      ],
      transactions: [
        // The bank gives it a later time than the notification with the balance.
        tx(
          70,
          '12-05 12:01',
          id: 'gift',
          account: cash,
          assignment: const LargeOther(),
        ),
        tx(
          -30,
          '12-06 10:00',
          id: 'chair',
          account: cash,
          assignment: const LargeOther(),
        ),
      ],
    );

    // 200 - 30 - 150.
    expect(EverydaySpending.actual(created, initialPeriod('12-03')), eur(20));
  });

  test('a transfer marked as everyday is everyday', () {
    UserState with_(Assignment? assignment) => _month(
      more: [tx(-50, '12-14 21:00', id: 'out', transferId: 'x')],
      transfers: [Transfer(id: 'x', assignment: assignment)],
    );

    expect(
      EverydaySpending.actual(with_(const Everyday()), _regular),
      eur(850),
    );
    expect(EverydaySpending.actual(with_(null), _regular), eur(800));
  });

  test('a discrepancy of the last statement is in its period', () {
    // The balance of the end of December 14 is 300 less than was calculated.
    final found = state(
      snapshots: [
        balance(1000, '11-14 20:00'),
        statement(700, end: '12-15'),
      ],
      transactions: [
        tx(
          -300,
          '12-15 00:00',
          assignment: const LargeOther(),
          discrepancyOf: 'statement',
        ),
      ],
    );
    final next = PeriodRef(
      id: 'next',
      kind: PeriodKind.regular,
      start: day('12-15'),
    );

    expect(EverydaySpending.actual(found, _regular), eur(0));
    expect(EverydaySpending.actual(found, next), eur(0));
  });

  test('an account created after the period and no accounts are zero', () {
    final later = state(snapshots: [balance(1000, '12-20 10:00')]);

    expect(EverydaySpending.actual(later, _regular), eur(0));
    expect(EverydaySpending.actual(state(accounts: []), _regular), eur(0));
  });
}
