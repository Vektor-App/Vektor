import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/local/review_item.dart';
import 'package:vektor_core/vektor_core.dart';

Map<String, Object?> _row(
  String id,
  String? transactionId, {
  String kind = 'large',
  String status = 'waiting',
}) => {
  'id': id,
  'kind': kind,
  'status': status,
  'transaction_id': transactionId,
};

AccountTransaction _transaction(String id) => AccountTransaction(
  id: id,
  accountId: 'card',
  minor: -1,
  occurredOn: LocalDate(2026, 12, 24),
  occurredAt: null,
  source: BalanceSource.manual,
  kind: TransactionKind.large,
  assignment: null,
  merchant: null,
  isHold: false,
  isTransfer: false,
  isMerged: false,
);

void main() {
  test('what waits is in the order of the transactions', () {
    final items = [
      for (final row in [
        _row('1', 'a', kind: 'discrepancy'),
        _row('2', 'b'),
        for (final status in ['reviewed', 'resolved', 'dismissed'])
          _row(status, 'c', status: status),
        // Its transaction is not here yet.
        _row('4', 'gone'),
      ])
        readReviewItem(row),
    ];

    expect(
      waitingOf(items, [
        for (final id in ['c', 'b', 'a', 'd']) _transaction(id),
      ]).entries.map((entry) => (entry.key, entry.value)),
      [('b', '2'), ('a', '1')],
    );
  });

  test('an item that this version does not show is refused', () {
    for (final row in [
      _row('1', null, kind: 'unrecognized'),
      _row('1', 'a', kind: 'duplicate'),
      _row('1', null),
    ]) {
      expect(() => readReviewItem(row), throwsFormatException);
    }
  });
}
