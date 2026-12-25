import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/balance_calculator.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

Money? _available(UserState state, [String account = card]) =>
    BalanceCalculator.current(state, account)?.available;

void main() {
  test('S-1f: notification carries a balance', () {
    // AC-72: an expense without a balance after the snapshot.
    expect(
      _available(
        state(
          snapshots: [balance(1000, '12-15 10:00')],
          transactions: [tx(-50, '12-15 12:00')],
        ),
      ),
      eur(950),
    );

    // AC-73: the balance came with the expense. The bank can give the expense
    // a later time than the notification.
    for (final time in ['12:00', '12:05']) {
      expect(
        _available(
          state(
            snapshots: [
              balance(1000, '12-15 10:00'),
              balance(950, '12-15 12:00', transactionId: 'coffee'),
            ],
            transactions: [tx(-50, '12-15 $time', id: 'coffee')],
          ),
        ),
        eur(950),
        reason: time,
      );
    }
  });

  group('S-9f:', () {
    final yesterday = statement(1000, end: '12-15');
    final today = balance(
      950,
      '12-15 09:00',
      source: BalanceSource.notification,
    );

    test('the freshest snapshot wins, a statement is the end of its day', () {
      // AC-57: yesterday's statement, then a notification of today.
      final before = BalanceCalculator.current(
        state(snapshots: [today, yesterday]),
        card,
      )!;
      expect(before.available, eur(950));
      expect(before.source, BalanceSource.notification);
      expect(before.asOf, at('12-15 09:00'));
      expect(before.posted, isNull);

      // A statement for today is the truth, whatever the order of the import.
      final after = BalanceCalculator.current(
        state(
          snapshots: [
            statement(1000, end: '12-16'),
            today,
          ],
        ),
        card,
      )!;
      expect(after.available, eur(1000));
      expect(after.posted, eur(1000));
      expect(after.source, BalanceSource.statement);
      // It shows the date of the statement, not the next day.
      expect(after.asOf, DateTime.utc(2026, 12, 15, 23, 59, 59));

      // AC-125: and the notification of the next day again.
      expect(
        _available(
          state(
            snapshots: [
              balance(950, '12-15 20:00'),
              statement(1000, end: '12-16'),
              balance(980, '12-16 09:00'),
            ],
          ),
        ),
        eur(980),
      );
      // An exact moment at midnight is already the next day.
      expect(
        _available(
          state(
            snapshots: [
              balance(980, '12-16 00:00'),
              statement(1000, end: '12-16'),
            ],
          ),
        ),
        eur(980),
      );
    });

    test('of equal moments the one recorded later wins', () {
      final first = balance(1, '12-15 10:00', recorded: '12-15 10:01');
      final second = balance(2, '12-15 10:00', recorded: '12-15 10:02');

      expect(_available(state(snapshots: [first, second])), eur(2));
      expect(_available(state(snapshots: [second, first])), eur(2));
    });

    test('a hold is subtracted from a posted balance once', () {
      // AC-124.
      final holds = [
        tx(-40, '12-15 18:00', id: 'a', status: TransactionStatus.hold),
        tx(-60, '12-16 10:00', id: 'b', status: TransactionStatus.hold),
      ];
      final result = BalanceCalculator.current(
        state(
          snapshots: [statement(1000, end: '12-16')],
          transactions: holds,
        ),
        card,
      )!;
      expect(result.available, eur(900));
      expect(result.posted, eur(1000));
      expect(result.holds, eur(-100));

      // An available balance already has the hold before it.
      expect(
        _available(
          state(snapshots: [balance(1000, '12-15 23:00')], transactions: holds),
        ),
        eur(940),
      );

      // A cancelled hold does not count.
      expect(
        _available(
          state(
            snapshots: [statement(1000, end: '12-16')],
            transactions: [
              holds.first,
              tx(-60, '12-16 10:00', status: TransactionStatus.cancelled),
            ],
          ),
        ),
        eur(960),
      );
    });

    test('the posted balance grows with what was posted after it', () {
      final result = BalanceCalculator.current(
        state(
          snapshots: [statement(1000, end: '12-16')],
          transactions: [
            tx(-5, '12-15', id: 'a'),
            tx(-10, '12-16', id: 'b'),
            tx(-20, '12-16 10:00', id: 'c', status: TransactionStatus.hold),
          ],
        ),
        card,
      )!;

      expect(result.posted, eur(990));
      expect(result.available, eur(970));
    });

    test('statement lines up to the day of the snapshot change nothing', () {
      // AC-74: for a snapshot at noon and one at the end of the day.
      for (final snapshot in [
        balance(1000, '12-15 12:00'),
        statement(1000, end: '12-16'),
      ]) {
        expect(
          _available(
            state(
              snapshots: [snapshot],
              transactions: [
                tx(-10, '12-14', id: 'a'),
                tx(-20, '12-15', id: 'b'),
                tx(-40, '12-16', id: 'c'),
              ],
            ),
          ),
          eur(960),
        );
      }
    });
  });

  test('a transaction at the moment of the snapshot is in it', () {
    UserState with_(String time) => state(
      snapshots: [balance(1000, '12-15 12:00')],
      transactions: [tx(-50, '12-15 $time')],
    );

    expect(_available(with_('12:00')), eur(1000));
    expect(_available(with_('12:01')), eur(950));
  });

  test('a date without a time is compared in the time zone of the user', () {
    // 23:30 in UTC on the 15th is already the 16th in Berlin.
    UserState in_(String timeZone) => state(
      timeZone: timeZone,
      snapshots: [balance(1000, '12-15 23:30')],
      transactions: [tx(-50, '12-16')],
    );

    expect(_available(in_('Etc/UTC')), eur(950));
    expect(_available(in_('Europe/Berlin')), eur(1000));
  });

  group('a possible duplicate', () {
    // AC-75: 45 from a notification, then the same from a statement.
    UserState with_({
      bool isFirstDeleted = false,
      List<ReviewItem> reviewItems = const [
        ReviewItem(
          id: 'item',
          kind: ReviewItemKind.duplicate,
          transactionId: 'second',
          otherTransactionId: 'first',
        ),
      ],
    }) => state(
      snapshots: [balance(1000, '12-15 10:00')],
      transactions: [
        tx(-45, '12-15 12:00', id: 'first', isDeleted: isFirstDeleted),
        tx(-47, '12-16', id: 'second'),
      ],
      reviewItems: reviewItems,
    );

    test('S-19b: counts once, the first one, until the user decides', () {
      expect(_available(with_()), eur(955));
      expect(_available(with_(reviewItems: [])), eur(908));
    });

    test('counts when the first one is no longer there', () {
      expect(_available(with_(isFirstDeleted: true)), eur(953));
    });

    test('is in a balance that has any of its records', () {
      // The user looks at the clock later than the bank.
      UserState entered({String? mergedInto}) => state(
        snapshots: [balance(955, '12-15 10:00')],
        transactions: [
          tx(-45, '12-15 10:20', id: 'first', source: BalanceSource.manual),
          tx(-45, '12-15 10:00', id: 'second', mergedInto: mergedInto),
        ],
        reviewItems: [
          if (mergedInto == null)
            const ReviewItem(
              id: 'item',
              kind: ReviewItemKind.duplicate,
              transactionId: 'second',
              otherTransactionId: 'first',
            ),
        ],
      );

      expect(_available(entered()), eur(955));
      expect(_available(entered(mergedInto: 'first')), eur(955));
      expect(_available(entered(mergedInto: 'other')), eur(910));
    });

    test('a line of another day says when it was', () {
      UserState on(String line) => state(
        snapshots: [balance(955, '12-15 10:00')],
        transactions: [
          tx(-45, '12-15 12:00', id: 'first', source: BalanceSource.manual),
          tx(
            -45,
            line,
            id: 'line',
            source: BalanceSource.statement,
            mergedInto: 'first',
          ),
        ],
      );

      expect(_available(on('12-14')), eur(955));
      expect(_available(on('12-15')), eur(910));
      expect(_available(on('12-16')), eur(910));
    });

    test('a hold with its posting is not in the posted balance between', () {
      UserState posted(String moment) => state(
        snapshots: [balance(1000, moment, isPosted: true)],
        transactions: [
          tx(-45, '12-15 10:00', id: 'a', status: TransactionStatus.hold),
          tx(-45, '12-15 12:00', id: 'b', mergedInto: 'a'),
        ],
      );

      expect(_available(posted('12-15 11:00')), eur(955));
      expect(_available(posted('12-15 12:00')), eur(1000));
    });
  });

  test('a discrepancy is in its snapshot, whatever its time', () {
    // 1300 was calculated, the statement says 1000: an expense of 300. Its time
    // is that of the snapshot, or the moment when it was found.
    for (final time in ['12-16 00:00', '12-18 09:00', '12-17']) {
      final found = state(
        snapshots: [
          balance(1300, '12-14 10:00', id: 'first'),
          statement(1000, end: '12-16'),
        ],
        transactions: [tx(-300, time, discrepancyOf: 'statement')],
      );
      final current = BalanceCalculator.current(found, card)!;

      expect(current.available, eur(1000), reason: time);
      expect(current.posted, eur(1000), reason: time);

      // Also in each snapshot after its own.
      final later = state(
        snapshots: [...found.snapshots, balance(900, '12-17 10:00')],
        transactions: found.transactions,
      );
      expect(_available(later), eur(900), reason: time);
    }
  });

  test('merged and deleted transactions do not count', () {
    expect(
      _available(
        state(
          snapshots: [balance(1000, '12-15 10:00')],
          transactions: [
            tx(-1, '12-16', id: 'a', mergedInto: 'b'),
            tx(-2, '12-16', id: 'b', isDeleted: true),
            tx(-4, '12-16', id: 'c'),
          ],
        ),
      ),
      eur(996),
    );
  });

  test('accounts do not mix, and one without a balance has none', () {
    final both = state(
      snapshots: [balance(1000, '12-15 10:00')],
      transactions: [tx(-50, '12-16', account: cash)],
    );

    expect(_available(both), eur(1000));
    expect(_available(both, cash), isNull);
  });

  test('calculatedAt knows nothing of what came later', () {
    final all = state(
      snapshots: [balance(1000, '12-10 10:00'), balance(500, '12-20 10:00')],
      transactions: [
        tx(-10, '12-14 23:59', id: 'a'),
        tx(-20, '12-15 00:00', id: 'b'),
        tx(-40, '12-14', id: 'c'),
        tx(-80, '12-15', id: 'd'),
      ],
    );
    Money? before(String date) => BalanceCalculator.calculatedAt(
      all,
      card,
      SnapshotMoment(at('$date 00:00'), 0),
    );

    // Midnight belongs to the 15th.
    expect(before('12-15'), eur(950));
    expect(before('12-16'), eur(850));
    expect(before('12-21'), eur(500));
    expect(before('12-10'), isNull);
  });
}
