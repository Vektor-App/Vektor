import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/purchase.dart';
import 'package:vektor_server/src/engine/user_state.dart';

import '../support/user_state.dart';

void main() {
  test('the amount is what the best source says, in any order', () {
    final entered = tx(-40, '12-10', id: 'a', source: BalanceSource.manual);
    final hold = tx(-50, '12-10', id: 'b', status: TransactionStatus.hold);
    final posting = tx(-51, '12-11', id: 'c');
    final line = tx(-54, '12-12', id: 'd', source: BalanceSource.statement);

    for (final (records, amount) in [
      ([entered], -40),
      ([entered, hold], -50),
      ([entered, hold, posting], -51),
      ([entered, hold, posting, line], -54),
    ]) {
      for (final all in [records, records.reversed.toList()]) {
        final purchase = Purchase(all.first, all.skip(1).toList());
        expect(purchase.amount, eur(amount), reason: '${all.length}');
      }
    }
  });
}
