import 'package:vektor_core/vektor_core.dart';

import 'contribution_policy.dart';
import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'savings_ledger.dart';
import 'user_state.dart';

/// The goals and the cushion on the payouts ahead (UC-6, UC-7.3).
class SavingsForecast {
  /// [free] is what the current period leaves, [next] the next payout.
  SavingsForecast(
    UserState state,
    this._pots, {
    required this._next,
    required Money free,
    required LocalDate today,
  }) : _items = state.planItems,
       _planned = _Path(_pots, today),
       _usual = _Path(_pots, today, money: free),
       _cautious = _Path(_pots, today, money: free);

  final List<SavingsPot> _pots;
  final List<PlanItem> _items;
  final LocalDate _next;

  /// With every contribution of the plan, whether there is money for it or not:
  /// that is what the free balance is without.
  final _Path _planned;

  /// With a contribution only as far as there is money for it.
  final _Path _usual;
  final _Path _cautious;
  final _shortfalls = <String, ContributionShortfall>{};

  /// The contributions of [payout], by plan item. [others] is what its other
  /// deductions take. [debts], which have no priority, go before all of them:
  /// above zero they bring money.
  Map<String, Money> add(
    LocalDate payout,
    Plan plan,
    Corridor income,
    Map<PriorityKind, Money> others, {
    required Money debts,
  }) {
    final contributions = _contributionsOf(_planned, payout, plan);
    _planned.save(contributions, payout, plan);
    _findShortfalls(payout, plan, income.cautious, others, contributions);

    for (final (path, money) in [
      (_usual, income.usual),
      (_cautious, income.cautious),
    ]) {
      path.pay(
        _contributionsOf(path, payout, plan),
        payout,
        plan,
        money + debts,
        others,
      );
    }

    return contributions;
  }

  ForecastDates datesOf(String itemId) => ForecastDates(
    usual: _usual.dates[itemId],
    cautious: _cautious.dates[itemId],
  );

  ContributionShortfall? shortfallOf(String itemId) => _shortfalls[itemId];

  /// Those with a last contribution on [payout], the last one added, and what
  /// is in them after it.
  Iterable<(SavingsTarget, Money)> reachedOn(LocalDate payout) => [
    for (final pot in _pots)
      if (_usual.dates[pot.itemId] == payout &&
          !_usual.fullBefore.contains(pot.itemId))
        (pot.target, _usual.saved[pot.itemId]!),
  ];

  Map<String, Money> _contributionsOf(
    _Path path,
    LocalDate payout,
    Plan plan,
  ) => {
    for (final SavingsPot(:itemId) in _pots)
      if (plan.items[itemId] case final data?)
        itemId: SavingsLedger.contributionOf(
          data,
          path.saved[itemId]!,
          payoutsLeft: switch (data) {
            Goal(:final date?) => PeriodCalendar.countPayouts(
              _items,
              _next,
              from: payout,
              to: date,
            ),
            _ => 0,
          },
        ),
  };

  /// Only the income of the payout itself counts here, not what is free after
  /// the payouts before it (AC-27).
  void _findShortfalls(
    LocalDate payout,
    Plan plan,
    Money income,
    Map<PriorityKind, Money> others,
    Map<String, Money> contributions,
  ) {
    var left = income;

    for (final ref in plan.ranking) {
      final id = plan.idOf(ref);
      final amount = contributions[id] ?? others[ref.kind];
      if (amount == null) continue;

      if (plan.items[id] case Goal(kind: GoalKind.byDate)
          when amount.minor > 0 && amount.minor > left.minor) {
        _shortfalls[id!] ??= ContributionShortfall(
          payout: payout,
          left: left.isNegative ? Money(0, left.currency) : left,
          contribution: amount,
        );
      }

      left -= amount;
    }
  }
}

/// What is saved after each payout, by plan item.
class _Path {
  _Path(List<SavingsPot> pots, LocalDate today, {this.money})
    : saved = {for (final pot in pots) pot.itemId: pot.accumulated + pot.left} {
    for (final SavingsPot(:itemId, :size) in pots) {
      if (saved[itemId]!.minor >= size.minor) {
        dates[itemId] = today;
        fullBefore.add(itemId);
      }
    }
  }

  final Map<String, Money> saved;

  /// When each one gets to its amount, which can grow on the way.
  final dates = <String, LocalDate>{};

  /// Those that had it before the first payout, which can be today too.
  final fullBefore = <String>{};

  /// What is free after the last payout. Null: it does not matter.
  Money? money;

  void save(Map<String, Money> contributions, LocalDate payout, Plan plan) {
    for (final MapEntry(key: id, value: amount) in contributions.entries) {
      final size = SavingsLedger.sizeOf(plan.items[id]!);
      saved[id] = saved[id]! + amount;

      if (saved[id]!.minor >= size.minor) {
        dates[id] ??= payout;
      } else {
        dates.remove(id);
        fullBefore.remove(id);
      }
    }
  }

  /// The most important first, each as far as there is money.
  void pay(
    Map<String, Money> contributions,
    LocalDate payout,
    Plan plan,
    Money income,
    Map<PriorityKind, Money> others,
  ) {
    var left = money! + income;
    final paid = <String, Money>{};

    for (final ref in plan.ranking) {
      final id = plan.idOf(ref);

      if (contributions[id] case final contribution?) {
        final amount = ContributionPolicy.asap(contribution, left);
        paid[id!] = amount;
        left -= amount;
      } else if (others[ref.kind] case final amount?) {
        left -= amount;
      }
    }

    money = left;
    save(paid, payout, plan);
  }
}
