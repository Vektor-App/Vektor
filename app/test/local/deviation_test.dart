import 'package:test/test.dart';
import 'package:vektor_app/src/local/deviation.dart';
import 'package:vektor_core/vektor_core.dart';

const _item = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const _period = '3f2504e0-4f89-41d3-9a0c-0305e82c3302';

void main() {
  test('a change of one period has its item with its day', () {
    final day = LocalDate(2027, 1, 9);
    final row = <String, Object?>{
      'id': _item,
      'period_id': _period,
      'item_id': _item,
      'occurrence': '$day',
      'change': MoveDate(LocalDate(2027, 1, 12)).toJson(),
      'reason': 'later',
      'after_transactions': null,
      'cut_from': null,
    };
    final deviation = readDeviation(row);

    expect(deviation.periodId, _period);
    expect(deviation.item, ItemRef(_item, day));
    expect(deviation.change, isA<MoveDate>());
    expect(deviation.reason, 'later');
    expect(deviation.isCut, isFalse);
    // Also of an item without days, and one of "no payout".
    final cut = readDeviation({
      ...row,
      'occurrence': null,
      'cut_from': const <Object?>[],
    });
    expect(cut.item, const ItemRef(_item));
    expect(cut.isCut, isTrue);
    expect(() => readDeviation({'id': _item}), throwsFormatException);
  });
}
