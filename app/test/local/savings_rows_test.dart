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

  test('the other side of a transfer of all the money of a goal', () {
    SavingsEvent event(
      SavingsTarget target,
      int amount, {
      int second = 0,
      String kind = 'move',
      String? transactionId,
    }) => readSavingsEvent({
      'id': _debit,
      'target': target.toJson(),
      'kind': kind,
      'amount': amount,
      'was': 0,
      'became': 0,
      'reason': null,
      'recovery_date': null,
      'transaction_id': transactionId,
      'at': DateTime.utc(2026, 12, 24, 9, 0, second).toIso8601String(),
    });
    final out = event(const SavingsTarget.goal(_goal), -30000);
    final into = event(SavingsTarget.cushion, 30000);

    expect(otherSideOf(out, [out, into]), into);
    expect(otherSideOf(into, [out, into]), out);
    // Released.
    expect(otherSideOf(out, [out]), isNull);
    for (final other in [
      event(SavingsTarget.cushion, 30000, second: 1),
      event(SavingsTarget.cushion, 20000),
      event(SavingsTarget.cushion, 30000, kind: 'opening'),
      event(SavingsTarget.cushion, 30000, transactionId: _debit),
    ]) {
      expect(otherSideOf(out, [out, other]), isNull);
    }
  });
}
