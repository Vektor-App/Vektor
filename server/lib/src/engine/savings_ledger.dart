import 'package:vektor_core/vektor_core.dart';

import 'balance_calculator.dart';
import 'contribution_policy.dart';
import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'user_state.dart';

/// The money that is set aside.
abstract final class SavingsLedger {
  /// The contingency reserve (UC-5.6). Null until the line is set. With [before]
  /// only the expenses before that day count.
  static ReserveView? reserve(
    UserState state,
    LocalDate today, {
    LocalDate? before,
  }) {
    final period = state.openPeriod;
    final plan = PlanResolver.ofPeriod(state, today);
    final accountId =
        plan.reserveAccountId ??
        plan.schedule?.accountId ??
        state.everydayAccounts.firstOrNull?.id;

    if (period == null ||
        accountId == null ||
        plan.line == null && state.reserveEntries.isEmpty) {
      return null;
    }

    final zero = Money(0, state.currency);
    final line = period.kind == PeriodKind.initial ? null : plan.line?.amount;
    var lineLeft = line ?? zero;
    var amount = state.reserveEntries.fold(zero, (sum, entry) => sum + entry);
    final expenses = <CoveredExpense>[];

    for (final expense in peopleExpenses(state, period)) {
      if (before != null && expense.occurredOn.compareTo(before) >= 0) break;

      final spent = zero - expense.amount;
      final byLine = _smaller(spent, lineLeft);
      final byReserve = _smaller(spent - byLine, amount);

      lineLeft -= byLine;
      amount -= byReserve;
      expenses.add(
        CoveredExpense(
          transactionId: expense.id,
          byLine: byLine,
          byReserve: byReserve,
        ),
      );
    }

    return ReserveView(
      accountId: accountId,
      amount: amount,
      line: line,
      lineLeft: lineLeft,
      expenses: expenses,
    );
  }

  /// The goals and the cushion that are in the plan [today] or later: first the
  /// cushion, then the goals. With [before] as they were at the start of that
  /// day.
  static List<SavingsPot> pots(
    UserState state,
    LocalDate today, {
    LocalDate? before,
  }) {
    final plan = PlanResolver.current(state, today);
    final period = state.openPeriod;
    final opening = state.payouts
        .where((payout) => payout.id == period?.payoutId)
        .firstOrNull
        ?.dates
        .expected;
    final next = switch (period?.nextExpectedDate) {
      final date? when date.year <= maxPlanYear => date,
      _ => null,
    };

    /// With the payout that opened the period.
    int payoutsUntil(LocalDate date) =>
        (opening != null && opening.compareTo(date) <= 0 ? 1 : 0) +
        (next == null
            ? 0
            : PeriodCalendar.countPayouts(
                state.planItems,
                next,
                from: opening ?? next,
                to: date,
              ));

    return [
      for (final item in state.planItems)
        if (plan.items[item.id] ?? item.contentFrom(today).firstOrNull
            case final data? when data is Goal || data is Cushion)
          _pot(
            state,
            item.id,
            data,
            isInForce: plan.items.containsKey(item.id),
            payoutsUntil: payoutsUntil,
            before: before,
          ),
    ]..sort((a, b) {
      final byKind = (a.data is Goal ? 1 : 0).compareTo(b.data is Goal ? 1 : 0);

      return byKind != 0 ? byKind : a.itemId.compareTo(b.itemId);
    });
  }

