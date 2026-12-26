import 'dart:math';

import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/time_zone.dart';
import 'package:vektor_server/src/engine/user_state.dart';
import 'package:vektor_server/src/ledger/discrepancy_resolver.dart';
import 'package:vektor_server/src/ledger/duplicate_matcher.dart';
import 'package:vektor_server/src/ledger/transfer_matcher.dart';
import 'package:vektor_server/src/ledger/transfer_rules.dart';

import '../support/user_state.dart';

const _accounts = [
  Account(id: card, type: AccountType.everyday),
  Account(id: cash, type: AccountType.everyday),
  Account(id: savings, type: AccountType.savings),
];
const _rent = 'rent';

const _notification = BalanceSource.notification;
const _statement = BalanceSource.statement;
const _manual = BalanceSource.manual;

UserState _with(
  List<Transaction> transactions, {
  List<ReviewItem> reviewItems = const [],
  List<(String, String)> dismissedPairs = const [],
}) => state(
  accounts: _accounts,
  transactions: transactions,
  reviewItems: reviewItems,
  dismissedPairs: dismissedPairs,
);

/// A line of a statement: it has only a date.
Transaction _line(
  num amount,
  String date, {
  String id = 'line',
  String? mergedInto,
  String key = 'key',
  String import = 'import',
}) => tx(
  amount,
  date,
  id: id,
  source: _statement,
  mergedInto: mergedInto,
  statementKey: key,
  importId: import,
);

ReviewItem _duplicate(String later, String first) => ReviewItem(
  id: '$later-$first',
  kind: ReviewItemKind.duplicate,
  transactionId: later,
  otherTransactionId: first,
);

String? _pair(Transaction t, List<Transaction> others) =>
    TransferMatcher.pair(_with(others), t)?.id;

String? _candidate(Transaction t, List<Transaction> others) =>
    DuplicateMatcher.candidate(_with(others), t)?.id;

String? _hold(Transaction posting, List<Transaction> others) =>
    DuplicateMatcher.holdFor(_with(others), posting)?.id;

/// The rent of 300 is due on December 8, the payout on the 15th.
FeedView _december(
  List<Transaction> transactions, {
  List<PlanItem>? planItems,
  List<ItemMark> marks = const [],
  List<Deviation> deviations = const [],
  String now = '12-12 12:00',
}) => FeedBuilder.build(
  state(
    accounts: _accounts,
    snapshots: [balance(1000, '12-14 10:00')],
    transactions: transactions,
    planItems: planItems ?? [item(_rent, payment(300))],
    periods: [initialPeriod('12-03', next: '12-15')],
    itemMarks: marks,
    deviations: deviations,
  ),
  at(now),
);

List<(String, String, String)> _suggested(FeedView feed) => [
  for (final suggestion in feed.suggestions)
    if (suggestion case PaymentMatch(
      :final itemId,
      :final occurrence,
      :final transactionId,
    ))
      (itemId, '$occurrence', transactionId),
];

