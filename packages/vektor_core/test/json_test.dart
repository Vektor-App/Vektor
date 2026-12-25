import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/src/random/testing.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _money = {'minor': 1050, 'currency': 'EUR'};
const _date = '2026-04-05';

Matcher _invalid(String field) => throwsA(
  isA<DomainError>()
      .having((e) => e.code, 'code', DomainErrorCode.invalidPayload)
      .having((e) => e.params, 'params', {'field': field}),
);

/// What the other side gets: JSON text decoded again.
Object? _sent(Object? json) => jsonDecode(jsonEncode(json));

typedef _Read = Object Function(Object? json, JsonPlace at);

Object _plan(Object? json, JsonPlace at) =>
    PlanItemData.fromJson(json, at).toJson();

Object _assignment(Object? json, JsonPlace at) =>
    Assignment.fromJson(json, at).toJson();

Object _deviation(Object? json, JsonPlace at) =>
    DeviationChange.fromJson(json, at).toJson();

Object _closingMark(Object? json, JsonPlace at) =>
    ClosingMark.fromJson(json, at).toJson();

void main() {
  test('PlanItemData keeps its JSON form', () {
    Map<String, Object> payment(Map<String, Object> frequency) => {
      'type': 'mandatoryPayment',
      'name': 'Rent',
      'amount': _money,
      'frequency': frequency,
      'accountId': _id,
    };

    for (final json in [
      {'type': 'incomeSchedule', 'day': 15, 'accountId': _id},
      {
        'type': 'expectedIncome',
        'usual': {
          'type': 'incomeRate',
          'rate': '10.25',
          'hours': '0.5',
          'currency': 'EUR',
        },
        'cautious': {'type': 'incomeAmount', 'value': _money},
      },
      {
        ...payment({'type': 'everyPeriod', 'day': 5}),
        'from': _date,
        'to': '2027-04-05',
      },
      payment({'type': 'everyNPeriods', 'periods': 3, 'day': 5}),
      payment({'type': 'onceAYear', 'month': 2, 'day': 28}),
      payment({
        'type': 'specificDates',
        'dates': [_date],
      }),
      {'type': 'everydaySpending', 'amount': _money},
      {
        'type': 'yearlyEvent',
        'name': 'Holiday',
        'date': _date,
        'amount': _money,
        'repeats': true,
      },
      {
        'type': 'yearlyEvent',
        'name': 'Holiday',
        'month': '2026-12-01',
        'amount': _money,
        'repeats': false,
      },
      {'type': 'peopleLine', 'amount': _money},
      {'type': 'reserveAccount', 'accountId': _id},
      {
        'type': 'goal',
        'name': 'Trip',
        'accountId': _id,
        'kind': 'byDate',
        'target': _money,
        'date': _date,
      },
      {
        'type': 'goal',
        'name': 'Laptop',
        'accountId': _id,
        'kind': 'asap',
        'target': _money,
        'contribution': _money,
      },
      {
        'type': 'cushion',
        'accountId': _id,
        'size': _money,
        'contribution': _money,
      },
      {
        'type': 'priorities',
        'order': [
          {'type': 'payments'},
          {'type': 'everyday'},
          {'type': 'events'},
          {'type': 'line'},
          {'type': 'cushion'},
          {'type': 'goal', 'itemId': _id},
        ],
      },
    ]) {
      expect(_sent(PlanItemData.fromJson(json).toJson()), json);
    }
  });

  test('Assignment keeps its JSON form', () {
    for (final json in [
      {'type': 'everyday'},
      {'type': 'peopleUnexpected'},
      {'type': 'largeOther'},
      {'type': 'eventSpend', 'itemId': _id},
      {'type': 'paymentPaid', 'itemId': _id, 'occurrence': _date},
      {'type': 'ownTransfer'},
      {
        'type': 'toSavings',
        'splits': [
          {
            'target': {'type': 'goal', 'itemId': _id},
            'amount': _money,
          },
          {
            'target': {'type': 'cushion'},
            'amount': _money,
          },
        ],
      },
      {'type': 'fromGoal', 'goalId': _id},
      {'type': 'fromCushion', 'reason': 'Repair'},
      {'type': 'debt', 'recordId': _id},
      {'type': 'shared', 'expenseId': _id},
      {'type': 'exchange', 'exchangeId': _id},
      {'type': 'payout', 'payoutId': _id},
      {'type': 'otherIncome'},
      {'type': 'settlement', 'settlementId': _id},
    ]) {
      expect(_sent(Assignment.fromJson(json).toJson()), json);
    }
  });

  test('DeviationChange and ClosingMark keep their JSON form', () {
    for (final json in [
      {'type': 'skip'},
      {'type': 'setAmount', 'amount': _money},
      {'type': 'moveDate', 'date': _date},
      {'type': 'extraContribution', 'amount': _money},
    ]) {
      expect(_sent(DeviationChange.fromJson(json).toJson()), json);
    }

    for (final json in [
      {
        'item': {'itemId': _id, 'occurrence': _date},
        'mark': 'carried',
      },
      {
        'item': {'itemId': _id},
        'mark': 'outside',
      },
    ]) {
      expect(_sent(ClosingMark.fromJson(json).toJson()), json);
    }
  });

  test(
    'unknown fields are skipped in stored data and rejected in a command',
    () {
      const extra = {'new': 1};
      const target = {'type': 'goal', 'itemId': _id};
      const split = {'target': target, 'amount': _money};
      const payment = {
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money,
        'frequency': {'type': 'everyPeriod', 'day': 5},
        'accountId': _id,
      };
      const income = {'type': 'incomeAmount', 'value': _money};

      for (final (read, known, json, field)
          in <(_Read, Object, Object, String)>[
            (_plan, payment, {...payment, ...extra}, 'new'),
            (
              _plan,
              payment,
              {
                ...payment,
                'amount': {..._money, ...extra},
              },
              'amount.new',
            ),
            (
              _plan,
              payment,
              {
                ...payment,
                'frequency': {'type': 'everyPeriod', 'day': 5, ...extra},
              },
              'frequency.new',
            ),
            (
              _plan,
              {'type': 'expectedIncome', 'usual': income, 'cautious': income},
              {
                'type': 'expectedIncome',
                'usual': income,
                'cautious': {...income, ...extra},
              },
              'cautious.new',
            ),
            (
              _plan,
              {
                'type': 'priorities',
                'order': [target],
              },
              {
                'type': 'priorities',
                'order': [
                  {...target, ...extra},
                ],
              },
              'order[0].new',
            ),
            (
              _assignment,
              {
                'type': 'toSavings',
                'splits': [split],
              },
              {
                'type': 'toSavings',
                'splits': [
                  {
                    ...split,
                    'target': {...target, ...extra},
                  },
                ],
              },
              'splits[0].target.new',
            ),
            (_deviation, {'type': 'skip'}, {'type': 'skip', ...extra}, 'new'),
            (
              _closingMark,
              {
                'item': {'itemId': _id},
                'mark': 'outside',
              },
              {
                'item': {'itemId': _id, ...extra},
                'mark': 'outside',
              },
              'item.new',
            ),
          ]) {
        expect(_sent(read(json, const JsonPlace(''))), known, reason: field);
        expect(
          () => read(json, const JsonPlace('', strict: true)),
          _invalid(field),
          reason: field,
        );
      }
    },
  );

  test('S-7k money set aside says where it is from', () {
    final json = {
      'type': 'toSavings',
      'splits': [
        {
          'target': {'type': 'cushion'},
          'amount': _money,
        },
      ],
    };

    for (final from in [null, ...MoneyOrigin.values]) {
      final read =
          Assignment.fromJson({...json, 'from': ?from?.name}) as ToSavings;

      expect(read.from, from);
      expect(read.toJson(), {...json, 'from': ?from?.name});
    }
  });

  test('plan and assignment JSON of a wrong shape is rejected', () {
    final random = SeededRandomSource(1);

    Map<String, Object> toSavings(int count, int minor) => {
      'type': 'toSavings',
      'splits': [
        for (var i = 0; i < count; i++)
          {
            'target': {'type': 'goal', 'itemId': random.uuid()},
            'amount': {'minor': minor, 'currency': 'EUR'},
          },
      ],
    };

    Map<String, Object> twice(Map<String, Object> target) => {
      'type': 'toSavings',
      'splits': [
        for (var i = 0; i < 2; i++) {'target': target, 'amount': _money},
      ],
    };

    expect(Assignment.fromJson(toSavings(maxSplits, 1)), isA<ToSavings>());

    for (final (json, field) in <(Object?, String)>[
      (null, 'assignment'),
      ({'type': 'unknown'}, 'assignment.type'),
      ({'type': 'eventSpend', 'itemId': 'x'}, 'assignment.itemId'),
      ({'type': 'fromCushion', 'reason': 'a' * 1001}, 'assignment.reason'),
      (toSavings(0, 1), 'assignment.splits'),
      (toSavings(maxSplits + 1, 1), 'assignment.splits'),
      (toSavings(1, 0), 'assignment.splits[0].amount'),
      ({...toSavings(1, 1), 'from': 'bank'}, 'assignment.from'),
      (twice({'type': 'cushion'}), 'assignment.splits'),
      (twice({'type': 'goal', 'itemId': _id}), 'assignment.splits'),
    ]) {
      expect(() => Assignment.fromJson(json), _invalid(field), reason: field);
    }

    for (final (json, field) in <(Object?, String)>[
      ({'type': 'unknown'}, 'data.type'),
      ({'type': 'everydaySpending'}, 'data.amount'),
      (
        {
          'type': 'expectedIncome',
          'usual': {
            'type': 'incomeRate',
            'rate': '1e9',
            'hours': '1',
            'currency': 'EUR',
          },
        },
        'data.usual.rate',
      ),
      (
        {
          'type': 'priorities',
          'order': [
            {'type': 'goal'},
          ],
        },
        'data.order[0].itemId',
      ),
    ]) {
      expect(() => PlanItemData.fromJson(json), _invalid(field), reason: field);
    }

    expect(
      () => DeviationChange.fromJson({
        'type': 'setAmount',
        'amount': {'minor': -1, 'currency': 'EUR'},
      }),
      _invalid('change.amount'),
    );
  });
}
