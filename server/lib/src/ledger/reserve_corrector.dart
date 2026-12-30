import 'dart:math';

import 'package:vektor_core/vektor_core.dart';

import '../engine/state_loader.dart';
import '../store/account_store.dart';
import '../store/period_store.dart';
import '../store/scoped_db.dart';
import '../store/settings_store.dart';

/// What a closed period has covered of an expense "for people and the
/// unexpected" changes with the expense, but not the period: the reserve does
/// now (UC-25.5). An expense that is again what it was when the period closed
/// has again what it had then, so nothing is lost on the way there and back.
class ReserveCorrector {
  ReserveCorrector(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  Future<void> correct(ScopedDb db) async {
    // As in `UserState.counted`.
    final state = await hasArchivedAccounts(db)
        ? await StateLoader.load(db)
        : null;
    final before = state?.purposesBefore ?? const {};
    final wereForPeople = [
      for (final MapEntry(:key, :value) in before.entries)
        if (value is PeopleUnexpected) key,
    ];
    final changed = await findChangedExpenses(
      db,
      ignored: {
        ...?state?.ignoredInArchive,
        ...before.keys.toSet().difference({...wereForPeople}),
      },
      forPeople: wereForPeople,
    );
    var returned = 0;

    for (final (:transactionId, :periodId, :was, :now) in changed) {
      final reserve = await loadReserve(db);
      final expense =
          was ??
          ClosedExpense(
            transactionId: transactionId,
            periodId: periodId,
            closedAmount: now,
            closedCovered: min(now, reserve),
            amount: 0,
            covered: 0,
          );

      returned += await _save(db, expense, _follow(expense, now, reserve));
    }

    if (returned <= 0) return;

    // What another one has got back was with these until now.
    for (final was in await findShortExpenses(db)) {
      final part = min(
        min(was.amount, was.closedCovered) - was.covered,
        min(returned, await loadReserve(db)),
      );
      returned += await _save(
        db,
        was,
        was.withPart(covered: was.covered + part),
      );
    }
  }

  /// [was] with the amount [now], when there is [reserve]. What is added is
  /// covered while there is something, and what was added last goes first.
  static ClosedExpense _follow(ClosedExpense was, int now, int reserve) {
    int coverable(int amount) => min(amount, was.closedCovered);
    final more = max(coverable(now) - coverable(was.amount), 0);
    final taken = min(more, reserve);
    final covered = min(coverable(now), was.covered + taken);

    final added = <(int, int)>[];
    var left = max(now - was.closedAmount, 0);

    for (final (amount, covered) in was.added) {
      final part = min(amount, left);
      if (part > 0) added.add((part, min(covered, part)));
      left -= part;
    }

    if (left > 0) {
      added.add((left, min(left, reserve - (covered - was.covered))));
    }

    return was.withPart(amount: now, covered: covered, added: added);
  }

  /// What the reserve has got back, below 0 when it has given something.
  Future<int> _save(ScopedDb db, ClosedExpense was, ClosedExpense next) async {
    await saveClosedExpense(db, next);
    final change = was.coveredInAll - next.coveredInAll;

    if (change != 0) {
      final currency = currencies[(await loadSettings(db)).primaryCurrency]!;

      await insertReserveEntry(
        db,
        id: _random.uuid(),
        kind: 'correction',
        amount: Money(change, currency),
        was: Money(await loadReserve(db), currency),
        periodId: next.periodId,
        at: _clock.now(),
      );
    }

    return change;
  }
}
