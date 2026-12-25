import 'package:test/test.dart';
import 'package:vektor_app/src/local/savings_event.dart';
import 'package:vektor_app/src/local/transfer.dart';
import 'package:vektor_core/vektor_core.dart';

const _goal = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _debit = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';

void main() {
  test('an opening amount is read, and any other event is not one', () {
    Map<String, Object?> row(String kind) => {
      'id': _debit,
      'target': {'type': 'goal', 'itemId': _goal},
      'kind': kind,
      'amount': 60000,
      'was': 0,
      'became': 60000,
      'reason': null,
      'recovery_date': null,
      'transaction_id': null,
      'at': '2026-12-24T09:00:00.000Z',
    };
    final opening = readSavingsEvent(row('opening'));

    expect(opening.target, const SavingsTarget.goal(_goal));
    expect(opening.isOpening, isTrue);
    expect(opening.amount, 60000);
    // Also one of a newer server: the sum would be wrong without it.
    expect(readSavingsEvent(row('interest')).isOpening, isFalse);
    expect(() => readSavingsEvent({'id': _debit}), throwsFormatException);
  });

  test('a transfer has the side that is known and what it is for', () {
    final transfer = readTransfer({
      'id': _goal,
      'debit_tx': _debit,
      'credit_tx': null,
      'other_account': _goal,
      'assignment': const OwnTransfer().toJson(),
      'by_rule': false,
    });

    expect(transfer.debitId, _debit);
    expect(transfer.creditId, isNull);
    expect(transfer.otherAccountId, _goal);
    expect(transfer.assignment, isA<OwnTransfer>());
    expect(() => readTransfer({'id': _goal}), throwsFormatException);
  });
}
