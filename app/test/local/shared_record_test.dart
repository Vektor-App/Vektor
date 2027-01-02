import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/shared_record.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  const settlement = <String, Object?>{
    'id': 's',
    'pair_id': 'p',
    'amount': 5000,
    'date': '2026-12-20',
    'payer': 'partner',
    'deleted': false,
  };
  final expense = {
    ...settlement,
    'id': 'e',
    'shares': {'type': 'percent', 'own': 25},
    'what_for': null,
  };
  const change = {
    'id': 'h',
    'record_id': 'e',
    'is_own': false,
    'at': '2026-12-21T10:00:00.000Z',
    'was': null,
    'became': <String, Object?>{},
  };

  test('an expense has shares, a settlement does not', () {
    final read = readSharedExpense(expense);

    expect(read.isSettlement, isFalse);
    expect(read.shares!.toJson(), {'type': 'percent', 'own': 25});
    expect(read.payer, Payer.partner);
    expect(read.date, LocalDate(2026, 12, 20));
    expect(read.purpose, isA<Shared>());
    expect(readSettlement(settlement).isSettlement, isTrue);
    expect(readSettlement(settlement).purpose, isA<Settlement>());
  });

  test('AC-205: a row of an older server says nothing of another currency', () {
    for (final (said, isOther) in [(true, true), (false, false)]) {
      final row = {'is_other_currency': said};

      expect(readSharedExpense({...expense, ...row}).isOtherCurrency, isOther);
      expect(readSettlement({...settlement, ...row}).isOtherCurrency, isOther);
    }
    expect(readSharedExpense(expense).isOtherCurrency, isFalse);
    expect(readSettlement(settlement).isOtherCurrency, isFalse);
  });

  test('a text that was taken away is a change, one that was not is none', () {
    final read = readSharedChange({
      ...change,
      'was': {'whatFor': 'Taxi'},
      'became': {
        'whatFor': null,
        'amount': {'minor': 700, 'currency': 'EUR'},
      },
    });

    expect(read.was!.whatFor, (text: 'Taxi'));
    expect(read.became.whatFor, (text: null));
    expect(read.became.amount, Money(700, currencies['EUR']!));
    expect(read.became.payer, isNull);
    expect(readSharedChange(change).became.whatFor, isNull);
  });

  test('a row that this version cannot read is refused', () {
    for (final wrong in [
      {'id': null},
      {'amount': '50'},
      {'payer': 'somebody'},
      {'deleted': null},
    ]) {
      expect(
        () => readSettlement({...settlement, ...wrong}),
        throwsFormatException,
        reason: '$wrong',
      );
    }
    expect(
      () => readSharedExpense({...expense, 'shares': null}),
      throwsFormatException,
    );
    expect(
      () => readSharedChange({...change, 'at': null}),
      throwsFormatException,
    );
  });

  test('the last one is first, of one day the one that was made last', () {
    SharedRecord on(String id, String date) =>
        readSettlement({...settlement, 'id': id, 'date': date});
    SharedChange made(String id, String at) =>
        readSharedChange({...change, 'id': 'h$id', 'record_id': id, 'at': at});

    final sorted = sharedRecordsOf(
      [
        on('old', '2026-12-01'),
        on('first', '2026-12-20'),
        on('second', '2026-12-20'),
      ],
      [
        made('first', '2026-12-20T10:00:00.000Z'),
        made('second', '2026-12-21T10:00:00.000Z'),
        made('old', '2026-12-24T10:00:00.000Z'),
      ],
    );

    expect([for (final one in sorted) one.id], ['second', 'first', 'old']);
  });
}
