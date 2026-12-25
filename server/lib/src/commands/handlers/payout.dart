import 'package:vektor_core/vektor_core.dart';

import '../../engine/can_spend_calculator.dart';
import '../../engine/feed_builder.dart';
import '../../engine/forecaster.dart';
import '../../engine/payout_matcher.dart';
import '../../engine/period_calendar.dart';
import '../../engine/period_closing.dart';
import '../../engine/savings_ledger.dart';
import '../../engine/state_loader.dart';
import '../../engine/user_state.dart';
import '../../ledger/assignment_service.dart';
import '../../store/period_store.dart';
import '../../store/savings_store.dart';
import '../../store/scoped_db.dart';
import '../command_handler.dart';
import '../deviation_setter.dart';

class PayoutHandler implements CommandHandler {
  PayoutHandler(this._clock, this._random)
    : _assignments = AssignmentService(_clock, _random),
      _deviations = DeviationSetter(_random);

  final Clock _clock;
  final RandomSource _random;
  final AssignmentService _assignments;
  final DeviationSetter _deviations;

  @override
  Future<Object?> handle(ScopedDb db, Command command) => switch (command) {
    ConfirmPayout() => _confirm(db, command),
    CorrectPayout() => _correct(db, command),
    ReplacePayoutTransaction() => _replace(db, command),
    AnswerDelayedPayout() => _answerDelayed(db, command),
    MarkPayment() => _markPayment(db, command),
    _ => throw ArgumentError.value(command, 'command'),
  };

  /// All in one transaction: the open period closes with its marks, the payout
  /// opens the next one, and what it keeps for good is computed from there.
  Future<Object?> _confirm(ScopedDb db, ConfirmPayout command) async {
    final ConfirmPayout(:expectedDate, :actualDate, :transactionId) = command;

    // Another device, a second tap or a lost answer, whatever it says now.
    if (await findPayout(db, expectedDate) case (:final id, :final amount)?) {
      // The money would be lost without a word: "no payout" has to be corrected.
      if (amount == 0 && !command.noPayout) {
        throw const DomainError(DomainErrorCode.alreadyReviewed, {
          'field': 'payload.expectedDate',
        });
      }

      return {'payoutId': id};
    }

    final state = await StateLoader.load(db);
    // Before the currency and the time zone are set there is no payday.
    if (state == null) throw DomainError.invalidPayload('payload.expectedDate');

    final period = _checkPayout(state, command);

    final now = _clock.now();
    final closing = PeriodClosing(state, (
      expected: expectedDate,
      actual: actualDate,
    ));
    final marks = _marksOf(state, closing.openItems(), command.closingMarks);
    final before = FeedBuilder.build(state, now);
    final payoutId = _random.uuid();
    final openedId = _random.uuid();
    final next = PeriodCalendar.expectedDates(
      state.planItems,
      expectedDate,
      2,
    ).elementAtOrNull(1);

    await closePeriod(db, period.id, end: actualDate, at: now);
    await insertPayout(
      db,
      id: payoutId,
      expectedDate: expectedDate,
      actualDate: actualDate,
      amount: command.amount,
      transactionId: transactionId,
      expected: before.payouts.firstOrNull?.income,
      closedId: period.id,
      commandId: command.id,
    );
    await insertRegularPeriod(
      db,
      id: openedId,
      payoutId: payoutId,
      start: actualDate,
      nextExpected: next,
    );
    await moveMarks(
      db,
      fromPeriod: period.id,
      toPeriod: openedId,
      from: closing.firstOfNext,
      until: next,
    );

    for (final Deviation(:id, :periodId, :item) in state.deviations) {
      if (periodId == period.id &&
          item.occurrence != null &&
          PeriodCalendar.isFrom(state, item, closing.firstOfNext)) {
        await moveDeviation(db, id, openedId);
      }
    }

    for (final MapEntry(key: item, value: mark) in marks.entries) {
      await _close(
        db,
        period,
        item,
        mark,
        openedId,
        at: now,
        isEmpty: period.start == actualDate,
      );
    }

    if (period.kind == PeriodKind.regular) {
      await _closeReserve(db, state, period, closing.reserve, now);
    }

    for (final goal in closing.missedGoals()) {
      await insertSavingsEvent(
        db,
        id: _random.uuid(),
        target: goal.target,
        kind: 'deadline_passed',
        amount: Money(0, state.currency),
        was: goal.accumulated,
        at: now,
      );
    }

    if (transactionId != null) {
      await _assignments.assign(db, transactionId, Payout(payoutId));
    }

    await _deviate(db, command);
    final opened = (await StateLoader.load(db))!;
    final after = FeedBuilder.build(opened, now);
    await savePeriodPlan(
      db,
      openedId,
      allocation: Forecaster.allocation(opened, after.computedFor),
      nextForecast: after.payouts.firstOrNull,
      goalDates: _goalDates(before, after),
    );

    return {'payoutId': payoutId};
  }

