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
        'besides': _eur(-4000),
        'firstAt': '2026-11-02T10:00:00.000Z',
      },
    ],
    'archivedBalances': [
      {
        'accountId': _id,
        'available': _eur(12000),
        'source': 'manual',
        'asOf': '2026-12-20T10:00:00.000Z',
        'holds': _eur(0),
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
    'reserve': {
      'accountId': _id,
      'amount': _eur(8000),
      'line': _eur(30000),
      'lineLeft': _eur(0),
      'expenses': [
        {'transactionId': _id, 'byLine': _eur(30000), 'byReserve': _eur(10000)},
      ],
    },
    'allocation': {
      'payout': _eur(150000),
      'deductions': [
        {
          'kind': 'payments',
          'amount': _eur(-30000),
          'items': [
            {
              'id': _id,
              'amount': _eur(-30000),
              'occurrence': '2026-12-20',
              'spent': _eur(30000),
            },
          ],
        },
        {
          'kind': 'line',
          'amount': _eur(-170000),
          'items': [
            {'id': _id, 'amount': _eur(-170000)},
          ],
        },
      ],
      'extra': _eur(5000),
      'free': _eur(-25000),
      'cuts': [
        {
          'item': {'itemId': _id},
          'from': _eur(170000),
          'to': _eur(150000),
        },
      ],
    },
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
      {
        'kind': 'reserve',
        'amount': _eur(-8000),
        'items': [
          {'id': _id, 'amount': _eur(-8000)},
        ],
      },
      {
        'kind': 'events',
        'amount': _eur(-18000),
        'items': [
          {
            'id': _id,
            'amount': _eur(-18000),
            'occurrence': '2027-01-10',
            'planned': _eur(30000),
            'spent': _eur(12000),
          },
        ],
      },
      {
        'kind': 'line',
        'amount': _eur(0),
        'items': [
          {
            'id': _id,
            'amount': _eur(0),
            'planned': _eur(30000),
            'spent': _eur(40000),
          },
        ],
      },
      {
        'kind': 'contributions',
        'amount': _eur(-20000),
        'items': [
          {
            'id': _id,
            'amount': _eur(-20000),
            'planned': _eur(30000),
            'spent': _eur(10000),
          },
        ],
      },
      {
        'kind': 'debts',
        'amount': _eur(-14000),
        'items': [
          {'id': _id, 'amount': _eur(-14000), 'occurrence': '2027-01-10'},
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
        {
          'kind': 'events',
          'amount': _eur(-20000),
          'items': [
            {'id': _id, 'amount': _eur(-20000), 'occurrence': '2027-01-20'},
          ],
        },
        {
          'kind': 'line',
          'amount': _eur(-30000),
          'items': [
            {'id': _id, 'amount': _eur(-30000)},
          ],
        },
        {
          'kind': 'contributions',
          'amount': _eur(-40000),
          'items': [
            {'id': _id, 'amount': _eur(-40000)},
          ],
        },
        {
          'kind': 'debts',
          'amount': _eur(20000),
          'items': [
            {'id': _id, 'amount': _eur(20000), 'occurrence': '2027-01-20'},
          ],
        },
      ],
      'freeBalance': {'usual': _eur(50000), 'cautious': _eur(-10000)},
      'marks': [
        {'type': 'delayed'},
        {'type': 'shortBy', 'amount': _eur(10000)},
        {'type': 'goalReached', 'goalId': _id, 'accumulated': _eur(120000)},
        {'type': 'cushionFull', 'accumulated': _eur(315000)},
      ],
    },
  ],
  'savings': [
    {
      'itemId': _id,
      'target': {'type': 'goal', 'itemId': _id},
      'accountId': _id,
      'accumulated': _eur(75000),
      'size': _eur(120000),
      'date': '2027-07-01',
      'contribution': _eur(11250),
      'planned': _eur(15000),
      'deposited': _eur(10000),
      'fromOutside': _eur(5000),
      'left': _eur(1250),
      'payoutsLeft': 4,
      'forecast': {'usual': '2027-06-15', 'cautious': '2027-06-15'},
      'shortfall': {
        'payout': '2027-01-15',
        'left': _eur(7000),
        'contribution': _eur(11250),
      },
      'status': 'notOnTrack',
    },
    {
      'itemId': _id,
      'target': {'type': 'cushion'},
      'accountId': _id,
      'accumulated': _eur(0),
      'size': _eur(300000),
      'contribution': _eur(0),
      'deposited': _eur(0),
      'left': _eur(0),
      'forecast': <String, Object?>{},
      'status': 'building',
    },
  ],
  'debts': [
    {
      'counterpartyId': _id,
      'balance': _eur(-20000),
      'parts': [
        {'recordId': _id, 'amount': _eur(-14000), 'expectedDate': '2027-01-10'},
        {'recordId': _id, 'amount': _eur(-6000)},
      ],
    },
    {'counterpartyId': _id, 'balance': _eur(0), 'parts': <Object?>[]},
  ],
  'shared': [
    {'pairId': _id, 'balance': _eur(-6400)},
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
  'layers': [
    {
      'scenarioId': _id,
      'name': 'No contract',
      'payouts': [
        {'k': 1, 'usual': _eur(50000), 'cautious': _eur(-10000)},
      ],
      'goalDates': [
        {
          'target': {'type': 'goal', 'itemId': _id},
          'usual': '2027-06-15',
          'cautious': '2027-07-15',
        },
        {
          'target': {'type': 'cushion'},
        },
      ],
      'notApplicable': [1],
    },
  ],
};
