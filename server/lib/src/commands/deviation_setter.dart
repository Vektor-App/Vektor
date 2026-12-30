import 'package:vektor_core/vektor_core.dart';

import '../engine/can_spend_calculator.dart';
import '../engine/forecaster.dart';
import '../engine/period_calendar.dart';
import '../engine/plan_resolver.dart';
import '../engine/savings_ledger.dart';
import '../engine/user_state.dart';
import '../store/period_store.dart';
import '../store/scoped_db.dart';

/// Changes an item of the open period only (UC-10.5). An item has one deviation,
/// a new one replaces it; only the other day of an event is besides its amount,
/// and extra contributions add up.
class DeviationSetter {
  const DeviationSetter(this._random);

  final RandomSource _random;

  /// Gives [ref] with the date that the item has now. [at] is the place of the
  /// item and of the change in the command. Of "no payout" a [mayBeCut] keeps
  /// what it has replaced.
  Future<ItemRef> set(
    ScopedDb db,
    UserState state,
    LocalDate today,
    ItemRef ref,
    DeviationChange change, {
    String? reason,
    String at = 'payload',
    bool mayBeCut = false,
  }) async {
    final UserState(:counted) = state;
    final (item, found) = _find(counted, today, ref, '$at.item');
    final data = item.made.first.data!;
    final isPossible = switch (change) {
      Skip() || SetAmount() => true,
      MoveDate() => data is YearlyEvent && !_isCarried(state, found),
      // Only of what is not allocated, see [addToContribution].
      ExtraContribution() => false,
    };

    if (!isPossible) throw DomainError.invalidPayload('$at.change');

    switch (change) {
      case SetAmount(:final amount) when amount.currency != state.currency:
        throw DomainError.invalidPayload('$at.change.amount');
      case MoveDate(:final date):
        final (from, _) = CanSpendCalculator.paymentDates(state, today);

        if (date.compareTo(from) < 0) {
          throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
        }

        if (date.year > maxPlanYear) {
          throw DomainError.invalidPayload('$at.change.date');
        }
      default:
    }

    final isCut = mayBeCut && _isLess(counted, today, found, change);

    await _replace(db, state, item, found, change, reason, isCut: isCut);

    return found;
  }

  /// Adds [amount] of what is not allocated to the contribution of this period,
  /// or to what is set aside already when that is more: two devices cannot give
  /// the same money twice. [itemAt] and [amountAt] are their places in the
  /// command.
  Future<void> addToContribution(
    ScopedDb db,
    UserState state,
    LocalDate today,
    ItemRef ref,
    Money amount, {
    String? reason,
    String itemAt = 'payload.item',
    String amountAt = 'payload.change.amount',
  }) async {
    final UserState(:counted) = state;
    final (item, found) = _find(counted, today, ref, itemAt);
    final data = item.made.first.data;

    if (data is! Goal && data is! Cushion) {
      throw DomainError.invalidPayload('payload.change');
    }

    final free = Forecaster.allocationView(counted, today)!.free;
    final SavingsPot(:target, :size, :accumulated, :left) = SavingsLedger.pots(
      counted,
      today,
    ).firstWhere((pot) => pot.itemId == item.id);

    if (amount.currency != state.currency ||
        amount.minor > free.minor ||
        data is Goal && (size - accumulated - left - amount).isNegative) {
      throw DomainError.invalidPayload(amountAt);
    }

    // The next one comes on top of this one.
    final start = state.openPeriod!.start;

    await insertDeviation(
      db,
      id: _random.uuid(),
      periodId: state.openPeriod!.id,
      item: found,
      change: ExtraContribution(amount),
      reason: reason,
      after: {
        for (final deposit in state.deposits)
          if (!deposit.isFromOutside &&
              deposit.amountFor(target) != null &&
              deposit.date.compareTo(start) >= 0)
            ...deposit.transactionIds,
      },
    );
  }

