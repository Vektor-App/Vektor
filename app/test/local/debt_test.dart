import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/debt.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _robin = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';

void main() {
  Map<String, Object?> row({String kind = 'returnedToMe', String? expected}) =>
      {
        'id': _id,
        'counterparty_id': _robin,
        'kind': kind,
        'amount': 5000,
        'date': '2026-12-20',
        'expected_date': expected,
        'transaction_id': null,
      };

  test('a record of a debt is read', () {
    final record = readDebtRecord(row(expected: '2027-01-05'));

    expect(record.kind, DebtKind.returnedToMe);
    expect((record.counterpartyId, record.minor), (_robin, 5000));
    expect(record.expectedDate, LocalDate(2027, 1, 5));
    expect(record.transactionId, isNull);
    expect(readDebtRecord(row()).expectedDate, isNull);
  });

  test('one of a newer server is not taken for something else', () {
    expect(() => readDebtRecord(row(kind: 'gift')), throwsFormatException);
  });

  test('a person of the archive says since when', () {
    Counterparty read(String? at) => readCounterparty({
      'id': _robin,
      'name': 'Robin',
      'status': at == null ? 'active' : 'archived',
      'archived_at': at,
    });

    expect(read(null).isArchived, isFalse);
    expect(read('2026-12-24T09:00:00.000Z').isArchived, isTrue);
  });
}