  static SavingsPot _pot(
    UserState state,
    String itemId,
    PlanItemData data, {
    required bool isInForce,
    required int Function(LocalDate date) payoutsUntil,
    required LocalDate? before,
  }) {
    final zero = Money(0, state.currency);
    final target = data is Goal
        ? SavingsTarget.goal(itemId)
        : SavingsTarget.cushion;
    final period = state.openPeriod;
    final accumulated = SavingsLedger.accumulated(
      state,
      target,
      before: before,
    );
    final payoutsLeft = switch (data) {
      Goal(:final date?) => payoutsUntil(date),
      _ => null,
    };
    var planned = zero;
    var contribution = zero;
    var deposited = zero;
    var fromOutside = zero;

    if (period != null) {
      deposited = _deposited(state, target, from: period.start, before: before);
      fromOutside = _deposited(
        state,
        target,
        from: period.start,
        before: before,
        isFromOutside: true,
      );
    }

    if (period?.kind == PeriodKind.regular && isInForce) {
      // What happens within the period does not change its contribution.
      final atStart = SavingsLedger.accumulated(
        state,
        target,
        before: period!.start,
      );
      final fixed = data is Goal && data.date != null
          ? period.contributions[itemId]
          : null;

      planned =
          fixed ?? contributionOf(data, atStart, payoutsLeft: payoutsLeft ?? 0);
      final missing = data is Goal ? data.target - atStart : null;
      contribution = _changed(state, itemId, target, planned, missing);
      if (data is Goal) {
        // What was taken out since can be set aside again, see
        // `addToContribution`. It does not depend on [before], nor on whether
        // the money is back: the user has decided about the contribution.
        contribution = ContributionPolicy.asap(
          contribution,
          missing! + _takenSince(state, target, period.start),
        );
      }
    }

    // More can have come from another pot or from outside.
    final undeposited = contribution - deposited;
    final left = data is Goal
        ? ContributionPolicy.asap(undeposited, data.target - accumulated)
        : undeposited;

    return SavingsPot(
      itemId: itemId,
      target: target,
      data: data,
      accumulated: accumulated,
      planned: planned,
      contribution: contribution,
      deposited: deposited,
      fromOutside: fromOutside,
      left: left.isNegative ? zero : left,
      payoutsLeft: payoutsLeft,
    );
  }

  /// What is in [target], not below 0: the transfers to it and the events.
  /// With [before] only what was there at the start of that day, also the
  /// opening amount; a spend that was undone after it still counts then, unless
  /// [withUndone] is false.
  static Money accumulated(
    UserState state,
    SavingsTarget target, {
    LocalDate? before,
    bool withUndone = true,
  }) {
    final sum = sumOf(state, target, before: before, withUndone: withUndone);

    return sum.isNegative ? Money(0, state.currency) : sum;
  }

  /// The same, but it can be below 0.
  static Money sumOf(
    UserState state,
    SavingsTarget target, {
    LocalDate? before,
    bool withUndone = true,
  }) {
    final events = state.savingsEvents.where((event) => event.target == target);
    bool isBefore(SavingsEvent event) =>
        before == null ||
        event.kind == SavingsEventKind.opening ||
        state.timeZone.dateOf(event.at).compareTo(before) < 0;

    return events
        .where(
          (event) =>
              isBefore(event) ||
              !withUndone &&
                  event.kind == SavingsEventKind.cancel &&
                  events.any(
                    (spend) =>
                        spend.transactionId == event.transactionId &&
                        spend.kind != SavingsEventKind.cancel &&
                        isBefore(spend),
                  ),
        )
        .fold(
          _deposited(state, target, before: before) +
              _deposited(state, target, before: before, isFromOutside: true),
          (sum, event) => sum + event.amount,
        );
  }

  /// The opening amount of a goal or of the cushion, 0 without one.
  static Money openingOf(UserState state, SavingsTarget target) => state
      .savingsEvents
      .where(
        (event) =>
            event.target == target && event.kind == SavingsEventKind.opening,
      )
      .fold(Money(0, state.currency), (sum, event) => sum + event.amount);

  /// What the transfers have set aside in [target], or what has come from
  /// outside.
  static Money _deposited(
    UserState state,
    SavingsTarget target, {
    LocalDate? from,
    LocalDate? before,
    Set<String>? of,
    bool isFromOutside = false,
  }) => state.deposits
      .where(
        (deposit) =>
            deposit.isFromOutside == isFromOutside &&
            (of == null || deposit.transactionIds.any(of.contains)) &&
            (from == null || deposit.date.compareTo(from) >= 0) &&
            (before == null || deposit.date.compareTo(before) < 0),
      )
      .fold(
        Money(0, state.currency),
        (sum, deposit) => switch (deposit.amountFor(target)) {
          null => sum,
          final amount => sum + amount,
        },
      );

  /// What the transfers of the open period have set aside above the
  /// contributions, also for a pot that is gone since.
  static Money extra(UserState state, LocalDate today) {
    final zero = Money(0, state.currency);
    final start = state.openPeriod!.start;
    final contributions = {
      for (final pot in pots(state, today)) pot.target: pot.contribution,
    };
    final targets = {
      for (final deposit in state.deposits)
        for (final split in deposit.splits) split.target,
    };

    return targets
        .map(
          (target) =>
              _deposited(state, target, from: start) -
              (contributions[target] ?? zero),
        )
        .where((above) => above.minor > 0)
        .fold(zero, (sum, above) => sum + above);
  }

