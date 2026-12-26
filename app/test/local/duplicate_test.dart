import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/local/duplicate.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  TransactionRecord record(
    String id,
    int minor, {
    String source = 'manual',
    String status = 'posted',
    String day = '2026-12-22',
    Map<String, Object?> columns = const {},
  }) => TransactionRecord.fromJson({
    'id': id,
    'account_id': 'card',
    'amount': minor,
    'occurred_at': null,
    'occurred_on': day,
    'source': source,
    'status': status,
    'kind': 'everyday',
    'assignment': null,
    'transfer_id': null,
    'merged_into': null,
    'remaining': null,
    'merchant': null,
    'deleted_at': null,
    ...columns,
  });

  int after(
    TransactionRecord first,
    TransactionRecord later, [
    List<TransactionRecord> merged = const [],
  ]) => minorAfterMerge(
    (
      item: (
        id: 'item',
        isWaiting: true,
        laterId: later.id,
        firstId: first.id,
        purpose: null,
      ),
      first: first,
      later: later,
    ),
    [first, later, ...merged],
  );

  group('the amount after a merge, as the server counts it', () {
    test('a posting goes before what was entered', () {
      expect(
        after(
          record('first', -5000),
          record('later', -5100, source: 'notification'),
        ),
        -5100,
      );
    });

    test('a posting goes before a hold, whatever came first', () {
      final hold = record('a', -3600, source: 'notification', status: 'hold');
      final posting = record('b', -3840, source: 'notification');

      expect(after(hold, posting), -3840);
      expect(after(posting, hold), -3840);
    });

    test('a hold goes before what was entered', () {
      expect(
        after(
          record('first', -5000),
          record('later', -5100, source: 'notification', status: 'hold'),
        ),
        -5100,
      );
    });

    test('of two postings the earlier one is taken', () {
      expect(
        after(
          record('first', -5000, source: 'notification', day: '2026-12-23'),
          record('later', -5100, source: 'notification'),
        ),
        -5100,
      );
    });

    test('what was merged before is counted with what it said itself', () {
      final first = record('first', -4100, columns: {'own_amount': -4000});
      TransactionRecord merged({String? deletedAt}) => record(
        'merged',
        -4100,
        source: 'statement',
        columns: {'merged_into': 'first', 'deleted_at': deletedAt},
      );

      expect(after(first, record('later', -4200)), -4000);
      expect(
        after(first, record('later', -4200, source: 'notification'), [
          merged(),
        ]),
        -4100,
      );
      expect(
        after(first, record('later', -4200, source: 'notification'), [
          merged(deletedAt: '2026-12-24T10:00:00.000Z'),
        ]),
        -4200,
      );
    });

    test('its status before the merge decides if it is a posting', () {
      final first = record(
        'first',
        -3840,
        source: 'notification',
        columns: {'own_amount': -3600, 'own_status': 'hold'},
      );

      expect(
        after(first, record('later', -3840, source: 'notification')),
        -3840,
      );
    });
  });

  test('only a sorted difference of the same balance, of the other sign, '
      'explains an unknown one', () {
    TransactionRecord unknown(
      String id,
      int minor, {
      String snapshot = 'one',
      bool isSorted = true,
    }) => record(
      id,
      minor,
      columns: {
        'kind': 'discrepancy',
        'remaining': minor,
        'discrepancy_of_snapshot': snapshot,
        if (isSorted) 'assignment': {'type': 'largeOther'},
      },
    );
    final late = unknown('late', 25000, isSorted: false);
    AccountTransaction? before(TransactionRecord other) =>
        sortedBefore(late.transaction, [late, other]);

    expect(before(unknown('a', -30000))?.id, 'a');
    expect(before(unknown('a', 30000)), isNull);
    expect(before(unknown('a', -30000, snapshot: 'two')), isNull);
    expect(before(unknown('a', -30000, isSorted: false)), isNull);
  });

  test('the late one is of the same account and sign, and no difference', () {
    const at = {'occurred_at': '2026-12-22T12:00:00.000Z', 'recorded_rev': 5};
    final sorted = record(
      'sorted',
      -30000,
      columns: {
        ...at,
        'kind': 'discrepancy',
        'remaining': -30000,
        'assignment': {'type': 'largeOther'},
      },
    );
    String? late(int minor, [Map<String, Object?> columns = const {}]) {
      final records = [
        sorted,
        record('late', minor, columns: {'recorded_rev': 6, ...columns}),
      ];

      return lateFor(sorted.transaction, [
        for (final record in records) record.transaction,
      ], records)?.id;
    }

    expect(late(-25000), 'late');
    expect(late(25000), isNull);
    expect(late(-25000, {'account_id': 'cash'}), isNull);
    expect(late(-25000, {'recorded_rev': 5}), isNull);
    expect(late(-25000, {'recorded_rev': null}), isNull);
    expect(late(-25000, {'occurred_on': '2026-12-23'}), isNull);
    expect(late(-25000, {'occurred_at': '2026-12-22T12:00:01.000Z'}), isNull);
    expect(late(-25000, {'kind': 'discrepancy', 'remaining': -25000}), isNull);
  });

  test('stale holds: of the account, not kept, the oldest first', () {
    TransactionRecord hold(
      String id,
      String day, [
      Map<String, Object?> columns = const {},
    ]) => record(
      id,
      -4000,
      source: 'notification',
      status: 'hold',
      day: day,
      columns: columns,
    );
    final records = [
      hold('recent', '2026-12-10'),
      hold('newer', '2026-12-08'),
      hold('older', '2026-12-01'),
      hold('other account', '2026-12-01', {'account_id': 'cash'}),
      hold('kept', '2026-12-01', {'hold_kept_at': '2026-12-20T10:00:00.000Z'}),
      record('posted', -4000, source: 'notification', day: '2026-12-01'),
    ];

    expect(
      staleHoldsOf(
        records,
        [for (final record in records) record.transaction],
        const [],
        accountId: 'card',
        today: LocalDate(2026, 12, 24),
      ).map((hold) => hold.id),
      ['older', 'newer'],
    );
  });
}
