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
  transferId: null,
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

  test('a notification that was not recognized has no text', () {
    final row = {
      ..._row('1', null, kind: 'unrecognized'),
      'reason': 'unbound',
      'package': 'com.bank',
      'device_id': 'phone',
      'device_name': 'Android phone',
      'source_ref': 'ref',
      'posted_at': '2026-12-24T10:00:00.000Z',
    };

    expect(readUnrecognizedItem(row), (
      id: '1',
      isWaiting: true,
      isDismissed: false,
      isUnbound: true,
      package: 'com.bank',
      deviceId: 'phone',
      deviceName: 'Android phone',
      sourceRef: 'ref',
      postedAt: DateTime.utc(2026, 12, 24, 10),
    ));
    for (final (status, isDismissed) in [
      ('dismissed', true),
      ('reviewed', false),
    ]) {
      final item = readUnrecognizedItem({...row, 'status': status});
      expect(item.isWaiting, isFalse);
      expect(item.isDismissed, isDismissed);
    }
    expect(
      () => readUnrecognizedItem({...row, 'kind': 'large'}),
      throwsFormatException,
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
