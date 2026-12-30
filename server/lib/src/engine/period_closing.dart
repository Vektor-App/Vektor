import 'package:vektor_core/vektor_core.dart';

import 'can_spend_calculator.dart';
import 'period_calendar.dart';
import 'savings_ledger.dart';
import 'user_state.dart';
import 'yearly_events.dart';

/// What a payout leaves in the open period, which it closes (UC-9.2). The items
/// are divided by the earlier of its two dates, the money by the actual one.
class PeriodClosing {
  PeriodClosing(UserState state, this.payout) : _state = state.counted;

  final UserState _state;
  final PayoutDates payout;

  late final LocalDate _start = payout.actual!;

  /// The first day of the items of the new period, and the last day of the plan
  /// of this one.
  late final LocalDate firstOfNext = PeriodCalendar.firstItemDate(payout);
  late final LocalDate _last = dayBefore(firstOfNext);

  late final List<SavingsPot> _pots = SavingsLedger.pots(
    _state,
    _last,
    before: _start,
  );

  /// Null without a line and a reserve.
  late final ReserveView? reserve = SavingsLedger.reserve(
    _state,
    _last,
    before: _start,
  );

  /// The unmarked payments, the events without an expense and the undeposited
  /// contributions.
  List<OpenItem> openItems() {
    final (from, _) = CanSpendCalculator.paymentDates(_state, _last);

    return [
      for (final (items, isCarried) in [
        (CanSpendCalculator.carriedPayments(_state), true),
        (CanSpendCalculator.payments(_state, from, firstOfNext), false),
        (YearlyEvents.carried(_state), true),
        (YearlyEvents.between(_state, from, firstOfNext), false),
      ])
        for (final CanSpendItem(:id, :amount, :occurrence, :spent) in items)
          if (spent == null || spent.minor == 0)
            OpenItem(
              ItemRef(id, occurrence),
              amount: Money(0, _state.currency) - amount,
              canBeCarried: !isCarried,
              carriedFrom: isCarried
                  ? _periodOf(ItemRef(id, occurrence))
                  : null,
              changed: _changed(ItemRef(id, occurrence)),
            ),
      for (final SavingsPot(:itemId, :left, :data) in _pots)
        if (left.minor > 0)
          OpenItem(
            ItemRef(itemId),
            amount: left,
            canBeCarried: data is! Goal || data.date == null,
          ),
    ];
  }

  Money? _changed(ItemRef ref) => switch (PeriodCalendar.changeOf(
    _state,
    _state.planItems.firstWhere((item) => item.id == ref.itemId),
    ref.occurrence!,
  )) {
    SetAmount(:final amount) => amount,
    _ => null,
  };

  String? _periodOf(ItemRef ref) =>
      _state.itemMarks.firstWhere((mark) => mark.item == ref).periodId;

  /// The goals whose last payout before the date was that of this period, and
  /// that did not get to their amount.
  List<SavingsPot> missedGoals() {
    final opened = _state.payouts
        .where((payout) => payout.id == _state.openPeriod!.payoutId)
        .firstOrNull
        ?.dates
        .expected;

    return [
      for (final pot in _pots)
        if (pot.data case Goal(:final date?)
            when date.compareTo(payout.expected) < 0 &&
                (opened == null || date.compareTo(opened) >= 0) &&
                pot.accumulated.minor < pot.size.minor)
          pot,
    ];
  }
}

class OpenItem {
  const OpenItem(
    this.ref, {
    required this.amount,
    required this.canBeCarried,
    this.carriedFrom,
    this.changed,
  });

  /// Without an occurrence it is a contribution.
  final ItemRef ref;
  final Money amount;

  /// Once, and not to a goal by a date: its contribution is computed again.
  final bool canBeCarried;

  /// The period that it was carried from.
  final String? carriedFrom;

  /// The amount of a payment or an event, when it is not that of the plan.
  final Money? changed;

  bool get isContribution => ref.occurrence == null;
}