  /// The contribution of a period that starts with [accumulated].
  static Money contributionOf(
    PlanItemData data,
    Money accumulated, {
    required int payoutsLeft,
  }) => switch (data) {
    Goal(:final target, :final contribution?) => ContributionPolicy.asap(
      contribution,
      target - accumulated,
    ),
    Goal(:final target) => ContributionPolicy.byDate(
      target,
      accumulated,
      payoutsLeft,
    ),
    Cushion(:final contribution) => contribution,
    _ => throw ArgumentError.value(data, 'data'),
  };

  static Money sizeOf(PlanItemData data) => switch (data) {
    Goal(:final target) => target,
    Cushion(:final size) => size,
    _ => throw ArgumentError.value(data, 'data'),
  };

  /// [contribution] with the deviations of the open period. A goal gets no more
  /// than was [missing] when the period began, but for what was added to it.
  static Money _changed(
    UserState state,
    String itemId,
    SavingsTarget target,
    Money contribution,
    Money? missing,
  ) => state.deviations
      .where(
        (deviation) =>
            deviation.periodId == state.openPeriod?.id &&
            deviation.item.itemId == itemId,
      )
      .fold(
        _atMost(contribution, missing),
        (sum, deviation) => switch (deviation.change) {
          Skip() => Money(0, state.currency),
          SetAmount(:final amount) => _atMost(amount, missing),
          ExtraContribution(:final amount) =>
            _larger(
                  sum,
                  _deposited(
                    state,
                    target,
                    from: state.openPeriod!.start,
                    of: deviation.after,
                  ),
                ) +
                amount,
          MoveDate() => sum,
        },
      );

  /// What was taken out of [target] on the day [start] or later, above zero.
  static Money _takenSince(
    UserState state,
    SavingsTarget target,
    LocalDate start,
  ) => state.savingsEvents
      .where(
        (event) =>
            event.target == target &&
            event.amount.isNegative &&
            state.timeZone.dateOf(event.at).compareTo(start) >= 0,
      )
      .fold(Money(0, state.currency), (sum, event) => sum - event.amount);

  static Money _atMost(Money contribution, Money? missing) => missing == null
      ? contribution
      : ContributionPolicy.asap(contribution, missing);

  /// The status of [pot]. [shortfall] is that of its contributions.
  static SavingsStatus status(
    UserState state,
    SavingsPot pot,
    ContributionShortfall? shortfall,
  ) {
    final isEnough = pot.accumulated.minor >= pot.size.minor;
    final period = state.openPeriod;

    if (pot.data is Cushion) {
      return isEnough
          ? SavingsStatus.full
          : _hasWithdrawal(state)
          ? SavingsStatus.recovering
          : SavingsStatus.building;
    }

    if (isEnough) return SavingsStatus.reached;

    if (pot.payoutsLeft == 0) {
      if (period?.kind == PeriodKind.regular) {
        return SavingsStatus.deadlinePassed;
      }

      // Without a schedule the payouts are not known.
      if (period?.nextExpectedDate != null) return SavingsStatus.notOnTrack;
    }

    return shortfall == null
        ? SavingsStatus.building
        : SavingsStatus.notOnTrack;
  }

  static bool _hasWithdrawal(UserState state) {
    final events = state.savingsEvents.where(
      (event) => event.target == SavingsTarget.cushion,
    );
    // One that has taken nothing is undone without an event.
    int count(SavingsEventKind kind) => events
        .where((event) => event.kind == kind && event.amount.minor != 0)
        .length;

    // Each cancellation is of one withdrawal, which can be made again.
    return count(SavingsEventKind.withdrawal) > count(SavingsEventKind.cancel);
  }

  /// The account of a goal or of the cushion that can still get money. Null when
  /// it is not in the plan, or when its end is planned.
  static String? accountOf(
    UserState state,
    SavingsTarget target,
    LocalDate today,
  ) {
    final item = state.planItems
        .where(
          (item) =>
              item.deletedFrom == null &&
              (target.itemId == null
                  ? item.made.firstOrNull?.data is Cushion
                  : item.id == target.itemId),
        )
        .firstOrNull;

    return switch (item?.contentFrom(today).firstOrNull) {
      Goal(:final accountId) when target.itemId != null => accountId,
      Cushion(:final accountId) when target.itemId == null => accountId,
      _ => null,
    };
  }

