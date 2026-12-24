const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

Map<String, Object?> _eur(int minor) => {'minor': minor, 'currency': 'EUR'};

/// A feed with every field and every type of the lists.
Map<String, Object?> fullFeed() => {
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
    'everydaySpent': _eur(60000),
    'everydayLeft': _eur(30000),
    'payments': [
      {
        'itemId': _id,
        'occurrence': '2026-12-20',
        'amount': _eur(30000),
        'mark': 'paid',
        'transactionId': _id,
      },
      {
        'itemId': _id,
        'occurrence': '2027-01-08',
        'amount': _eur(30000),
        'mark': 'unpaid',
      },
    ],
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
    'delayed': true,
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
