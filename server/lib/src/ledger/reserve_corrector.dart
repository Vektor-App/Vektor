import 'dart:math';

import 'package:vektor_core/vektor_core.dart';

import '../store/period_store.dart';
import '../store/scoped_db.dart';
import '../store/settings_store.dart';

/// What a closed period has covered of an expense "for people and the
/// unexpected" changes with the expense, but not the period: the reserve does
/// now (UC-25.5).
class ReserveCorrector {
  ReserveCorrector(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  Future<void> correct(ScopedDb db) async {
    for (final (:transactionId, :was, :now) in await findChangedExpenses(db)) {
      // In another period it is another expense.
      final before = was?.periodId == now?.periodId ? was : null;
      var covered = 0;

      if (was != null && before == null) {
        await _add(db, was.covered, periodId: was.periodId);
      }

      if (now case (:final periodId, :final amount)?) {
        final more = amount - (before?.amount ?? 0);
        final change = more > 0
            ? min(more, await loadReserve(db))
            : min(amount - before!.covered, 0);

        covered = (before?.covered ?? 0) + change;
        await _add(db, -change, periodId: periodId);
      }

      await saveCovered(
        db,
        transactionId,
        periodId: now?.periodId,
        amount: now?.amount ?? 0,
        covered: covered,
      );
    }
  }

  Future<void> _add(ScopedDb db, int minor, {required String periodId}) async {
    if (minor == 0) return;

    final currency = currencies[(await loadSettings(db)).primaryCurrency]!;

    await insertReserveEntry(
      db,
      id: _random.uuid(),
      kind: 'correction',
      amount: Money(minor, currency),
      was: Money(await loadReserve(db), currency),
      periodId: periodId,
      at: _clock.now(),
    );
  }
}
