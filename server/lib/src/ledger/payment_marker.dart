import 'package:vektor_core/vektor_core.dart';

import '../engine/can_spend_calculator.dart';
import '../engine/period_calendar.dart';
import '../engine/state_loader.dart';
import '../engine/user_state.dart';
import '../store/period_store.dart';
import '../store/scoped_db.dart';
import 'assignment_service.dart';

/// Says what became of a mandatory payment (UC-4.3), with the transaction that
/// has paid it.
class PaymentMarker {
  PaymentMarker(this._clock, this._random);

  final Clock _clock;
  final RandomSource _random;
  late final _assignments = AssignmentService(_clock, _random);

  /// Only a transaction that has no other meaning yet can pay it.
  Future<Object?> mark(ScopedDb db, MarkPayment command) => _mark(
    db,
    (command.itemId, command.occurrence),
    command.mark,
    command.transactionId,
    field: 'payload.occurrence',
  );

  /// The expense [id] has paid it. `AssignmentService.choose` has checked that
  /// what it was for before can change.
  Future<void> pay(ScopedDb db, String id, PaymentPaid payment) => _mark(
    db,
    (payment.itemId, payment.occurrence),
    PaymentMark.paid,
    id,
    field: 'payload.assignment',
    isReassigned: true,
  );

  /// The mark is that of the payment, also when its day has changed since it was
  /// set (D-20). [field] is the one with the payment.
  Future<Object?> _mark(
    ScopedDb db,
    (String, LocalDate) payment,
    PaymentMark mark,
    String? transactionId, {
    required String field,
    bool isReassigned = false,
  }) async {
    final state = await StateLoader.load(db);
    final (item, date) = _find(state, payment, field);
    final period = state!.openPeriod!;
    final next = period.nextExpectedDate;
    final isAhead = next != null && date.compareTo(next) >= 0;

    if (isAhead &&
        (mark == PaymentMark.skipped || mark == PaymentMark.outside)) {
      throw DomainError.invalidPayload('payload.mark');
    }

    final old = PeriodCalendar.markOf(state, item, date);
    final was = old?.transactionId;

    // The mark says now what became of it, also after it is taken off.
    for (final Deviation(:id, :periodId, item: ref, :change)
        in state.deviations) {
      if (change is Skip &&
          periodId == period.id &&
          PeriodCalendar.isOf(item, date, ref)) {
        await deleteDeviation(db, id);
      }
    }

    if (mark == PaymentMark.unpaid) {
      if (old == null || old.kind == MarkKind.carried) return null;

      await deleteItemMark(db, item.id, old.item.occurrence!);
      if (was != null) await _assignments.undoPayment(db, was);

      return null;
    }

    // It does not count with a hold of an archived account.
    final isSame =
        old?.kind.name == mark.name && !state.ignoredInArchive.contains(was);
    // A device that names no transaction may not know the one of another.
    final paidWith = transactionId ?? (isSame ? was : null);
    if (isSame && paidWith == was) return null;

    final occurrence = old?.item.occurrence ?? date;

    if (paidWith != null && paidWith != was) {
      if (isReassigned) {
        // Of the payment that it has paid before.
        await deleteItemMarkOf(db, paidWith);
      } else {
        _checkExpense(state, paidWith);
      }
    }

    await setItemMark(
      db,
      id: _random.uuid(),
      itemId: item.id,
      occurrence: occurrence,
      periodId: old?.carriedTo != null
          ? old!.periodId
          : isAhead
          ? null
          : period.id,
      mark: mark.name,
      at: _clock.now(),
      transactionId: paidWith,
      carriedTo: old?.carriedTo,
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

  /// The payment with its date as it is now.
  (PlanItem, LocalDate) _find(
    UserState? state,
    (String, LocalDate) payment,
    String field,
  ) {
    final (itemId, occurrence) = payment;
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
          : DomainError.invalidPayload(field);
    }

    return (item!, date);
  }

  /// An expense of any active account and any amount that has no other meaning
  /// yet.
  static void _checkExpense(UserState state, String id) {
    final expense = state.accounts
        .expand((account) => state.transactionsOf(account.id))
        .where((transaction) => transaction.id == id)
        .firstOrNull;

    if (expense == null) throw const DomainError(DomainErrorCode.notFound);

    if (expense.transferId != null || state.isLabelled(expense)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (!expense.amount.isNegative ||
        state.activeAccounts.every((own) => own.id != expense.accountId)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }
  }
}