  /// What the user has changed in the new period only (UC-9.4).
  Future<void> _deviate(ScopedDb db, ConfirmPayout command) async {
    final ConfirmPayout(:deviations, :surplusTo) = command;
    if (deviations.isEmpty && surplusTo == null) return;

    var state = (await StateLoader.load(db))!;
    final today = state.timeZone.dateOf(_clock.now());
    final changed = <(ItemRef, bool)>{};

    for (final (i, (item, change)) in deviations.indexed) {
      final at = 'payload.deviations[$i]';
      final ref = await _deviations.set(
        db,
        state,
        today,
        item,
        change,
        at: at,
        mayBeCut: command.noPayout,
      );

      // One change of an item, and for an event another day besides it.
      if (!changed.add((ref, change is MoveDate))) {
        throw DomainError.invalidPayload('$at.item');
      }

      // The next one can be of the same event.
      state = (await StateLoader.load(db))!;
    }

    if (surplusTo case Split(:final target, :final amount)) {
      final pot = SavingsLedger.pots(
        state,
        today,
      ).where((pot) => pot.target == target).firstOrNull;
      if (pot == null) throw const DomainError(DomainErrorCode.notFound);

      await _deviations.addToContribution(
        db,
        state,
        today,
        ItemRef(pot.itemId),
        amount,
        itemAt: 'payload.surplusTo.target',
        amountAt: 'payload.surplusTo.amount',
      );
    }
  }

  /// The period that the payout closes.
  PeriodRef _checkPayout(UserState state, ConfirmPayout command) {
    final ConfirmPayout(:expectedDate, :actualDate, :amount, :transactionId) =
        command;
    final inflow = transactionId == null
        ? null
        : _transaction(state, transactionId);
    final period = state.openPeriod;

    if (period == null || period.nextExpectedDate != expectedDate) {
      throw DomainError.invalidPayload('payload.expectedDate');
    }

    if (amount.currency != state.currency) {
      throw DomainError.invalidPayload('payload.amount');
    }

    // It has no day of its own, but a period does not begin before the last one.
    if (command.noPayout &&
        actualDate !=
            (expectedDate.compareTo(period.start) < 0
                ? period.start
                : expectedDate)) {
      throw DomainError.invalidPayload('payload.actualDate');
    }

    if (actualDate.compareTo(state.timeZone.dateOf(_clock.now())) > 0) {
      throw const DomainError(DomainErrorCode.futureDate);
    }

    if (actualDate.compareTo(period.start) < 0) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }

    if (inflow != null) _checkInflow(state, period, expectedDate, inflow);

