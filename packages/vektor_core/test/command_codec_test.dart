import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

Map<String, Object?> _command(String type, Map<String, Object?> payload) => {
  'id': _id,
  'type': type,
  'payload': payload,
};

Map<String, Object?> _money(Object? minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

final _cushion = {
  'type': 'cushion',
  'accountId': _id,
  'size': _money(300000),
  'contribution': _money(10000),
};

Map<String, Object?> _account([Map<String, Object?> changes = const {}]) =>
    _command('createAccount', {
      'name': 'Everyday card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(-1050),
      ...changes,
    });

/// A command of the plan with all fields but [without].
Map<String, Object?> _plan(
  String type, [
  Map<String, Object?> changes = const {},
  String? without,
]) => _command(
  type,
  {
    'itemId': _id,
    'data': {'type': 'everydaySpending', 'amount': _money(90000)},
    'effectiveFrom': '2027-01-01',
    'reason': 'New terms',
    ...changes,
  }..remove(without),
);

Map<String, Object?> _settings(Map<String, Object?> payload) =>
    _command('updateSettings', payload);

Map<String, Object?> _transaction([Map<String, Object?> changes = const {}]) =>
    _command('recordTransaction', {
      'accountId': _id,
      'amount': _money(-1050),
      'occurredAt': '2026-12-24T10:00:00.000Z',
      'intent': 'everyday',
      ...changes,
    });

Map<String, Object?> _balance([Map<String, Object?> changes = const {}]) =>
    _command('recordBalance', {
      'accountId': _id,
      'amount': _money(-1050),
      'kind': 'available',
      'at': '2026-12-24T10:00:00.000Z',
      ...changes,
    });

Map<String, Object?> _notification([Map<String, Object?> changes = const {}]) =>
    _command('recordNotification', {
      'sourceRef': _id,
      'notificationKey': 'a1' * 32,
      'package': 'com.example.bank',
      'postedAt': '2026-12-24T10:00:00.000Z',
      ...changes,
    });

Map<String, Object?> _parsed([Map<String, Object?> changes = const {}]) => {
  'amount': _money(-1050),
  'isHold': false,
  'balanceKind': 'available',
  ...changes,
};

Map<String, Object?> _source([Map<String, Object?> changes = const {}]) =>
    _command('saveNotificationSource', {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'silenceDays': 3,
      'warningHidden': false,
      ...changes,
    });

Map<String, Object?> _mark(Map<String, Object?> changes) => _command(
  'markPayment',
  {'itemId': _id, 'occurrence': '2026-12-08', ...changes},
);

Map<String, Object?> _payout([Map<String, Object?> changes = const {}]) =>
    _command('confirmPayout', {
      'expectedDate': '2027-01-15',
      'amount': _money(200000),
      'actualDate': '2027-01-17',
      'closingMarks': <Object?>[],
      ...changes,
    });

Map<String, Object?> _deviation([Map<String, Object?> changes = const {}]) =>
    _command('setDeviation', {
      'periodId': _id,
      'item': {'itemId': _id, 'occurrence': '2027-01-08'},
      'change': {'type': 'skip'},
      ...changes,
    });

Map<String, Object?> _debt([Map<String, Object?> changes = const {}]) =>
    _command('recordDebt', {
      'counterpartyId': _id,
      'kind': 'lent',
      'amount': _money(20000),
      'date': '2026-12-24',
      ...changes,
    });

Map<String, Object?> _debtRecord([Map<String, Object?> changes = const {}]) =>
    _command('editDebtRecord', {
      'recordId': _id,
      'counterpartyId': _id,
      'kind': 'returnedByMe',
      ...changes,
    });

Map<String, Object?> _side([Map<String, Object?> changes = const {}]) => {
  'accountId': _id,
  'amount': _money(40000),
  ...changes,
};

Map<String, Object?> _exchange([Map<String, Object?> changes = const {}]) =>
    _command('recordExchange', {
      'from': _side(),
      'to': _side({'amount': _money(900000, 'CZK')}),
      'date': '2026-12-24',
      ...changes,
    });

Map<String, Object?> _shares(Object? shares) =>
    _command('setDefaultShares', {'pairId': _id, 'shares': shares});

Map<String, Object?> _sharedExpense([
  Map<String, Object?> changes = const {},
]) => _command('recordSharedExpense', {
  'pairId': _id,
  'amount': _money(10001),
  'date': '2026-12-24',
  'payer': 'me',
  'shares': {'type': 'equal'},
  ...changes,
});

Map<String, Object?> _scenario([Map<String, Object?> changes = const {}]) =>
    _command('saveScenario', {
      'name': 'No contract',
      'changes': <Object?>[],
      ...changes,
    });

/// A scenario with one change of income, with [changes] in it.
Map<String, Object?> _incomeChange([Map<String, Object?> changes = const {}]) =>
    _scenario({
      'changes': [
        {
          'from': '2027-02-01',
          'type': 'incomeChange',
          for (final kind in ['usual', 'cautious'])
            kind: {'type': 'incomeAmount', 'value': _money(0)},
          ...changes,
        },
      ],
    });

List<Object?> _changesOf(Map<String, Object?> scenario) =>
    (scenario['payload']! as Map<String, Object?>)['changes']! as List<Object?>;

Map<String, Object?> _settlement([Map<String, Object?> changes = const {}]) =>
    _command('recordSettlement', {
      'pairId': _id,
      'amount': _money(32000),
      'date': '2026-12-24',
      'payer': 'partner',
      ...changes,
    });

final _amounts = {
  'type': 'amounts',
  'own': _money(7000),
  'partner': _money(3001),
};

void main() {
  test('CommandCodec decodes what it encodes', () {
    for (final json in [
      _account(),
      _account({'type': 'savings', 'currencyRole': 'second'}),
      for (final isConfirmed in [true, false])
        _command('archiveAccount', {
          'accountId': _id,
          'balanceConfirmed': isConfirmed,
        }),
      _command('deleteAccount', {'accountId': _id}),
      for (final kind in ['account', 'goal', 'counterparty'])
        _command('restoreArchived', {'kind': kind, 'id': _id}),
      _command('restoreArchived', {
        'kind': 'goal',
        'id': _id,
        'accountId': _id,
      }),
      _command('saveCounterparty', {'name': 'Robin'}),
      _command('saveCounterparty', {'counterpartyId': _id, 'name': 'Robin'}),
      _command('archiveCounterparty', {'counterpartyId': _id}),
      _command('deleteCounterparty', {'counterpartyId': _id}),
      _command('invitePartner', {'login': 'boris'}),
      _command('invitePartner', {'login': 'boris', 'currency': 'CZK'}),
      for (final accept in [true, false]) ...[
        _command('answerInvitation', {'pairId': _id, 'accept': accept}),
        _command('answerInvitation', {
          'pairId': _id,
          'accept': accept,
          'currency': 'CZK',
        }),
      ],
      _command('breakPair', {'pairId': _id}),
      _shares({'type': 'equal'}),
      for (final own in [0, 60, 100]) _shares({'type': 'percent', 'own': own}),
      _sharedExpense(),
      _sharedExpense({'payer': 'partner', 'shares': _amounts}),
      _sharedExpense({'whatFor': 'Dinner', 'accountId': _id}),
      _sharedExpense({'transactionId': _id, 'expectStatus': 'waiting'}),
      _command('editSharedExpense', {'expenseId': _id}),
      for (final isOther in [true, false]) ...[
        _sharedExpense({'isOtherCurrency': isOther}),
        _settlement({'isOtherCurrency': isOther}),
        _command('editSharedExpense', {
          'expenseId': _id,
          'isOtherCurrency': isOther,
        }),
        _command('editSettlement', {
          'settlementId': _id,
          'isOtherCurrency': isOther,
        }),
      ],
      _sharedExpense({'payer': 'partner', 'isOtherCurrency': false}),
      _sharedExpense({'accountId': _id, 'isOtherCurrency': false}),
      _settlement({'transactionId': _id, 'isOtherCurrency': false}),
      _command('editSharedExpense', {
        'expenseId': _id,
        'amount': _money(1),
        'date': '2026-12-24',
        'payer': 'partner',
        'shares': _amounts,
        'whatFor': '',
      }),
      _command('deleteSharedExpense', {'expenseId': _id}),
      _settlement(),
      _settlement({'accountId': _id}),
      _settlement({'transactionId': _id, 'expectStatus': 'waiting'}),
      _command('editSettlement', {'settlementId': _id}),
      _command('editSettlement', {
        'settlementId': _id,
        'amount': _money(1),
        'date': '2026-12-24',
        'payer': 'me',
      }),
      _command('deleteSettlement', {'settlementId': _id}),
      _debt(),
      for (final kind in ['borrowed', 'returnedToMe', 'returnedByMe'])
        _debt({'kind': kind, 'expectedDate': '2027-03-20'}),
      _debt({'accountId': _id}),
      _debt({'transactionId': _id, 'expectStatus': 'waiting'}),
      _debtRecord(),
      _debtRecord({
        'amount': _money(20000),
        'date': '2026-12-24',
        'expectedDate': '2027-03-20',
      }),
      _command('deleteDebtRecord', {'recordId': _id}),
      _exchange(),
      _exchange({
        'from': _side({'transactionId': _id}),
        // The server says that it is needed.
        'to': {'accountId': _id},
        'expectStatus': 'waiting',
      }),
      _command('editTransaction', {
        'transactionId': _id,
        'otherSideId': _id,
        'amount': _money(-40000),
        'accountId': _id,
        'otherAmount': _money(880000, 'CZK'),
        'otherAccountId': _id,
      }),
      _command('terminateSession', {'sessionId': _id}),
      _command('editTransaction', {'transactionId': _id}),
      _command('editTransaction', {
        'transactionId': _id,
        'amount': _money(-1050),
        'date': '2026-12-24',
        'time': '09:05',
        'accountId': _id,
        'otherSideId': _id,
        'reason': 'Counted again',
      }),
      _command('deleteTransaction', {'transactionId': _id}),
      _command('deleteTransaction', {'transactionId': _id, 'otherSideId': _id}),
      _command('assign', {
        'transactionId': _id,
        'assignment': {'type': 'largeOther'},
      }),
      _command('assign', {
        'transactionId': _id,
        'assignment': {'type': 'otherIncome'},
        'expectStatus': 'waiting',
      }),
      _command('unassign', {
        'transactionId': _id,
        'assignment': {'type': 'largeOther'},
      }),
      _command('assign', {
        'transactionId': _id,
        'assignment': {'type': 'ownTransfer'},
        'otherAccountId': _id,
      }),
      _command('cancelWithdrawal', {'transactionId': _id}),
      _command('markEveryday', {'reviewItemId': _id}),
      _command('dismissUnrecognized', {'reviewItemId': _id}),
      for (final decision in ['merge', 'different'])
        _command('resolveDuplicate', {
          'reviewItemId': _id,
          'decision': decision,
        }),
      _command('unmerge', {'transactionId': _id}),
      for (final decision in ['cancelled', 'keep'])
        _command('resolveHold', {'transactionId': _id, 'decision': decision}),
      _command('archiveGoal', {'goalId': _id}),
      for (final moveTo in [
        {'kind': 'goal', 'goalId': _id},
        // Then the server says that it is required.
        {'kind': 'goal'},
        {'kind': 'cushion'},
        {'kind': 'release'},
      ]) ...[
        _command('archiveGoal', {'goalId': _id, 'moveTo': moveTo}),
        _plan('deletePlanItem', {'moveTo': moveTo}, 'data'),
      ],
      for (final accounts in [
        {'ruleId': _id, 'fromAccountId': _id},
        const <String, Object?>{},
      ])
        _command('saveTransferRule', {
          ...accounts,
          'toAccountId': _id,
          'amount': _money(100),
          'target': {'type': 'cushion'},
        }),
      _command('deleteTransferRule', {'ruleId': _id}),
      _command('deleteTemplate', {'templateId': _id}),
      _source(),
      _source({
        'templateId': _id,
        'accountId': _id,
        'silenceDays': 365,
        'warningHidden': true,
      }),
      _command('deleteNotificationSource', {'package': 'com.example.bank'}),
      // The server has to check the purpose.
      _transaction({
        'assignment': {'type': 'ownTransfer'},
        'otherAccountId': _id,
      }),
      _plan('addPlanItem', {'kind': 'everydaySpending'}, 'itemId'),
      _plan('addPlanItem', {
        'kind': 'cushion',
        'data': _cushion,
        'opening': _money(100),
      }, 'itemId'),
      _plan('revisePlanItem'),
      _plan('deletePlanItem', {}, 'data'),
      _command('undoPlanVersion', {'itemId': _id, 'versionId': _id}),
      _mark({'mark': 'paid'}),
      _mark({'mark': 'paid', 'transactionId': _id}),
      _mark({'mark': 'skipped'}),
      _mark({'mark': 'outside'}),
      _mark({'mark': 'unpaid'}),
      _payout(),
      _payout({'amount': _money(0), 'noPayout': true}),
      _command('correctPayout', {
        'payoutId': _id,
        'amount': _money(0),
        'reason': 'Counted again',
      }),
      _command('replacePayoutTransaction', {
        'payoutId': _id,
        'transactionId': _id,
      }),
      _command('replacePayoutTransaction', {
        'payoutId': _id,
        'transactionId': _id,
        'reason': 'Wrong one',
      }),
      _command('answerDelayedPayout', {
        'transactionId': _id,
        'isPayout': false,
      }),
      _payout({
        'transactionId': _id,
        'closingMarks': [
          for (final (occurrence, mark) in [
            ('2027-01-08', 'outside'),
            ('2027-01-09', 'skipped'),
            (null, 'carried'),
          ])
            {
              'item': {'itemId': _id, 'occurrence': ?occurrence},
              'mark': mark,
            },
        ],
      }),
      _payout({
        'deviations': [
          {
            'item': {'itemId': _id, 'occurrence': '2027-01-20'},
            'change': {'type': 'skip'},
          },
          {
            'item': {'itemId': _id},
            'change': {'type': 'setAmount', 'amount': _money(0)},
          },
        ],
        'surplusTo': {
          'target': {'type': 'cushion'},
          'amount': _money(1),
        },
      }),
      for (final change in [
        {'type': 'skip'},
        {'type': 'moveDate', 'date': '2027-01-20'},
        {'type': 'extraContribution', 'amount': _money(1)},
      ])
        _deviation({'change': change}),
      _deviation({'reason': 'Once'}),
      _scenario(),
      _scenario({
        'changes': List.filled(
          maxScenarioChanges,
          _changesOf(_incomeChange()).single,
        ),
      }),
      _incomeChange({
        'usual': {
          'type': 'incomeRate',
          'rate': '20.5',
          'hours': '160',
          'currency': 'EUR',
        },
      }),
      _scenario({
        'id': _id,
        'changes': [
          for (final repeat in ['everyPeriod', 'once'])
            {
              'from': '2027-02-01',
              'type': 'extraExpense',
              'name': 'Course',
              'amount': _money(10000),
              'repeat': repeat,
            },
          for (final target in [
            {'type': 'cushion'},
            {'type': 'goal', 'itemId': _id},
          ])
            {
              'from': '2027-02-01',
              'type': 'contributionChange',
              'target': target,
              'amount': _money(10000),
            },
          {
            'from': '2027-02-01',
            'type': 'planAmountChange',
            'itemId': _id,
            'amount': _money(0),
          },
        ],
      }),
      _command('toggleScenario', {'id': _id, 'enabled': true}),
      _command('deleteScenario', {'id': _id}),
      _command('applyScenario', {'id': _id, 'reason': 'A new contract'}),
      _settings({}),
      _settings({'language': 'uk'}),
      _settings({
        'language': 'ru',
        'timeZone': 'Europe/Berlin',
        'primaryCurrency': 'EUR',
        'secondCurrency': 'USD',
        'thresholds': {'primary': _money(20000), 'second': _money(1, 'USD')},
        'modules': ['debts', 'secondCurrency', 'sharedExpenses', 'scenarios'],
        'setupStep': 'threshold',
      }),
      for (final isOn in [true, false])
        _settings({
          'module': {'name': 'secondCurrency', 'isOn': isOn},
        }),
    ]) {
      final command = CommandCodec.decode(json);

      expect(command.offlineCapable, isFalse);
      expect(jsonDecode(jsonEncode(CommandCodec.encode(command))), json);
    }
  });

  test('only a paid payment has a transaction', () {
    for (final mark in ['skipped', 'outside', 'unpaid']) {
      expect(
        () => CommandCodec.decode(_mark({'mark': mark, 'transactionId': _id})),
        throwsA(
          isA<DomainError>().having((error) => error.params, 'params', {
            'field': 'payload.transactionId',
          }),
        ),
        reason: mark,
      );
    }
  });

  test('CommandCodec refuses a wrong field of a payout', () {
    Map<String, Object?> marked(Object? mark) => {
      'closingMarks': [
        {
          'item': {'itemId': _id},
          'mark': 'skipped',
        },
        mark,
      ],
    };

    for (final (changes, field) in [
      ({'amount': _money(0)}, 'amount'),
      ({'amount': _money(-1)}, 'amount'),
      ({'noPayout': true}, 'amount'),
      (
        {'amount': _money(0), 'noPayout': true, 'transactionId': _id},
        'transactionId',
      ),
      ({'noPayout': 'yes'}, 'noPayout'),
      ({'expectedDate': '9999-01-15'}, 'expectedDate'),
      ({'actualDate': '9999-12-31'}, 'actualDate'),
      ({'transactionId': 'x'}, 'transactionId'),
      ({'closingMarks': null}, 'closingMarks'),
      (
        marked({
          'item': {'itemId': _id},
          'mark': 'paid',
        }),
        'closingMarks[1].mark',
      ),
      (
        marked({
          'item': {'itemId': _id, 'date': '2027-01-08'},
          'mark': 'skipped',
        }),
        'closingMarks[1].item.date',
      ),
      (
        {
          'deviations': [
            {
              'item': {'itemId': _id},
              'change': {'type': 'setAmount', 'amount': _money(-1)},
            },
          ],
        },
        'deviations[0].change.amount',
      ),
      (
        {
          'surplusTo': {
            'target': {'type': 'cushion'},
            'amount': _money(0),
          },
        },
        'surplusTo.amount',
      ),
    ]) {
      expect(
        () => CommandCodec.decode(_payout(changes)),
        throwsA(
          isA<DomainError>().having((error) => error.params, 'params', {
            'field': 'payload.$field',
          }),
        ),
        reason: field,
      );
    }
  });

  test('CommandCodec refuses a wrong field of a deviation', () {
    for (final (changes, field) in [
      ({'periodId': null}, 'periodId'),
      ({'item': null}, 'item'),
      (
        {
          'change': {'type': 'double'},
        },
        'change.type',
      ),
      (
        {
          'change': {'type': 'extraContribution', 'amount': _money(0)},
        },
        'change.amount',
      ),
      ({'reason': 'x' * 1001}, 'reason'),
    ]) {
      expect(
        () => CommandCodec.decode(_deviation(changes)),
        throwsA(
          isA<DomainError>().having((error) => error.params, 'params', {
            'field': 'payload.$field',
          }),
        ),
        reason: field,
      );
    }
  });

  test('CommandCodec decodes the records that work offline', () {
    for (final json in [
      _transaction(),
      _transaction({'intent': 'review', 'replacesReviewItemId': _id}),
      _balance(),
      _balance({'kind': 'posted'}),
      _notification(),
      _notification({'parsed': _parsed()}),
      _notification({
        'parsed': _parsed({
          'isHold': true,
          'merchant': 'Corner shop',
          'balance': _money(100),
          'balanceKind': 'posted',
        }),
      }),
    ]) {
      final command = CommandCodec.decode(json);

      expect(command.offlineCapable, isTrue);
      expect(jsonDecode(jsonEncode(CommandCodec.encode(command))), json);
    }

    for (final (text, moment) in [
      ('2028-02-29T10:00Z', DateTime.utc(2028, 2, 29, 10)),
      (
        '2026-12-24T10:00:00.000001Z',
        DateTime.utc(2026, 12, 24, 10, 0, 0, 0, 1),
      ),
      ('2026-12-31T23:30:00-01:00', DateTime.utc(2027, 1, 1, 0, 30)),
    ]) {
      expect(
        CommandCodec.decode(_balance({'at': text})),
        isA<RecordBalance>().having((c) => c.at, 'at', moment),
      );
    }

    // A moment can come with an offset, and is sent in UTC.
    final moved = CommandCodec.decode(
      _balance({'at': '2026-12-24T12:00:00+02:00'}),
    );
    expect(CommandCodec.encode(moved), _balance());
    final local = RecordTransaction(
      CommandId.parse(_id),
      accountId: _id,
      amount: Money(-1050, currencies['EUR']!),
      occurredAt: DateTime.utc(2026, 12, 24, 10).toLocal(),
      intent: EntryIntent.everyday,
    );
    expect(CommandCodec.encode(local), _transaction());
  });

  test('CommandCodec refuses a wrong field of a corrected transaction', () {
    for (final (field, value) in [
      ('time', '24:00'),
      ('time', '9:05'),
      ('time', '09:60'),
      ('time', '09:05:00'),
      ('date', '2026-11-31'),
      ('date', '0001-01-01'),
      ('date', '9999-12-31'),
      ('amount', 10),
      ('accountId', 'card'),
      ('otherSideId', 'card'),
      ('reason', 1),
      ('transactionId', null),
      ('assignment', 'everyday'),
    ]) {
      expect(
        () => CommandCodec.decode(
          _command('editTransaction', {'transactionId': _id, field: value}),
        ),
        throwsA(
          isA<DomainError>().having((e) => e.params, 'params', {
            'field': 'payload.$field',
          }),
        ),
        reason: '$field $value',
      );
    }
  });

  test('test_notification_has_no_place_for_its_text', () {
    for (final (json, field) in [
      for (final name in ['text', 'reason', 'deviceId', 'deviceName'])
        (_notification({name: 'x'}), name),
      (
        _notification({
          'parsed': _parsed({'text': 'x'}),
        }),
        'parsed.text',
      ),
      // Not even as one of the other fields.
      for (final key in ['Paid 45.00', 'A1' * 32, 'a1' * 31, '${'a1' * 32}\n'])
        (_notification({'notificationKey': key}), 'notificationKey'),
      (_notification({'package': 'a' * 201}), 'package'),
      (_notification({'sourceRef': 'x'}), 'sourceRef'),
      (_notification({'postedAt': '2026-12-24T10:00'}), 'postedAt'),
      (
        _notification({
          'parsed': _parsed({'merchant': 'a' * 201}),
        }),
        'parsed.merchant',
      ),
      (_source({'deviceId': _id}), 'deviceId'),
      for (final days in [0, -1, 366, 1.5])
        (_source({'silenceDays': days}), 'silenceDays'),
    ]) {
      expect(
        () => CommandCodec.decode(json),
        throwsA(
          isA<DomainError>().having((error) => error.params, 'params', {
            'field': 'payload.$field',
          }),
        ),
        reason: '$json',
      );
    }
  });

  test('CommandCodec refuses an unknown decision', () {
    for (final (type, target, decision) in [
      ('resolveDuplicate', 'reviewItemId', 'cancelled'),
      ('resolveHold', 'transactionId', 'merge'),
    ]) {
      expect(
        () => CommandCodec.decode(
          _command(type, {target: _id, 'decision': decision}),
        ),
        throwsA(
          isA<DomainError>().having((error) => error.params, 'params', {
            'field': 'payload.decision',
          }),
        ),
      );
    }
  });

  test('CommandCodec gives typed commands', () {
    final command = CommandCodec.decode(_account());

    expect(
      command,
      isA<CreateAccount>()
          .having((c) => c.id, 'id', CommandId.parse(_id))
          .having((c) => c.type, 'type', AccountType.everyday)
          .having((c) => c.currencyRole, 'currencyRole', CurrencyRole.primary)
          .having(
            (c) => c.balance,
            'balance',
            Money(-1050, currencies['EUR']!),
          ),
    );
  });

  test('CommandCodec gives the currencies of the settings', () {
    final command = CommandCodec.decode(
      _settings({'primaryCurrency': 'EUR', 'secondCurrency': 'JPY'}),
    );

    expect(
      command,
      isA<UpdateSettings>()
          .having((c) => c.primaryCurrency, 'primary', currencies['EUR'])
          .having((c) => c.secondCurrency, 'second', currencies['JPY']),
    );
  });

  test('CommandCodec checks a change of the plan', () {
    Map<String, Object?> add(Map<String, Object?> changes) => _plan(
      'addPlanItem',
      {'kind': 'everydaySpending', ...changes},
      'itemId',
    );
    DomainError errorOf(Map<String, Object?> json) {
      try {
        CommandCodec.decode(json);
      } on DomainError catch (error) {
        return error;
      }

      fail('Accepted: $json');
    }

    // A blank reason is none. Only a new item needs none.
    for (final reason in [null, '', ' \n']) {
      final added = CommandCodec.decode(add({'reason': reason}));
      expect((added as AddPlanItem).reason, isNull);

      for (final (type, without) in [
        ('revisePlanItem', null),
        ('deletePlanItem', 'data'),
      ]) {
        final error = errorOf(_plan(type, {'reason': reason}, without));
        expect(error.code, DomainErrorCode.reasonRequired, reason: type);
        expect(error.params, isEmpty);
      }
    }

    expect(
      errorOf(
        _plan('revisePlanItem', {
          'data': {
            'type': 'expectedIncome',
            'usual': {'type': 'incomeAmount', 'value': _money(240000)},
            'cautious': {'type': 'incomeAmount', 'value': _money(250000)},
          },
        }),
      ).code,
      DomainErrorCode.cautiousAboveUsual,
    );

    for (final (json, field) in [
      (add({'kind': 'peopleLine'}), 'kind'),
      (add({'effectiveFrom': '9999-01-01'}), 'effectiveFrom'),
      (add({'effectiveFrom': '2027-02-29'}), 'effectiveFrom'),
      (add({'reason': 'a' * 1001}), 'reason'),
      (
        add({
          'data': {'type': 'everydaySpending', 'amount': _money(-1)},
        }),
        'data.amount',
      ),
      (
        add({
          'data': {
            'type': 'everydaySpending',
            'amount': _money(1),
            'note': 'x',
          },
        }),
        'data.note',
      ),
      (add({'opening': _money(1)}), 'opening'),
      (
        add({'kind': 'cushion', 'data': _cushion, 'opening': _money(0)}),
        'opening',
      ),
      (
        _plan('deletePlanItem', {
          'moveTo': {'kind': 'release', 'goalId': _id},
        }, 'data'),
        'moveTo.goalId',
      ),
      (
        _plan('deletePlanItem', {
          'moveTo': {'kind': 'nowhere'},
        }, 'data'),
        'moveTo.kind',
      ),
      (_command('undoPlanVersion', {'versionId': _id}), 'itemId'),
      (_command('undoPlanVersion', {'itemId': _id}), 'versionId'),
    ]) {
      final error = errorOf(json);
      expect(error.code, DomainErrorCode.invalidPayload, reason: field);
      expect(error.params, {'field': 'payload.$field'});
    }

    CommandCodec.decode(
      add({'effectiveFrom': '9998-12-31', 'reason': 'a' * 1000}),
    );
  });

  test('CommandCodec refuses a scenario with an impossible plan', () {
    for (final (json, error) in [
      (
        _incomeChange({
          'cautious': {'type': 'incomeAmount', 'value': _money(1)},
        }),
        DomainErrorCode.cautiousAboveUsual,
      ),
      for (final reason in [null, '', ' '])
        (
          _command('applyScenario', {'id': _id, 'reason': reason}),
          DomainErrorCode.reasonRequired,
        ),
    ]) {
      expect(
        () => CommandCodec.decode(json),
        throwsA(isA<DomainError>().having((e) => e.code, 'code', error)),
      );
    }
  });

  test('test_codec_rejects_unknown_fields_and_limits', () {
    const limit = 1000000000000000;

    for (final json in [
      _account({'name': 'a' * 200}),
      _account({'balance': _money(limit)}),
      _account({'balance': _money(-limit)}),
    ]) {
      expect(CommandCodec.decode(json), isA<CreateAccount>());
    }

    for (final (json, field) in <(Object?, String)>[
      (null, ''),
      ([_account()], ''),
      ({..._account(), 'userId': _id}, 'userId'),
      ({..._account(), 'id': 'x'}, 'id'),
      ({..._account(), 'type': 'CreateAccount'}, 'type'),
      ({..._account(), 'type': 'dropEverything'}, 'type'),
      ({'id': _id, 'type': 'createAccount'}, 'payload'),
      (_account({'status': 'archived'}), 'payload.status'),
      (_account({'name': null}), 'payload.name'),
      (_account({'name': 1}), 'payload.name'),
      (_account({'name': ' '}), 'payload.name'),
      (_account({'name': 'a' * 201}), 'payload.name'),
      (_account({'name': 'a\u0000b'}), 'payload.name'),
      (_account({'type': 'crypto'}), 'payload.type'),
      (_account({'currencyRole': 'third'}), 'payload.currencyRole'),
      (_account({'balance': 100}), 'payload.balance'),
      (_account({'balance': _money(limit + 1)}), 'payload.balance.minor'),
      (_account({'balance': _money(-limit - 1)}), 'payload.balance.minor'),
      (_account({'balance': _money(-1 << 63)}), 'payload.balance.minor'),
      (_account({'balance': _money(1.5)}), 'payload.balance.minor'),
      (_account({'balance': _money('1')}), 'payload.balance.minor'),
      (_account({'balance': _money(1, 'eur')}), 'payload.balance.currency'),
      (
        _account({
          'balance': {..._money(1), 'x': 1},
        }),
        'payload.balance.x',
      ),
      (
        _command('archiveAccount', {'accountId': _id}),
        'payload.balanceConfirmed',
      ),
      (
        _command('restoreArchived', {'kind': 'cushion', 'id': _id}),
        'payload.kind',
      ),
      (_command('restoreArchived', {'kind': 'goal'}), 'payload.id'),
      (
        _command('restoreArchived', {
          'kind': 'account',
          'id': _id,
          'accountId': _id,
        }),
        'payload.accountId',
      ),
      (_command('saveCounterparty', {'name': ' '}), 'payload.name'),
      (_command('invitePartner', {'login': ' '}), 'payload.login'),
      (
        _command('invitePartner', {'login': 'boris', 'currency': 'czk'}),
        'payload.currency',
      ),
      (_command('answerInvitation', {'pairId': _id}), 'payload.accept'),
      (
        _command('answerInvitation', {
          'pairId': _id,
          'accept': true,
          'currency': 'XXX',
        }),
        'payload.currency',
      ),
      (_command('breakPair', {}), 'payload.pairId'),
      (_shares(null), 'payload.shares'),
      (_shares({'type': 'thirds'}), 'payload.shares.type'),
      (_shares({'type': 'equal', 'own': 50}), 'payload.shares.own'),
      for (final own in [-1, 101, 33.3, null])
        (_shares({'type': 'percent', 'own': own}), 'payload.shares.own'),
      // Those are of one amount.
      (_shares(_amounts), 'payload.shares.type'),
      (_sharedExpense({'amount': _money(0)}), 'payload.amount'),
      (_sharedExpense({'date': '9999-01-01'}), 'payload.date'),
      (_sharedExpense({'payer': 'both'}), 'payload.payer'),
      (_sharedExpense({'shares': null}), 'payload.shares'),
      (
        _sharedExpense({
          'shares': {..._amounts, 'own': _money(-1)},
        }),
        'payload.shares.own',
      ),
      (_sharedExpense({'whatFor': 'a' * 201}), 'payload.whatFor'),
      (
        _sharedExpense({'transactionId': _id, 'accountId': _id}),
        'payload.accountId',
      ),
      (_sharedExpense({'expectStatus': 'waiting'}), 'payload.expectStatus'),
      // The user has not paid it.
      for (final name in ['transactionId', 'accountId'])
        (_sharedExpense({'payer': 'partner', name: _id}), 'payload.$name'),
      (
        _command('editSharedExpense', {'expenseId': _id, 'transactionId': _id}),
        'payload.transactionId',
      ),
      // The user has not paid it, or its own transaction says the account.
      (
        _sharedExpense({'payer': 'partner', 'isOtherCurrency': true}),
        'payload.isOtherCurrency',
      ),
      for (final record in [_sharedExpense, _settlement]) ...[
        for (final name in ['transactionId', 'accountId'])
          (
            record({name: _id, 'isOtherCurrency': true}),
            'payload.isOtherCurrency',
          ),
        (record({'isOtherCurrency': 1}), 'payload.isOtherCurrency'),
      ],
      (_scenario({'name': ' '}), 'payload.name'),
      (_scenario({'changes': null}), 'payload.changes'),
      (
        _scenario({
          'changes': List.filled(
            maxScenarioChanges + 1,
            _changesOf(_incomeChange()).single,
          ),
        }),
        'payload.changes',
      ),
      (_scenario({'enabled': true}), 'payload.enabled'),
      for (final (changes, field) in [
        ({'type': 'rocket'}, 'type'),
        ({'from': '9999-01-01'}, 'from'),
        ({'note': 'x'}, 'note'),
        (
          {
            'usual': {'type': 'incomeAmount', 'value': _money(-1)},
          },
          'usual',
        ),
        (
          {
            'type': 'extraExpense',
            'name': 'Course',
            'amount': _money(-1),
            'repeat': 'once',
          },
          'amount',
        ),
      ])
        (_incomeChange(changes), 'payload.changes[0].$field'),
      (_command('toggleScenario', {'id': _id}), 'payload.enabled'),
      (_command('deleteScenario', {}), 'payload.id'),
      (_settlement({'payer': null}), 'payload.payer'),
      (
        _settlement({'transactionId': _id, 'accountId': _id}),
        'payload.accountId',
      ),
      (_settlement({'expectStatus': 'waiting'}), 'payload.expectStatus'),
      (_debt({'amount': _money(0)}), 'payload.amount'),
      (_debt({'amount': _money(-1)}), 'payload.amount'),
      (_debt({'kind': 'repayment'}), 'payload.kind'),
      (_debt({'date': '9999-01-01'}), 'payload.date'),
      (_debt({'expectedDate': '9999-01-01'}), 'payload.expectedDate'),
      (_debt({'transactionId': _id, 'accountId': _id}), 'payload.accountId'),
      (_debt({'expectStatus': 'waiting'}), 'payload.expectStatus'),
      (_debtRecord({'amount': _money(0)}), 'payload.amount'),
      (_debtRecord({'transactionId': _id}), 'payload.transactionId'),
      (_exchange({'from': null}), 'payload.from'),
      (
        _exchange({
          'to': {'amount': _money(1)},
        }),
        'payload.to.accountId',
      ),
      (
        _exchange({
          'to': _side({'amount': _money(0)}),
        }),
        'payload.to.amount',
      ),
      (_exchange({'date': '9999-01-01'}), 'payload.date'),
      (_exchange({'expectStatus': 'waiting'}), 'payload.expectStatus'),
      (_command('deleteAccount', {}), 'payload.accountId'),
      (_command('deleteAccount', {'accountId': 'x'}), 'payload.accountId'),
      (_transaction({'accountId': 'x'}), 'payload.accountId'),
      (_transaction({'amount': _money(limit + 1)}), 'payload.amount.minor'),
      (_transaction({'amount': null}), 'payload.amount'),
      // Without an offset it would be a moment of the server.
      (_transaction({'occurredAt': '2026-12-24T10:00'}), 'payload.occurredAt'),
      (_transaction({'occurredAt': '2026-12-24'}), 'payload.occurredAt'),
      for (final moment in [
        '2026-11-31T10:00:00Z',
        '2026-02-29T10:00:00Z',
        '2026-13-01T10:00:00Z',
        '2026-12-00T10:00:00Z',
        '2026-12-24T24:00:00Z',
        '2026-12-24T10:60:00Z',
        '2026-12-24T10:00:60Z',
        '2026-12-24T10:00:00+24:00',
        '20261224T100000Z',
        '2026-12-24T10:00:00Zx',
      ]) ...[
        (_transaction({'occurredAt': moment}), 'payload.occurredAt'),
        (_balance({'at': moment}), 'payload.at'),
      ],
      // No calendar date in every time zone.
      (
        _transaction({'occurredAt': '0001-01-01T00:00:00Z'}),
        'payload.occurredAt',
      ),
      (
        _transaction({'occurredAt': '9999-01-01T00:00:00Z'}),
        'payload.occurredAt',
      ),
      (_transaction({'intent': 'large'}), 'payload.intent'),
      (_transaction({'intent': null}), 'payload.intent'),
      (
        _transaction({'replacesReviewItemId': 'x'}),
        'payload.replacesReviewItemId',
      ),
      (_transaction({'sourceRef': _id}), 'payload.sourceRef'),
      (_balance({'accountId': null}), 'payload.accountId'),
      (_balance({'amount': _money(-limit - 1)}), 'payload.amount.minor'),
      (_balance({'kind': 'hold'}), 'payload.kind'),
      (_balance({'at': 'now'}), 'payload.at'),
      (_command('terminateSession', {}), 'payload.sessionId'),
      (_command('terminateSession', {'sessionId': 'x'}), 'payload.sessionId'),
      (_settings({'login': 'other'}), 'payload.login'),
      (_settings({'language': 'de'}), 'payload.language'),
      (_settings({'primaryCurrency': 'eur'}), 'payload.primaryCurrency'),
      (_settings({'secondCurrency': 978}), 'payload.secondCurrency'),
      (_settings({'timeZone': ''}), 'payload.timeZone'),
      (_settings({'timeZone': 'a' * 201}), 'payload.timeZone'),
      (
        _settings({
          'thresholds': {'primary': _money(-1)},
        }),
        'payload.thresholds.primary',
      ),
      (
        _settings({
          'modules': ['debts', 'admin'],
        }),
        'payload.modules[1]',
      ),
      (
        _settings({
          'modules': ['debts', 'debts'],
        }),
        'payload.modules',
      ),
      (
        _settings({
          'modules': ['debts'],
          'module': {'name': 'secondCurrency', 'isOn': true},
        }),
        'payload.module',
      ),
      (
        _settings({
          'module': {'name': 'admin', 'isOn': true},
        }),
        'payload.module.name',
      ),
      (_settings({'setupStep': 'unknown'}), 'payload.setupStep'),
    ]) {
      expect(
        () => CommandCodec.decode(json),
        throwsA(
          isA<DomainError>()
              .having((e) => e.code, 'code', DomainErrorCode.invalidPayload)
              .having((e) => e.params, 'params', {'field': field}),
        ),
        reason: field,
      );
    }
  });
}