void main() {
  test('S-5a: a matching transaction appears', () {
    // AC-79, AC-164: the payment.
    for (final (amount, date, isOffered) in [
      (-290, '12-11 12:00', true),
      (-280, '12-11 12:00', false),
      (-290, '12-12 12:00', false),
      (-290, '12-05 12:00', true),
      (-290, '12-04 12:00', false),
      (-285, '12-11 23:59', true),
      (-284.99, '12-11 12:00', false),
      (-315, '12-11 12:00', true),
      (-315.01, '12-11 12:00', false),
      (290, '12-08 12:00', false),
    ]) {
      final feed = _december([tx(amount, date)]);
      expect(_suggested(feed), [
        if (isOffered) (_rent, '2026-12-08', 'tx'),
      ], reason: '$amount on $date');
      // It is not paid until the user confirms it.
      expect(feed.canSpend.untilPayout, eur(700));
    }

    // The two sides of a transfer.
    for (final (date, isPair) in [
      ('12-08', true),
      ('12-11', true),
      ('12-14', true),
      ('12-07', false),
      ('12-15', false),
    ]) {
      final debit = tx(-100, date, id: 'debit');
      final credit = tx(100, '12-11', id: 'credit', account: savings);
      expect(_pair(credit, [debit]), isPair ? 'debit' : null, reason: date);
      expect(_pair(debit, [credit]), isPair ? 'credit' : null, reason: date);
    }

    // A notification and a statement line.
    for (final (date, isCandidate) in [
      ('12-08', true),
      ('12-14', true),
      ('12-07', false),
      ('12-15', false),
    ]) {
      expect(
        _candidate(_line(-45, date), [tx(-45, '12-11 12:00')]),
        isCandidate ? 'tx' : null,
        reason: date,
      );
    }
  });

  test('S-19c: purchase currency differs, or other identifiers', () {
    for (final (notified, posted, date, isCandidate) in [
      (50, 54, '12-12', true),
      (50, 56, '12-12', false),
      (50, 54, '12-14', false),
      (49.5, 55, '12-12', true),
      (49.49, 55, '12-12', false),
      // More than the posting.
      (60.5, 55, '12-12', true),
      (60.51, 55, '12-12', false),
    ]) {
      final notification = tx(-notified, '12-10 12:00');
      final line = _line(-posted, date);
      final expected = isCandidate ? isNotNull : isNull;
      final reason = '$notified and $posted on $date';
      expect(_candidate(line, [notification]), expected, reason: reason);
      // The statement came first: the part is still that of the posting.
      expect(_candidate(notification, [line]), expected, reason: reason);
    }

    // AC-123.
    expect(
      _candidate(tx(-45, '12-11 12:00', id: 'new', notificationKey: 'b'), [
        tx(-45, '12-10 12:00', notificationKey: 'a'),
      ]),
      isNull,
    );
  });

  test('days are those of the user, also when the clock changes', () {
    // Summer time ended in Berlin on October 25.
    final berlin = TimeZone('Europe/Berlin');
    Transaction on(num amount, String moment, String account) {
      final occurredAt = DateTime.parse(moment).toUtc();

      return Transaction(
        id: account,
        accountId: account,
        amount: eur(amount),
        source: _notification,
        occurredAt: occurredAt,
        occurredOn: berlin.dateOf(occurredAt),
      );
    }

    // The first minute of the 23rd and the last one of the 26th.
    final debit = on(-100, '2026-10-23T00:00:00+02:00', card);
    expect(_pair(on(100, '2026-10-26T23:59:00+01:00', savings), [debit]), card);
    // A minute later it is the 27th, in UTC still the 26th.
    expect(_pair(on(100, '2026-10-27T00:00:00+01:00', savings), [debit]), null);
  });

  group('TransferMatcher', () {
    final credit = tx(100, '12-11 12:00', id: 'credit', account: savings);

    test('needs another account, the opposite sign and the same amount', () {
      expect(_pair(credit, [tx(-100, '12-11', account: savings)]), isNull);
      expect(_pair(credit, [tx(100, '12-11')]), isNull);
      expect(_pair(credit, [tx(-99.99, '12-11')]), isNull);
      expect(_pair(credit, []), isNull);
      expect(_pair(tx(0, '12-11'), [tx(0, '12-11', account: cash)]), isNull);
    });

    test('takes what is not part of anything else', () {
      Transaction debit({
        TransactionStatus status = TransactionStatus.posted,
        Assignment? assignment,
        String? mergedInto,
        bool isDeleted = false,
        String? discrepancyOf,
      }) => tx(
        -100,
        '12-11',
        status: status,
        assignment: assignment,
        mergedInto: mergedInto,
        isDeleted: isDeleted,
        discrepancyOf: discrepancyOf,
      );

      for (final free in [
        debit(status: TransactionStatus.hold),
        debit(assignment: const Everyday()),
      ]) {
        expect(_pair(credit, [free]), 'tx');
      }

      for (final taken in [
        debit(status: TransactionStatus.cancelled),
        // The user has said what it was for.
        debit(assignment: const LargeOther()),
        debit(mergedInto: 'other'),
        debit(isDeleted: true),
        debit(discrepancyOf: 'balance'),
      ]) {
        expect(_pair(credit, [taken]), isNull);
      }
      expect(
        _pair(tx(100, '12-11', account: savings, assignment: OtherIncome()), [
          debit(),
        ]),
        isNull,
      );
    });

    test('skips an archived account', () {
      const archived = Account(
        id: savings,
        type: AccountType.savings,
        isActive: false,
      );
      final others = state(
        accounts: [_accounts.first, archived],
        transactions: [tx(100, '12-08', id: 'other', account: savings)],
      );

      expect(TransferMatcher.pair(others, tx(-100, '12-08')), isNull);
    });

    test('adds the second side to a transfer with one', () {
      final debit = tx(-100, '12-11', transferId: 'transfer');
      expect(_pair(credit, [debit]), 'tx');

      final both = [
        debit,
        tx(100, '12-11', id: 'in', account: cash, transferId: 'transfer'),
      ];
      expect(_pair(credit, both), isNull);
    });

    test('takes the nearest day, then the earlier one, then by the id', () {
      final all = [
        tx(-100, '12-13', id: 'c'),
        tx(-100, '12-12', id: '0'),
        tx(-100, '12-10', id: 'z'),
        tx(-100, '12-10', id: 'a', account: cash),
      ];

      for (final others in [all, all.reversed.toList()]) {
        expect(_pair(credit, others), 'a');
      }
      expect(_pair(credit, all.sublist(0, 2)), '0');
    });
  });

  test('S-7g: a side joins only a transfer that waits for its account', () {
    for (final (waitsFor, isJoined) in [
      (null, true),
      (card, true),
      (cash, false),
    ]) {
      final waiting = state(
        accounts: _accounts,
        transactions: [
          tx(100, '12-10', id: 'in', account: savings, transferId: 't'),
        ],
        transfers: [
          Transfer(
            id: 't',
            creditId: 'in',
            otherAccountId: waitsFor,
            assignment: const OwnTransfer(),
          ),
        ],
      );
      final debit = tx(-100, '12-10', id: 'out');

      expect(
        TransferMatcher.pair(waiting, debit)?.id,
        isJoined ? 'in' : null,
        reason: '$waitsFor',
      );
      // Only on the account that the user has named.
      for (final (named, isFound) in [(savings, isJoined), (cash, false)]) {
        expect(
          TransferMatcher.pair(waiting, debit, otherAccountId: named)?.id,
          isFound ? 'in' : null,
          reason: '$waitsFor, $named',
        );
      }
    }
  });

  group('TransferRules', () {
    TransferRule rule(num amount, {String to = savings, String? from}) =>
        TransferRule(
          toAccountId: to,
          fromAccountId: from,
          amount: eur(amount),
          target: SavingsTarget.cushion,
        );
    final credit = tx(100, '12-11', id: 'credit', account: savings);
    final debit = tx(-100, '12-11', id: 'debit');

    test('need the exact amount and the account', () {
      final toSavings = rule(100);

      expect(TransferRules.match([toSavings], credit: credit), toSavings);
      expect(
        TransferRules.match([toSavings], debit: debit, credit: credit),
        toSavings,
      );
      for (final other in [
        rule(99.99),
        rule(100.01),
        rule(100, to: cash),
        rule(100, from: cash),
      ]) {
        expect(
          TransferRules.match([other], debit: debit, credit: credit),
          isNull,
        );
      }
      expect(TransferRules.match([], credit: credit), isNull);
    });

    test('with a source also take a debit without its credit', () {
      final fromCard = rule(100, from: card);

      expect(TransferRules.match([fromCard], debit: debit), fromCard);
      expect(
        TransferRules.match([fromCard], debit: debit, credit: credit),
        fromCard,
      );
      expect(TransferRules.match([rule(100, from: cash)], debit: debit), null);
      expect(TransferRules.match([rule(100)], debit: debit), isNull);
      // The source is not known yet.
      expect(TransferRules.match([fromCard], credit: credit), isNull);
    });

    test('with a source go first, then the first of the list', () {
      final any = rule(100);
      final second = rule(100);
      final fromCard = rule(100, from: card);

      expect(TransferRules.match([any, second], credit: credit), same(any));
      expect(
        TransferRules.match([any, fromCard], debit: debit, credit: credit),
        same(fromCard),
      );
      // It is not known where the money went.
      final toCash = rule(100, to: cash, from: card);
      expect(TransferRules.match([fromCard, toCash], debit: debit), isNull);
    });
  });

  group('DuplicateMatcher.candidate', () {
    test('needs another source, the same account and amount', () {
      final manual = tx(-45, '12-10 12:00', source: _manual);

      expect(_candidate(tx(-45, '12-11 12:00', id: 'new'), [manual]), 'tx');
      expect(_candidate(_line(-45, '12-11'), [manual]), 'tx');
      // 10 % are only for the currency of a purchase.
      expect(_candidate(_line(-45.01, '12-11'), [manual]), isNull);
      expect(
        _candidate(tx(-45.01, '12-11 12:00', id: 'new'), [manual]),
        isNull,
      );
      expect(
        _candidate(tx(-45, '12-11 12:00', id: 'new', source: _manual), [
          manual,
        ]),
        isNull,
      );
      expect(
        _candidate(tx(-45, '12-10 12:00', id: 'new', account: cash), [manual]),
        isNull,
      );
      expect(_candidate(_line(45, '12-11'), [manual]), isNull);
      expect(_candidate(_line(50, '12-11'), [tx(-50, '12-11')]), isNull);
    });

    test('takes a line of a re-issued statement', () {
      final first = _line(-45, '12-10', id: 'first', key: 'a', import: '1');
      String? of(
        num amount,
        String date, {
        String key = 'b',
        String by = '2',
      }) => _candidate(_line(amount, date, key: key, import: by), [first]);

      expect(of(-45, '12-10'), 'first');
      expect(of(-45, '12-11'), isNull);
      expect(of(-45.01, '12-10'), isNull);
      // Two purchases of one file, and the same line.
      expect(of(-45, '12-10', by: '1'), isNull);
      expect(of(-45, '12-10', key: 'a'), isNull);
    });

    test('skips what does not count and the pairs called different', () {
      for (final other in [
        tx(-45, '12-10', status: TransactionStatus.cancelled),
        tx(-45, '12-10', isDeleted: true),
        tx(-45, '12-10', mergedInto: 'other'),
        tx(-45, '12-10', discrepancyOf: 'balance'),
      ]) {
        expect(_candidate(_line(-45, '12-10'), [other]), isNull);
      }

      for (final pair in [('line', 'tx'), ('tx', 'line')]) {
        final others = [tx(-45, '12-10'), tx(-45, '12-12', id: 'next')];
        final found = DuplicateMatcher.candidate(
          _with(others, dismissedPairs: [pair]),
          _line(-45, '12-10'),
        );
        expect(found?.id, 'next');
      }
    });

    test('gives each of two equal purchases its own line', () {
      final purchases = [tx(-45, '12-10', id: 'a'), tx(-45, '12-10', id: 'b')];
      final second = _line(-45, '12-10', id: 'second', key: 'b');
      expect(_candidate(_line(-45, '12-10'), purchases), 'a');

      // The first line waits for the user, or is merged already.
      final waiting = _with(
        [...purchases, _line(-45, '12-10')],
        reviewItems: [_duplicate('line', 'a')],
      );
      expect(DuplicateMatcher.candidate(waiting, second)?.id, 'b');
      expect(
        _candidate(second, [
          ...purchases,
          _line(-45, '12-10', mergedInto: 'a'),
        ]),
        'b',
      );

      expect(
        _candidate(tx(-45, '12-10', id: 'new'), [
          _line(-45, '12-10'),
          tx(-45, '12-10', source: _manual, mergedInto: 'line'),
        ]),
        'line',
      );

      // Another import can bring the same line again.
      expect(
        _candidate(_line(-45, '12-10', id: 'new', import: 'next'), [
          purchases.first,
          _line(-45, '12-10', mergedInto: 'a'),
        ]),
        'a',
      );

      // A third source is one more record of the same purchase.
      final manual = tx(-45, '12-10', id: 'manual', source: _manual);
      expect(DuplicateMatcher.candidate(waiting, manual)?.id, 'a');
    });

    test('takes the nearest amount, then the nearest day', () {
      final all = [
        tx(-50, '12-11', id: 'other amount'),
        tx(-54, '12-08', id: 'far'),
        tx(-54, '12-09', id: 'near'),
      ];

      for (final others in [all, all.reversed.toList()]) {
        expect(_candidate(_line(-54, '12-11'), others), 'near');
      }
    });

    test('two phones of the user show one purchase', () {
      Transaction shown(
        String id,
        String? phone, {
        num amount = -45,
        String on = '12-10',
        String account = card,
      }) => tx(amount, on, id: id, deviceId: phone, account: account);
      final others = [shown('first', 'a')];

      expect(_candidate(shown('new', 'b'), others), 'first');
      expect(_candidate(shown('new', 'b', on: '12-13'), others), 'first');
      expect(_candidate(shown('new', 'b', on: '12-14'), others), isNull);
      expect(_candidate(shown('new', 'b', amount: -46), others), isNull);
      expect(_candidate(shown('new', 'b', account: cash), others), isNull);
      // AC-123: one phone shows a purchase once. Without a phone nobody knows.
      expect(_candidate(shown('new', 'a', on: '12-11'), others), isNull);
      expect(_candidate(shown('new', null), others), isNull);
    });

    test('is not the transaction itself', () {
      final line = _line(-45, '12-10');
      expect(_candidate(line, [line]), isNull);
    });
  });

  group('DuplicateMatcher.holdFor', () {
    Transaction hold(
      num amount,
      String date, {
      String id = 'hold',
      String key = 'a',
      String account = card,
    }) => tx(
      amount,
      date,
      id: id,
      account: account,
      status: TransactionStatus.hold,
      notificationKey: key,
    );

    test('takes a hold like the line of a statement', () {
      for (final (amount, date, isHold) in [
        (-55, '12-10', true),
        (-55, '12-13', true),
        (-55, '12-07', true),
        (-55, '12-14', false),
        (-55.01, '12-10', false),
        (55, '12-10', false),
      ]) {
        expect(
          _hold(_line(amount, date), [hold(-49.5, '12-10')]),
          isHold ? 'hold' : null,
          reason: '$amount on $date',
        );
      }

      expect(
        _hold(_line(-55, '12-10'), [hold(-55, '12-10', account: cash)]),
        isNull,
      );
      // A posting is a possible duplicate, not a hold.
      expect(_hold(_line(-55, '12-10'), [tx(-55, '12-10')]), isNull);
    });

    test('takes the hold of the same notification', () {
      Transaction posted(
        num amount, {
        String? key = 'a',
        String on = '12-12',
      }) => tx(amount, on, id: 'posted', notificationKey: key);
      final holds = [hold(-45, '12-10')];

      expect(_hold(posted(-45), holds), 'hold');
      // The identifier is enough, whatever the days.
      expect(_hold(posted(-45, on: '12-20'), holds), 'hold');
      expect(_hold(posted(-45.01), holds), isNull);
      expect(_hold(posted(-45, key: 'b'), holds), isNull);
      expect(
        _hold(posted(-45, key: null), [
          tx(-45, '12-10', status: TransactionStatus.hold),
        ]),
        isNull,
      );
    });

    test('is only for a posting of the bank', () {
      final holds = [hold(-45, '12-10')];

      expect(_hold(hold(-45, '12-10', id: 'new'), holds), isNull);
      expect(
        _hold(tx(-45, '12-10', source: _manual, notificationKey: 'a'), holds),
        isNull,
      );
    });

    test('a hold that comes after its posting finds it', () {
      final posted = [
        tx(-45, '12-10 12:00', id: 'posted', notificationKey: 'a'),
      ];
      Transaction late(String when, {num amount = -45}) => tx(
        amount,
        when,
        id: 'hold',
        status: TransactionStatus.hold,
        notificationKey: 'a',
      );

      expect(_hold(late('12-10 11:00'), posted), 'posted');
      expect(_hold(late('12-10 12:00'), posted), 'posted');
      expect(_hold(late('12-10 12:01'), posted), isNull);
      expect(_hold(late('12-10 11:00', amount: -46), posted), isNull);
    });

    test('is found in what it is merged into', () {
      expect(
        _hold(tx(-45, '12-12', id: 'posted', notificationKey: 'a'), [
          tx(-45, '12-10', id: 'entered', source: _manual),
          tx(
            -45,
            '12-10',
            id: 'hold',
            status: TransactionStatus.hold,
            notificationKey: 'a',
            mergedInto: 'entered',
          ),
        ]),
        'entered',
      );
    });

    test('skips a hold that has a posting and one called different', () {
      final holds = [hold(-45, '12-10'), hold(-45, '12-12', id: 'next')];
      final second = _line(-45, '12-10', id: 'second');
      final waiting = _with(
        [...holds, _line(-45, '12-10')],
        reviewItems: [_duplicate('line', 'hold')],
      );
      expect(DuplicateMatcher.holdFor(waiting, second)?.id, 'next');

      final dismissed = _with(holds, dismissedPairs: [('second', 'hold')]);
      expect(DuplicateMatcher.holdFor(dismissed, second)?.id, 'next');
    });
  });

  test('an unknown income that is explained has nothing more to match', () {
    Transaction? decided(num left) => DiscrepancyResolver.decidedArrival(
      state(
        accounts: _accounts,
        snapshots: [balance(1300, '12-12 10:00', id: 'new')],
        transactions: [tx(left, '12-12 10:00', discrepancyOf: 'new')],
      ),
      tx(300, '12-11 10:00', id: 'late'),
    );

    expect(decided(300)?.id, 'tx');
    expect(decided(0), isNull);
  });

  group('the suggested payment', () {
    test('is an expense of the account that has no other meaning', () {
      for (final other in [
        tx(-300, '12-08', account: cash),
        tx(-300, '12-08', assignment: const LargeOther()),
        // It paid this payment, or another one.
        tx(-300, '12-08', assignment: PaymentPaid(_rent, day('12-08'))),
        tx(-300, '12-08', assignment: PaymentPaid('other', day('12-08'))),
        tx(-300, '12-08', status: TransactionStatus.cancelled),
      ]) {
        expect(_suggested(_december([other])), isEmpty);
      }

      expect(
        _suggested(
          FeedBuilder.build(
            state(
              transactions: [tx(-300, '12-08', transferId: 'transfer')],
              transfers: const [Transfer(id: 'transfer')],
              planItems: [item(_rent, payment(300))],
              periods: [initialPeriod('12-03', next: '12-15')],
            ),
            at('12-12 12:00'),
          ),
        ),
        isEmpty,
      );
    });

    test('can be everyday spending, as without a threshold or below it', () {
      final expense = tx(-300, '12-08', assignment: const Everyday());

      expect(_suggested(_december([expense])), [(_rent, '2026-12-08', 'tx')]);
    });

    test('can be the unknown expense of a new balance', () {
      final expense = tx(-300, '12-08', discrepancyOf: 'balance');

      expect(_suggested(_december([expense])), [(_rent, '2026-12-08', 'tx')]);
    });

    test('is for a payment marked as paid without a transaction', () {
      List<(String, String, String)> marked([String? transactionId]) =>
          _suggested(
            _december(
              [tx(-300, '12-08')],
              marks: [
                ItemMark(
                  item: ItemRef(_rent, day('12-08')),
                  kind: MarkKind.paid,
                  transactionId: transactionId,
                ),
              ],
            ),
          );

      expect(marked(), [(_rent, '2026-12-08', 'tx')]);
      expect(marked('other'), isEmpty);
    });

    test('is not skipped and has the amount of this period', () {
      final ref = ItemRef(_rent, day('12-08'));
      final expense = [tx(-300, '12-08')];

      for (final kind in [MarkKind.skipped, MarkKind.outside]) {
        final feed = _december(
          expense,
          marks: [ItemMark(item: ref, kind: kind)],
        );
        expect(_suggested(feed), isEmpty, reason: kind.name);
      }

      final raised = [
        Deviation(
          id: 'deviation',
          periodId: 'initial',
          item: ref,
          change: SetAmount(eur(400)),
        ),
      ];
      expect(_suggested(_december(expense, deviations: raised)), isEmpty);
      expect(
        _suggested(_december([tx(-400, '12-08')], deviations: raised)),
        hasLength(1),
      );
    });

    test('is one for each payment and each transaction', () {
      final plan = [
        item('a', payment(300)),
        item('b', payment(310, frequency: const EveryPeriod(9))),
      ];
      final expenses = [
        tx(-310, '12-08', id: 'x'),
        tx(-300, '12-10', id: 'y'),
        tx(-305, '12-08', id: 'z'),
      ];

      // The nearest amount, then the nearest day, whatever the order.
      for (final transactions in [expenses, expenses.reversed.toList()]) {
        expect(_suggested(_december(transactions, planItems: plan)), [
          ('b', '2026-12-09', 'x'),
          ('a', '2026-12-08', 'y'),
        ]);
      }
      expect(_suggested(_december([expenses.first], planItems: plan)), [
        ('b', '2026-12-09', 'x'),
      ]);
    });

    test('can be of the next period while the payout is late', () {
      final plan = [
        item(_rent, payment(300, frequency: const EveryPeriod(16))),
      ];
      List<(String, String, String)> on(String now) => _suggested(
        _december([tx(-300, '12-14 12:00')], planItems: plan, now: now),
      );

      expect(on('12-15 12:00'), isEmpty);
      expect(on('12-16 12:00'), [(_rent, '2026-12-16', 'tx')]);
    });
  });

  group('a line of a statement', () {
    UserState withUnknown(
      Map<String, num> unknown, {
      List<String> waiting = const [],
    }) => state(
      snapshots: [
        for (final moment in unknown.keys) balance(500, moment, id: moment),
      ],
      transactions: [
        for (final MapEntry(key: moment, value: amount) in unknown.entries)
          if (amount != 0)
            tx(amount, moment, id: moment, discrepancyOf: moment),
      ],
      reviewItems: [
        for (final id in waiting)
          ReviewItem(
            id: id,
            kind: ReviewItemKind.discrepancy,
            transactionId: id,
          ),
      ],
    );

    const days = {
      '12-14 12:00': -10,
      '12-15 10:00': -30,
      '12-15 18:00': -45,
      '12-16 09:00': -70,
      '12-16 18:00': -80,
    };
    String? late(num amount, String when, [Map<String, num> unknown = days]) {
      final all = withUnknown(unknown, waiting: [...unknown.keys]);
      all.transactions.add(
        tx(amount, when, source: _statement, importId: 'import'),
      );

      return [
        for (final Resolved(:unknown) in DiscrepancyResolver.resolve(
          all,
          threshold: 0,
        ))
          for (final MapEntry(key: t, value: left) in unknown.entries)
            if (left != t.amount) t.id,
      ].singleOrNull;
    }

    test('is a part of the first difference that it fits in', () {
      expect(late(-20, '12-15'), '12-15 10:00');
      expect(late(-40, '12-15'), '12-15 18:00');
      expect(late(-50, '12-15'), '12-16 09:00');
    });

    test('is that of its amount, also of the first balance after it', () {
      expect(late(-45, '12-15'), '12-15 18:00');
      expect(late(-70, '12-15'), '12-16 09:00');
      expect(late(-80, '12-15'), '12-15 10:00', reason: 'not a later one');
      expect(late(-10, '12-15'), '12-15 10:00', reason: 'nor one before it');
    });

    test('with a time is a part only of the first one after it', () {
      expect(late(-45, '12-15 09:00'), '12-15 10:00');
      expect(late(-30, '12-15 11:00'), '12-15 18:00');
    });

    test('is in the first balance after it, also without a difference', () {
      expect(late(-70, '12-15', {'12-16 09:00': 0, '12-16 18:00': -70}), null);
    });
  });

  test('UserState.join is the same as a new state with the transfer', () {
    final all = [
      tx(-45, '12-12', id: 'debit', status: TransactionStatus.hold),
      Transaction(
        id: 'credit',
        accountId: cash,
        amount: eur(45),
        source: BalanceSource.notification,
        occurredOn: LocalDate(2026, 12, 12),
        assignment: const Everyday(),
        ownAmount: eur(44),
        ownStatus: TransactionStatus.hold,
      ),
      tx(45, '12-13', id: 'another', account: cash),
    ];
    final state = _with([...all]);
    expect(TransferMatcher.pair(state, state.byId['debit']!)!.id, 'credit');

    for (final side in ['credit', 'debit']) {
      final id = side == 'credit' ? 'credit' : null;
      state.join(
        state.byId[side]!,
        Transfer(
          id: 'transfer',
          assignment: const OwnTransfer(),
          creditId: 'credit',
          debitId: id == null ? 'debit' : null,
        ),
      );
      expect(state.hasOtherSide(state.byId['credit']!), side == 'debit');
    }

    for (final t in [
      state.byId['credit']!,
      state.transactionsOf(cash).first,
      state.transactions[1],
    ]) {
      expect((t.transferId, t.assignment), ('transfer', null));
    }
    final Transaction(:own) = state.byId['credit']!;
    expect((own.amount, own.status), (eur(44), TransactionStatus.hold));
    expect(state.isLabelled(state.transactionsOf(card).single), isTrue);
    // Both are taken.
    expect(
      TransferMatcher.pair(state, tx(-45, '12-12', id: 'new'))!.id,
      'another',
    );
  });

  group('UserState.add', () {
    test('is the same as a new state with it', () {
      for (var seed = 0; seed < 50; seed++) {
        final random = Random(seed);
        String when() =>
            '12-1${random.nextInt(6)}${random.nextBool() ? ' 12:00' : ''}';
        final first = [
          for (var i = 0; i < 6; i++)
            tx(
              -45,
              when(),
              id: 'first $i',
              account: random.nextBool() ? card : cash,
              status: random.nextBool()
                  ? TransactionStatus.hold
                  : TransactionStatus.posted,
            ),
        ];
        final added = <Transaction>[...first];
        final items = <ReviewItem>[];
        final grown = _with([...first]);

        for (var i = 0; i < 6; i++) {
          final pair = random.nextBool() ? first[random.nextInt(6)] : null;
          final line = tx(
            -45,
            when(),
            id: 'line $i',
            account: pair?.accountId ?? card,
            source: _statement,
            statementKey: '$i',
            importId: 'import',
          );
          grown.add(line, firstId: pair?.id);
          added.add(line);
          if (pair != null) items.add(_duplicate(line.id, pair.id));

          final loaded = _with([...added], reviewItems: items);

          for (final account in [card, cash]) {
            Object all(UserState state) => [
              for (final t in state.transactionsOf(account))
                (
                  t.id,
                  t.status,
                  [for (final record in state.purchaseOf(t).records) record.id],
                  state.isAwaited(t),
                ),
            ];
            expect('${all(grown)}', '${all(loaded)}', reason: 'seed $seed');

            for (var day = 10; day < 16; day++) {
              Set<String> near(UserState state) => {
                for (final t in state.transactionsNear(
                  account,
                  LocalDate(2026, 12, day),
                ))
                  if (t.importId == null) t.id,
              };
              expect(near(grown), near(loaded), reason: 'seed $seed, $day');
            }
          }
        }
      }
    });
  });
}