  /// What the rules have set aside in the open period (UC-6.5).
  static List<SetAsideByRule> byRule(UserState state) => [
    for (final Deposit(:splits, :transactionIds, :ruleAppliedAt)
        in state.deposits)
      if (ruleAppliedAt != null &&
          state.openPeriod != null &&
          PeriodCalendar.periodOf(
                state,
                state.timeZone.dateOf(ruleAppliedAt),
              ) ==
              state.openPeriod)
        for (final Split(:target, :amount) in splits)
          SetAsideByRule(
            transactionId: transactionIds.first,
            target: target,
            amount: amount,
          ),
  ];

  /// The accounts with more set aside than there is on them (UC-6.3).
  static List<SetAsideMoreThanBalance> aboveBalance(
    UserState state,
    List<SavingsView> savings,
    ReserveView? reserve,
  ) {
    final zero = Money(0, state.currency);
    final warnings = <SetAsideMoreThanBalance>[];

    for (final Account(:id) in state.activeAccounts) {
      final setAside = {
        for (final SavingsView(:accountId, :target, :accumulated) in savings)
          if (accountId == id) target: accumulated,
      };
      final free = _freeOn(state, id, setAside, reserve);

      if (free != null &&
          free.isNegative &&
          (setAside.values.any((amount) => amount.minor > 0) ||
              reserve?.accountId == id && reserve!.amount.minor > 0)) {
        warnings.add(
          SetAsideMoreThanBalance(accountId: id, amount: zero - free),
        );
      }
    }

    return warnings;
  }

  /// What is on the account and is not set aside. Null: its balance is not
  /// known.
  static Money? freeOn(UserState state, String accountId, LocalDate today) =>
      _freeOn(state, accountId, {
        for (final pot in pots(state, today))
          if (pot.accountId == accountId) pot.target: pot.accumulated,
      }, reserve(state, today));

  static Money? _freeOn(
    UserState state,
    String accountId,
    Map<SavingsTarget, Money> setAside,
    ReserveView? reserve,
  ) {
    final balance = BalanceCalculator.current(state, accountId);
    if (balance == null) return null;

    final zero = Money(0, state.currency);
    final asOf = state.timeZone.dateOf(balance.asOf);
    // The account does not show these transfers yet.
    final onTheWay = state.deposits
        .where(
          (deposit) => !deposit.isCredited && deposit.date.compareTo(asOf) >= 0,
        )
        .expand((deposit) => setAside.keys.map(deposit.amountFor))
        .nonNulls
        .fold(zero, (sum, amount) => sum + amount);

    return [
      if (reserve?.accountId == accountId) reserve!.amount,
      ...setAside.values,
    ].fold<Money>(
      balance.available + onTheWay,
      (left, amount) => left - amount,
    );
  }

  /// The expenses "for people and the unexpected" of [period], by date.
  static List<Transaction> peopleExpenses(UserState state, PeriodRef period) =>
      state
          .expensesFor((assignment) => assignment is PeopleUnexpected)
          .where(
            (expense) =>
                PeriodCalendar.periodOf(state, expense.occurredOn) == period,
          )
          .toList()
        ..sort((a, b) {
          final byDate = a.occurredOn.compareTo(b.occurredOn);

          return byDate != 0 ? byDate : a.id.compareTo(b.id);
        });

  static Money _larger(Money a, Money b) => (a - b).isNegative ? b : a;

  static Money _smaller(Money a, Money b) => (a - b).isNegative ? a : b;
}

/// A goal or the cushion in the open period.
class SavingsPot {
  const SavingsPot({
    required this.itemId,
    required this.target,
    required this.data,
    required this.accumulated,
    required this.planned,
    required this.contribution,
    required this.deposited,
    required this.fromOutside,
    required this.left,
    required this.payoutsLeft,
  });

  final String itemId;
  final SavingsTarget target;

  /// Of the current period, or what the item starts with later.
  final PlanItemData data;
  final Money accumulated;

  /// [contribution] before the deviations of the period.
  final Money planned;
  final Money contribution;
  final Money deposited;
  final Money fromOutside;

  /// The undeposited part of [contribution].
  final Money left;

  /// Only for a goal "by a date".
  final int? payoutsLeft;

  Money get size => SavingsLedger.sizeOf(data);

  String get accountId => switch (data) {
    Goal(:final accountId) || Cushion(:final accountId) => accountId,
    _ => throw StateError('$itemId is not for savings'),
  };
}
