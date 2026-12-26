import 'package:test/test.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_core/vektor_core.dart';

const _card = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';

/// As the server sends it.
Map<String, Object?> _row(
  String id, [
  Map<String, Object?> columns = const {},
]) => {
  'id': id,
  'account_id': _card,
  'amount': -3000,
  'occurred_at': '2026-12-24T10:00:00.000Z',
  'occurred_on': '2026-12-24',
  'source': 'manual',
  'source_ref': null,
  'status': 'posted',
  'kind': 'everyday',
  'assignment': null,
  'transfer_id': null,
  'merged_into': null,
  'remaining': null,
  'merchant': null,
  'deleted_at': null,
  ...columns,
};

List<AccountTransaction> _read(List<Map<String, Object?>> rows) =>
    transactionsOf([for (final row in rows) readTransaction(row)]);

void main() {
  test('the last one is first, a line of a statement ends its day', () {
    final all = _read([
      _row('a', {'occurred_at': '2026-12-24T08:00:00.000Z'}),
      _row('b', {'occurred_at': null}),
      _row('c', {'occurred_at': '2026-12-24T09:00:00.000Z'}),
      _row('d', {
        'occurred_at': '2026-12-25T09:00:00.000Z',
        'occurred_on': '2026-12-25',
      }),
    ]);

    expect([for (final one in all) one.id], ['d', 'c', 'a', 'b']);
  });

  test('what does not count is not there', () {
    final all = _read([
      _row('deleted', {'deleted_at': '2026-12-24T11:00:00.000Z'}),
      _row('cancelled', {'status': 'cancelled'}),
      _row('merged', {'merged_into': 'whole'}),
      _row('explained', {'kind': 'discrepancy', 'remaining': 0}),
      _row('partly', {'kind': 'discrepancy', 'remaining': -1000}),
      _row('whole'),
    ]);

    expect(
      {for (final one in all) one.id: one.minor},
      {'whole': -3000, 'partly': -1000},
    );
  });

  for (final (name, columns, canBeCorrected, isWaiting) in [
    ('everyday', <String, Object?>{}, true, false),
    ('waiting', {'kind': 'large'}, true, true),
    (
      'other large',
      {
        'kind': 'large',
        'assignment': {'type': 'largeOther'},
      },
      true,
      false,
    ),
    (
      'other income',
      {
        'kind': 'large',
        'assignment': {'type': 'otherIncome'},
      },
      true,
      false,
    ),
    (
      'something of another kind',
      {
        'kind': 'large',
        'assignment': {'type': 'peopleUnexpected'},
      },
      false,
      false,
    ),
    ('of a transfer', {'kind': 'large', 'transfer_id': 't'}, false, false),
    ('a hold', {'status': 'hold'}, false, false),
    ('a discrepancy', {'kind': 'discrepancy', 'remaining': 5}, false, true),
    ('a notification', {'source': 'notification'}, false, false),
    ('a statement', {'source': 'statement', 'occurred_at': null}, false, false),
  ]) {
    test('$name: ${canBeCorrected ? 'can' : 'cannot'} be corrected', () {
      final [transaction] = _read([_row('a', columns)]);

      expect(transaction.canBeCorrected, canBeCorrected);
      expect(transaction.isWaiting, isWaiting);
    });
  }

  test('one with another merged into it cannot be corrected', () {
    final [transaction] = _read([
      _row('a'),
      _row('b', {'merged_into': 'a'}),
    ]);

    expect(transaction.canBeCorrected, isFalse);
  });

  test('what was merged gives its name and its source', () {
    final [transaction] = _read([
      _row('a'),
      _row('b', {
        'merged_into': 'a',
        'source': 'notification',
        'merchant': 'Bakery',
      }),
      _row('gone', {
        'merged_into': 'a',
        'source': 'statement',
        'deleted_at': '2026-12-24T11:00:00.000Z',
      }),
    ]);

    expect(transaction.merchant, 'Bakery');
    expect(transaction.sources, {
      BalanceSource.manual,
      BalanceSource.notification,
    });
  });

  test('its own name goes first', () {
    final [transaction] = _read([
      _row('a', {'merchant': 'BAKERY 24'}),
      _row('b', {'merged_into': 'a', 'merchant': 'Bakery'}),
    ]);

    expect(transaction.merchant, 'BAKERY 24');
  });

  test('a merged one can still wait for the user', () {
    final [transaction] = _read([
      _row('a', {'kind': 'large'}),
      _row('b', {'merged_into': 'a'}),
    ]);

    expect(transaction.isWaiting, isTrue);
  });

  test('a row of a newer version throws', () {
    for (final columns in [
      {'kind': 'other'},
      {'source': 'letter'},
      {'amount': 1.5},
    ]) {
      expect(() => readTransaction(_row('a', columns)), throwsFormatException);
    }
  });

  Map<String, Object?> change(
    String field,
    Object? was,
    Object? became, {
    String of = 'a',
    int minute = 0,
  }) => {
    'id': 'x',
    'transaction_id': of,
    'at': '2026-12-24T10:0$minute:00.000Z',
    'field': field,
    'was': was,
    'became': became,
  };

  test('the changes of one transaction, the last one first', () {
    Map<String, Object?> euros(int minor) => {
      'minor': minor,
      'currency': 'EUR',
    };

    final changes = changesOf([
      for (final row in [
        change('accountId', 'x', 'y', minute: 1),
        change('amount', euros(-1), euros(-2)),
        change('amount', euros(-2), euros(-3), minute: 1),
        change('amount', euros(-8), euros(-9), of: 'b'),
      ])
        readTransactionChange(row),
    ], 'a');

    expect([for (final change in changes) change.at.minute], [1, 1, 0]);
    expect((changes.first as AmountChange).became.minor, -3);
    expect(changes[1], isA<AccountChange>());
    expect(
      () => readTransactionChange(change('deleted', false, true)),
      throwsFormatException,
    );
  });

  test('a purpose can be there for the first time and be taken off', () {
    const large = {'type': 'largeOther'};

    for (final (was, became) in [(null, large), (large, null)]) {
      final read = readTransactionChange(change('assignment', was, became));

      expect(
        read,
        isA<AssignmentChange>()
            .having(
              (c) => c.was,
              'was',
              was == null ? isNull : isA<LargeOther>(),
            )
            .having(
              (c) => c.became,
              'became',
              became == null ? isNull : isA<LargeOther>(),
            ),
      );
    }

    // Of a newer version of the server.
    expect(
      () => readTransactionChange(change('assignment', null, {'type': 'x'})),
      throwsA(isA<Exception>()),
    );
  });
}