    return period;
  }

  /// The payout of [expected] came with [inflow], in the open [period].
  static void _checkInflow(
    UserState state,
    PeriodRef period,
    LocalDate expected,
    Transaction inflow,
  ) {
    final account = PayoutMatcher.accountOf(state, expected);

    if (state.isLabelled(inflow) && inflow.assignment is! OtherIncome) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (inflow.amount.minor <= 0 ||
        account != null && inflow.accountId != account) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    // It is in the spending of its own period.
    if (inflow.occurredOn.compareTo(period.start) < 0) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }
  }

  Future<Object?> _correct(ScopedDb db, CorrectPayout command) async {
    final CorrectPayout(:payoutId, :amount, :reason) = command;
    final state = await StateLoader.load(db);
    final payout = _payoutOf(state, payoutId);

    // An inflow is there, it is not nothing.
    if (amount.currency != state!.currency ||
        amount.minor == 0 && payout.transactionId != null) {
      throw DomainError.invalidPayload('payload.amount');
    }

    await _update(db, state, payout, amount, payout.transactionId, reason);

    return null;
  }

  Future<Object?> _replace(
    ScopedDb db,
    ReplacePayoutTransaction command,
  ) async {
    final ReplacePayoutTransaction(:payoutId, :transactionId, :reason) =
        command;
    final state = await StateLoader.load(db);
    final payout = _payoutOf(state, payoutId);
    if (payout.transactionId == transactionId) return null;

    final inflow = _transaction(state!, transactionId);
    _checkInflow(state, state.openPeriod!, payout.dates.expected, inflow);
    final Transaction(:amount) = inflow;

    if (amount != payout.amount && reason == null) {
      throw const DomainError(DomainErrorCode.reasonRequired);
    }

    if (payout.transactionId case final was?) {
      await _assignments.undoPayout(db, was);
    }

    await _link(db, state, payout, amount, transactionId, reason);

    return null;
  }

  Future<Object?> _answerDelayed(
    ScopedDb db,
    AnswerDelayedPayout command,
  ) async {
    final AnswerDelayedPayout(:transactionId, :isPayout) = command;
    final state = await StateLoader.load(db);
    if (state == null) throw const DomainError(DomainErrorCode.notFound);

    final inflow = _transaction(state, transactionId);
    final period = state.openPeriod;
    final payout = state.payouts
        .where((payout) => payout.id == period?.payoutId)
        .firstOrNull;

    // Another device has given the same answer.
    if (isPayout
        ? payout?.transactionId == transactionId
        : inflow.assignment is OtherIncome) {
      return null;
    }

    if (period != null && inflow.occurredOn.compareTo(period.start) < 0) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }

    if (state.isLabelled(inflow) ||
        payout != null && payout.amount.minor != 0) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (payout == null ||
        !PayoutMatcher.delayed(state).any((other) => other.id == inflow.id)) {
      throw DomainError.invalidPayload('payload.transactionId');
    }

    if (isPayout) {
      await _link(db, state, payout, inflow.amount, transactionId, null);
    } else {
      await _assignments.assign(db, transactionId, const OtherIncome());
    }

    return null;
  }

  /// The payout of the open period: with its period closed it stays.
  static ConfirmedPayout _payoutOf(UserState? state, String id) {
    final payout = state?.payouts
        .where((payout) => payout.id == id)
        .firstOrNull;

    if (payout == null) throw const DomainError(DomainErrorCode.notFound);

    if (state!.openPeriod?.payoutId != id) {
      throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
    }

    return payout;
  }

  Future<void> _link(
    ScopedDb db,
    UserState state,
    ConfirmedPayout payout,
    Money amount,
    String transactionId,
    String? reason,
  ) async {
    await _update(db, state, payout, amount, transactionId, reason);
    await _assignments.assign(db, transactionId, Payout(payout.id));
  }

  /// It is that of the open period. When it came after all, the cuts of "no
  /// payout" are taken back.
  Future<void> _update(
    ScopedDb db,
    UserState state,
    ConfirmedPayout payout,
    Money amount,
    String? transactionId,
    String? reason,
  ) async {
    await updatePayout(
      db,
      payout.id,
      was: payout.amount,
      amount: amount,
      transactionId: transactionId,
      reason: reason,
      at: _clock.now(),
    );

    if (payout.amount.minor == 0 && amount.minor > 0) {
      await undoCuts(db, state.openPeriod!.id, _random);
    }
  }

  /// What becomes of each open item. Null: it is not marked.
  static Map<OpenItem, ClosingMarkKind?> _marksOf(
    UserState state,
    List<OpenItem> open,
    List<ClosingMark> marks,
  ) {
    final result = <OpenItem, ClosingMarkKind?>{
      for (final item in open) item: null,
    };

    // The initial period closes without a list.
    if (state.openPeriod!.kind == PeriodKind.initial && marks.isNotEmpty) {
      throw DomainError.invalidPayload('payload.closingMarks');
    }

    for (final (i, ClosingMark(item: ref, :mark)) in marks.indexed) {
      final planned = state.planItems
          .where((item) => item.id == ref.itemId)
          .firstOrNull;
      if (planned == null) throw const DomainError(DomainErrorCode.notFound);

      final item = open
          .where(
            (item) =>
                item.ref == ref ||
                item.ref.itemId == ref.itemId &&
                    !item.isContribution &&
                    PeriodCalendar.isOf(planned, item.ref.occurrence!, ref),
          )
          .firstOrNull;

      if (item == null || result[item] != null) {
        throw DomainError.invalidPayload('payload.closingMarks[$i].item');
      }

      if (mark == ClosingMarkKind.outside && item.isContribution ||
          mark == ClosingMarkKind.carried && !item.canBeCarried) {
        throw DomainError.invalidPayload('payload.closingMarks[$i].mark');
      }

      result[item] = mark;
    }

    return result;
  }

  /// Stores [mark] of the open [item] of [period], and what is carried of it to
  /// the period [openedId]. A period that [isEmpty] ends on its first day: the
  /// next one begins on the same day, and the contributions of both would have
  /// one mark.
  Future<void> _close(
    ScopedDb db,
    PeriodRef period,
    OpenItem item,
    ClosingMarkKind? mark,
    String openedId, {
    required DateTime at,
    required bool isEmpty,
  }) async {
    final OpenItem(:ref, :amount, :isContribution, :carriedFrom) = item;
    final isCarried = mark == ClosingMarkKind.carried;

    if (!isContribution || !isEmpty) {
      await setItemMark(
        db,
        id: _random.uuid(),
        itemId: ref.itemId,
        occurrence: ref.occurrence ?? period.start,
        periodId: carriedFrom ?? period.id,
        mark: mark?.name ?? 'not_marked',
        at: at,
        carriedTo: isCarried
            ? openedId
            : carriedFrom == null
            ? null
            : period.id,
      );
    }

    if (isCarried && isContribution) {
      await insertDeviation(
        db,
        id: _random.uuid(),
        periodId: openedId,
        item: ref,
        change: ExtraContribution(amount),
      );
    } else if (isCarried && item.changed != null) {
      await insertDeviation(
        db,
        id: _random.uuid(),
        periodId: openedId,
        item: ref,
        change: SetAmount(item.changed!),
      );
    }
  }

  /// What the expenses have taken from the reserve stays taken, the rest of the
  /// line goes there (UC-5.6).
  Future<void> _closeReserve(
    ScopedDb db,
    UserState state,
    PeriodRef period,
    ReserveView? reserve,
    DateTime at,
  ) async {
    if (reserve == null) return;

    var was = state.reserveEntries.fold(
      Money(0, state.currency),
      (sum, entry) => sum + entry,
    );

    for (final (kind, amount) in [
      ('consume', reserve.amount - was),
      ('replenish', reserve.lineLeft),
    ]) {
      if (amount.minor == 0) continue;

      await insertReserveEntry(
        db,
        id: _random.uuid(),
        kind: kind,
        amount: amount,
        was: was,
        periodId: period.id,
        at: at,
      );
      was += amount;
    }
  }

  /// The forecast of each goal and of the cushion, by plan item.
  static Map<String, GoalDates> _goalDates(FeedView before, FeedView after) {
    ForecastDates? of(FeedView feed, String itemId) => feed.savings
        .where((view) => view.itemId == itemId)
        .firstOrNull
        ?.forecast;

    return {
      for (final SavingsView(:itemId) in after.savings)
        itemId: GoalDates(before: of(before, itemId), after: of(after, itemId)),
    };
  }

  /// The mark is that of the payment, also when its day has changed since it was
  /// set (D-20).
  Future<Object?> _markPayment(ScopedDb db, MarkPayment command) async {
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

  static Transaction _transaction(UserState state, String id) =>
      state.accounts
          .expand((account) => state.transactionsOf(account.id))
          .where((transaction) => transaction.id == id)
          .firstOrNull ??
      (throw const DomainError(DomainErrorCode.notFound));

  /// An expense of any account and amount that has no other meaning yet.
  static void _checkExpense(UserState state, String id) {
    final expense = _transaction(state, id);

    if (expense.transferId != null || state.isLabelled(expense)) {
      throw const DomainError(DomainErrorCode.alreadyReviewed);
    }

    if (!expense.amount.isNegative) {
      throw DomainError.invalidPayload('payload.transactionId');
    }
  }
}
