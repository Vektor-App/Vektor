import 'package:test/test.dart';
import 'package:vektor_app/src/local/confirmed_payout.dart';
import 'package:vektor_app/src/local/item_mark.dart';
import 'package:vektor_app/src/local/period.dart';
import 'package:vektor_core/vektor_core.dart';

const _id = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _other = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';
final _eur = currencies['EUR']!;

void main() {
  test('a payout has its forecast and what was corrected in it', () {
    final corridor = Corridor(
      usual: Money(240000, _eur),
      cautious: Money(180000, _eur),
    );
    Map<String, Object?> row({Object? forecast, Object? history}) => {
      'id': _id,
      'expected_date': '2027-01-15',
      'actual_date': '2027-01-14',
      'amount': 180000,
      'transaction_id': _other,
      'forecast_at_prev_open': forecast,
      'command_id': _id,
      'history': history,
    };
    final payout = readConfirmedPayout(
      row(
        forecast: corridor.toJson(),
        history: [
          {
            'at': '2027-01-16T09:00:00.000Z',
            'was': Money(200000, _eur).toJson(),
            'became': Money(180000, _eur).toJson(),
            'reason': 'A typo',
          },
        ],
      ),
    );

    expect(payout.expected, LocalDate(2027, 1, 15));
    expect(payout.actual, LocalDate(2027, 1, 14));
    expect(payout.amount, 180000);
    expect(payout.transactionId, _other);
    expect(payout.commandId, _id);
    expect(payout.forecast?.usual.minor, 240000);
    expect(payout.history.single.was, 200000);
    expect(payout.history.single.became, 180000);
    expect(payout.history.single.reason, 'A typo');

    final first = readConfirmedPayout(row());
    expect(first.forecast, isNull);
    expect(first.history, isEmpty);
    // Of a server that does not say it yet.
    expect(readConfirmedPayout(row()..remove('command_id')).commandId, isNull);
    expect(() => readConfirmedPayout({'id': _id}), throwsFormatException);
  });

  test('a mark says what became of a payment, and of which period', () {
    Map<String, Object?> row(String mark) => {
      'id': _id,
      'item_id': _other,
      'occurrence': '2027-01-20',
      'period_id': _id,
      'mark': mark,
      'transaction_id': null,
      'carried_to': _other,
      'marked_at': '2027-01-16T09:00:00.000Z',
    };
    final mark = readItemMark(row('not_marked'));

    expect(mark.item, ItemRef(_other, LocalDate(2027, 1, 20)));
    expect(mark.periodId, _id);
    expect(mark.kind, ItemMarkKind.notMarked);
    expect(mark.carriedTo, _other);
    expect(() => readItemMark(row('new')), throwsFormatException);
  });

  test('a period has its payout and its allocation, the first one neither', () {
    Map<String, Object?> row({String? payoutId, Object? allocation}) => {
      'id': _id,
      'start_date': '2027-01-15',
      'end_date': null,
      'closed_at': null,
      'payout_id': payoutId,
      'allocation': allocation,
    };
    final period = readPeriod(
      row(
        payoutId: _other,
        allocation: [
          PayoutDeduction(
            kind: PayoutDeductionKind.line,
            amount: Money(-30000, _eur),
            items: [CanSpendItem(id: _id, amount: Money(-30000, _eur))],
          ).toJson(),
        ],
      ),
    );

    expect(period.payoutId, _other);
    expect(period.allocation.single.amount.minor, -30000);
    expect(readPeriod(row()).payoutId, isNull);
    expect(readPeriod(row()).allocation, isEmpty);
  });
}