  Future<void> _replace(
    ScopedDb db,
    UserState state,
    PlanItem item,
    ItemRef ref,
    DeviationChange change,
    String? reason, {
    required bool isCut,
  }) async {
    final replaced = <String>[];

    for (final Deviation(:id, :periodId, item: other, change: old)
        in state.deviations) {
      final isSame =
          periodId == state.openPeriod!.id &&
          (other == ref ||
              ref.occurrence != null &&
                  PeriodCalendar.isOf(item, ref.occurrence!, other));

      // The new day of a skipped event: it is expected again.
      if (isSame &&
          (change is MoveDate
              ? old is MoveDate || old is Skip
              : old is! MoveDate)) {
        replaced.add(id);
      }
    }

    final cutFrom = isCut ? await deviationsToKeep(db, replaced) : null;

    for (final id in replaced) {
      await deleteDeviation(db, id);
    }

    await insertDeviation(
      db,
      id: _random.uuid(),
      periodId: state.openPeriod!.id,
      item: ref,
      change: change,
      reason: reason,
      cutFrom: cutFrom,
    );
  }

  /// Whether the period needs less money for [ref] with the [change].
  static bool _isLess(
    UserState state,
    LocalDate today,
    ItemRef ref,
    DeviationChange change,
  ) {
    final amount = switch (change) {
      Skip() => 0,
      SetAmount(:final amount) => amount.minor,
      MoveDate() || ExtraContribution() => null,
    };

    return amount != null &&
        Forecaster.allocation(state, today)
            .expand((group) => group.items)
            .any(
              (item) =>
                  ItemRef(item.id, item.occurrence) == ref &&
                  amount < -item.amount.minor,
            );
  }

  /// The item [ref] of the open period, with the date that it has now.
  static (PlanItem, ItemRef) _find(
    UserState state,
    LocalDate today,
    ItemRef ref,
    String at,
  ) {
    final item = state.planItems
        .where((item) => item.id == ref.itemId && !item.isArchived)
        .firstOrNull;
    final data = item?.made.firstOrNull?.data;

    if (item == null || data == null) {
      throw const DomainError(DomainErrorCode.notFound);
    }

    final ItemRef(:occurrence) = ref;

    if (data is MandatoryPayment || data is YearlyEvent) {
      final (from, to) = CanSpendCalculator.paymentDates(state, today);
      final date = occurrence == null
          ? null
          : _datesOf(state, item, from, to)
                .where(
                  (date) =>
                      PeriodCalendar.isSameOccurrence(item, date, occurrence),
                )
                .firstOrNull;

      if (date != null) {
        const settled = {MarkKind.paid, MarkKind.outside, MarkKind.skipped};
        final mark = PeriodCalendar.markOf(state, item, date)?.kind;

        if (!settled.contains(mark)) return (item, ItemRef(item.id, date));
      } else if (occurrence != null && occurrence.compareTo(from) < 0) {
        throw const DomainError(DomainErrorCode.closedPeriodsNotRewritten);
      }
    } else if (occurrence == null &&
        PlanResolver.current(state, today).items.containsKey(item.id) &&
        (data is EverydaySpending ||
            // The initial period has neither (spec "Initial period").
            state.openPeriod!.kind == PeriodKind.regular &&
                (data is PeopleLine || data is Goal || data is Cushion))) {
      return (item, ref);
    }

    throw DomainError.invalidPayload(at);
  }

  /// The planned dates of a payment or an event of the open period, also of an
  /// event that was moved out of it: it can be moved back.
  static List<LocalDate> _datesOf(
    UserState state,
    PlanItem item,
    LocalDate from,
    LocalDate to,
  ) => [
    for (final (carried, date) in PeriodCalendar.carried(state))
      if (carried.id == item.id) date,
    ...PeriodCalendar.eventDates(state, item, from, to),
    for (final Deviation(:periodId, item: ref, :change) in state.deviations)
      if (change is MoveDate &&
          periodId == state.openPeriod!.id &&
          ref.itemId == item.id)
        ref.occurrence!,
  ];

  static bool _isCarried(UserState state, ItemRef ref) =>
      PeriodCalendar.carried(state).any(
        (carried) =>
            carried.$1.id == ref.itemId && carried.$2 == ref.occurrence,
      );
}
