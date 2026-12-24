import 'package:vektor_core/vektor_core.dart';

import '../../engine/can_spend_calculator.dart';
import '../../engine/period_calendar.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../ledger/assignment_service.dart';
import '../../store/period_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';

class PayoutHandler implements CommandHandler<MarkPayment> {
  PayoutHandler(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;

  /// The mark is that of the payment, also when its day has changed since it was
  /// set (D-20).
  @override
  Future<Object?> handle(ScopedDb db, MarkPayment command) async {
    final MarkPayment(:mark, :transactionId) = command;
    final state = await StateLoader.load(db);
    final (item, date) = _find(state, command);
    final period = state!.openPeriod!;
    final next = period.nextExpectedDate;
    final isAhead = next != null && date.compareTo(next) >= 0;

    if (isAhead &&
        (mark == PaymentMark.skipped || mark == PaymentMark.outside)) {
      throw DomainError.invalidPayload('payload.mark');
    }

    final old = PeriodCalendar.markOf(state, item, date);
    final was = old?.transactionId;

    if (mark == PaymentMark.unpaid) {
      if (old == null) return null;

      await deleteItemMark(db, item.id, old.item.occurrence!);
      if (was != null) await _assignments.undoPayment(db, was);

      return null;
    }

    final isSame = old?.kind.name == mark.name;
    // A device that names no transaction may not know the one of another.
    final paidWith = transactionId ?? (isSame ? was : null);
    if (isSame && paidWith == was) return null;

    final occurrence = old?.item.occurrence ?? date;

    if (paidWith != null && paidWith != was) _checkExpense(state, paidWith);

    await setItemMark(
      db,
      id: _random.uuid(),
      itemId: item.id,
      occurrence: occurrence,
      periodId: isAhead ? null : period.id,
      mark: mark.name,
      transactionId: paidWith,
    );

    if (paidWith != was) {
      if (was != null) await _assignments.undoPayment(db, was);

      if (paidWith != null) {
        await _assignments.assign(
          db,
          paidWith,
          PaymentPaid(item.id, occurrence),
        );
      }
    }

    return null;
  }

  /// The payment of [command] with its date as it is now.
  (PlanItem, LocalDate) _find(UserState? state, MarkPayment command) {
    final MarkPayment(:itemId, :occurrence) = command;
    final item = state?.planItems
        .where((item) => item.id == itemId && !item.isArchived)
        .firstOrNull;

    if (state == null || item?.made.firstOrNull?.data is! MandatoryPayment) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final today = state.timeZone.dateOf(_clock.now());
    final date = CanSpendCalculator.markablePayments(state, today)
        .where(
          (payment) =>
              payment.itemId == itemId &&
              PeriodCalendar.isSameOccurrence(
                item!,
                payment.occurrence,
                occurrence,
              ),
        )
        .firstOrNull
        ?.occurrence;

    if (date == null) {
      final (from, _) = CanSpendCalculator.paymentDates(state, today);

      throw state.openPeriod != null && occurrence.compareTo(from) < 0
          ? const DomainError(DomainErrorCode.closedPeriodsNotRewritten)
          : DomainError.invalidPayload('payload.occurrence');
    }

    return (item!, date);
  }

  /// An expense of any account and amount that has no other meaning yet.
  static void _checkExpense(UserState state, String id) {
    final expense = state.accounts
        .expand((account) => state.transactionsOf(account.id))
        .where((transaction) => transaction.id == id)
        .firstOrNull;

    if (expense == null) throw const DomainError(DomainErrorCode.notFound);

    if (expense.transferId != null || state.isLabelled(expense)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (!expense.amount.isNegative) {
      throw DomainError.invalidPayload('payload.transactionId');
    }
  }
}
