import 'package:vektor_core/vektor_core.dart';

import '../engine/savings_ledger.dart';
import '../engine/user_state.dart';
import '../store/savings_store.dart';
import '../store/scoped_db.dart';

/// Moves the money of a goal that ends to another one or to the cushion, or
/// releases it (UC-25.2).
class SavingsMove {
  SavingsMove(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;

  /// All that is in the goal now. A goal without money needs no place for it.
  Future<void> empty(
    ScopedDb db,
    UserState state,
    String goalId,
    MoveTo? moveTo, {
    String? reason,
  }) async {
    final goal = SavingsTarget.goal(goalId);
    final amount = SavingsLedger.accumulated(state, goal);
    if (amount.minor == 0) return;

    final to = switch (moveTo) {
      MoveTo(kind: MoveToKind.goal, goalId: final id?) when id != goalId =>
        SavingsTarget.goal(id),
      MoveTo(kind: MoveToKind.cushion) => SavingsTarget.cushion,
      MoveTo(kind: MoveToKind.release) => null,
      _ => throw const DomainError(DomainErrorCode.moveToRequired),
    };
    final now = _clock.now();
    Future<void> move(SavingsTarget target, Money amount, Money was) =>
        insertSavingsEvent(
          db,
          id: _random.uuid(),
          target: target,
          kind: 'move',
          amount: amount,
          was: was,
          reason: reason,
          at: now,
        );

    if (to != null &&
        SavingsLedger.accountOf(state, to, state.timeZone.dateOf(now)) ==
            null) {
      throw DomainError(
        to == SavingsTarget.cushion
            ? DomainErrorCode.moveToRequired
            : DomainErrorCode.notFound,
      );
    }

    await move(goal, Money(0, state.currency) - amount, amount);

    if (to != null) {
      await move(to, amount, SavingsLedger.accumulated(state, to));
    }
  }
}
