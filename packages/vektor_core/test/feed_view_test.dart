import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

Map<String, Object?> _eur(int minor) => {'minor': minor, 'currency': 'EUR'};

/// The fields of the first version.
Map<String, Object?> _first() => {
  'rev': 7,
  'computedFor': '2026-12-24',
  'current': <String, Object?>{},
  'canSpend': {'untilPayout': _eur(-5)},
};

/// With every type of the lists.
Map<String, Object?> _full() => {
  'rev': 7,
  'computedFor': '2026-12-24',
  'current': {
    'kind': 'regular',
    'start': '2026-12-15',
    'balances': [
      {
        'accountId': _id,
        'available': _eur(90000),
        'posted': _eur(100000),
        'source': 'statement',
        'asOf': '2026-12-20T22:59:59.000Z',
        'holds': _eur(-10000),
      },
    ],
    'reviewCount': 2,
    'everydayLeft': _eur(30000),
  },
  'canSpend': {
    'untilPayout': _eur(60000),
    'terms': [
      {
        'kind': 'balances',
        'amount': _eur(90000),
        'items': [
          {'id': _id, 'amount': _eur(90000)},
        ],
      },
      {
        'kind': 'payments',
        'amount': _eur(-30000),
        'items': [
          {'id': _id, 'amount': _eur(-30000), 'occurrence': '2027-01-08'},
        ],
      },
    ],
    'nextExpectedPayout': '2027-01-15',
    'delayed': false,
    'balanceAsOf': '2026-12-20T22:59:59.000Z',
  },
  'payouts': [
    {
      'expectedDate': '2027-01-15',
      'income': {'usual': _eur(240000), 'cautious': _eur(180000)},
      'deductions': [
        {
          'kind': 'payments',
          'amount': _eur(-30000),
          'items': [
            {'id': _id, 'amount': _eur(-30000), 'occurrence': '2027-01-20'},
          ],
        },
        {
          'kind': 'everyday',
          'amount': _eur(-90000),
          'items': [
            {'id': _id, 'amount': _eur(-90000)},
          ],
        },
      ],
      'freeBalance': {'usual': _eur(50000), 'cautious': _eur(-10000)},
      'marks': [
        {'type': 'delayed'},
        {'type': 'shortBy', 'amount': _eur(10000)},
      ],
    },
  ],
  'warnings': [
    {
      'type': 'silence',
      'deviceId': _id,
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'days': 4,
    },
    {'type': 'notOnTrack', 'goalId': _id},
    {
      'type': 'duplicatesWaiting',
      'reviewItemIds': [_id],
    },
    {'type': 'setAsideMoreThanBalance', 'accountId': _id, 'amount': _eur(1)},
    {
      'type': 'undeposited',
      'target': {'type': 'cushion'},
      'amount': _eur(1),
    },
    {'type': 'lineNotSet'},
    {
      'type': 'setAsideByRule',
      'transactionId': _id,
      'target': {'type': 'goal', 'itemId': _id},
      'amount': _eur(1),
    },
  ],
  'suggestions': [
    {
      'type': 'payoutToConfirm',
      'expectedDate': '2027-01-15',
      'transactionId': _id,
    },
    {
      'type': 'paymentMatch',
      'itemId': _id,
      'occurrence': '2027-01-08',
      'transactionId': _id,
    },
    {'type': 'delayedPayoutCandidate', 'transactionId': _id},
  ],
  'hints': {
    'everyday': {'amount': _eur(80000), 'periods': 6},
    'line': {'periods': 0},
    'cushionSize': _eur(300000),
  },
};

void main() {
  test('FeedView keeps its JSON form', () {
    final feed = FeedView.fromJson(jsonDecode(jsonEncode(_full())));

    expect(jsonDecode(jsonEncode(feed.toJson())), _full());
    expect(
      feed.current.balances.single.asOf,
      DateTime.utc(2026, 12, 20, 22, 59, 59),
    );
  });

  test('a list or a block that is missing is empty', () {
    final feed = FeedView.fromJson(_first());

    expect(feed.payouts, isEmpty);
    expect(feed.warnings, isEmpty);
    expect(feed.suggestions, isEmpty);
    expect(feed.hints.everyday.amount, isNull);
    expect(feed.hints.line.periods, 0);
    expect(feed.hints.cushionSize, isNull);
    expect(feed.current.start, isNull);
    expect(feed.current.balances, isEmpty);
    expect(feed.current.reviewCount, 0);
    expect(feed.current.everydayLeft, isNull);
    expect(feed.canSpend.terms, isEmpty);
    expect(feed.canSpend.nextExpectedPayout, isNull);
    expect(feed.canSpend.delayed, isFalse);
  });

  test('fields and types of a newer server are skipped', () {
    final json = _full();
    json['rockets'] = [1];
    (json['warnings']! as List<Object?>).insert(0, {'type': 'rocket'});
    (json['suggestions']! as List<Object?>).insert(0, {'type': 'rocket'});
    ((json['canSpend']! as Map<String, Object?>)['terms']! as List<Object?>)
        .insert(0, {'kind': 'rockets', 'amount': _eur(1), 'items': <int>[]});
    final payout =
        (json['payouts']! as List<Object?>).single! as Map<String, Object?>;
    payout['rockets'] = 1;
    (payout['deductions']! as List<Object?>).insert(0, {
      'kind': 'rockets',
      'amount': _eur(1),
      'items': <int>[],
    });
    (payout['marks']! as List<Object?>).insert(0, {'type': 'rocket'});

    expect(FeedView.fromJson(json).toJson(), _full());
  });

  test('a sum above the limit of one amount can be read', () {
    final json = _first();
    json['canSpend'] = {'untilPayout': _eur(9000000000000000)};

    expect(
      FeedView.fromJson(json).canSpend.untilPayout.minor,
      9000000000000000,
    );
  });

  test('perDay counts today and rounds down', () {
    CanSpendView of(int minor, {bool delayed = false, LocalDate? payout}) =>
        CanSpendView(
          untilPayout: Money(minor, currencies['EUR']!),
          nextExpectedPayout: payout ?? LocalDate(2027, 1, 1),
          delayed: delayed,
        );
    final today = LocalDate(2026, 12, 27);

    // AC-13: 5 days are left.
    expect(of(40000).perDay(today)?.minor, 8000);
    expect(of(40004).perDay(today)?.minor, 8000);
    expect(of(-40001).perDay(today)?.minor, -8001);
    expect(of(40000).perDay(LocalDate(2026, 12, 31))?.minor, 40000);

    // On the payout day, after it, when it is late and without a schedule.
    expect(of(40000).perDay(LocalDate(2027, 1, 1)), isNull);
    expect(of(40000).perDay(LocalDate(2027, 1, 2)), isNull);
    expect(of(40000, delayed: true).perDay(today), isNull);
    expect(
      CanSpendView(untilPayout: Money(1, currencies['EUR']!)).perDay(today),
      isNull,
    );

    // The change of the clock in spring does not make a day shorter.
    expect(
      of(
        3000,
        payout: LocalDate(2027, 3, 29),
      ).perDay(LocalDate(2027, 3, 27))?.minor,
      1500,
    );
  });

  test('a batch carries the feed', () {
    final json = {
      'rev': 7,
      'changes': <Object?>[],
      'hasMore': false,
      'feed': _full(),
    };

    expect(SyncBatch.fromJson(json).toJson(), json);
  });
}
