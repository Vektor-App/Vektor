import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;

import '../ids.dart';
import '../limits.dart';
import '../store/scoped_db.dart';
import '../store/state_store.dart';
import 'balance_calculator.dart';
import 'can_spend_calculator.dart';
import 'debt_ledger.dart';
import 'everyday_spending.dart';
import 'forecaster.dart';
import 'hints.dart';
import 'payment_matcher.dart';
import 'payout_matcher.dart';
import 'savings_ledger.dart';
import 'scenario_planner.dart';
import 'state_loader.dart';
import 'time_zone.dart';
import 'user_state.dart';

typedef _Key = (UserId userId, int rev, LocalDate today);
typedef _Entry = ({FeedView feed, DateTime? validUntil});

class FeedBuilder {
  /// The last used is at the end. Every change of the data, the settings
  /// included, has a new rev.
  final _cache = <_Key, _Entry>{};

  /// The feed as the database is now. Null until the currency and the time zone
  /// are set.
  Future<FeedView?> feedFor(ScopedDb db, DateTime now) async {
    final (:rev, :timeZone, :primaryCurrency) = await loadFeedUser(db);
    if (timeZone == null || primaryCurrency == null) return null;

    final key = (db.userId, rev, TimeZone(timeZone).dateOf(now));
    final cached = _cache.remove(key);

    if (cached != null && !_isOver(cached, now)) {
      _cache[key] = cached;

      return cached.feed;
    }

    final state = await StateLoader.load(db);
    if (state == null) return null;

    final feed = build(state, now);

    // A transaction with changes can still be rolled back, and the next one
    // would get the same rev with other data.
    if (db.revs.isEmpty) {
      _cache[key] = (feed: feed, validUntil: _validUntil(state, feed, now));
      if (_cache.length > feedCacheSize) _cache.remove(_cache.keys.first);
    }

    return feed;
  }

  static FeedView build(UserState all, DateTime now) {
    final state = all.counted;
    final period = state.openPeriod;
    final today = state.timeZone.dateOf(now);
    final canSpend = CanSpendCalculator.compute(state, now);
    final everydayLeft = Forecaster.everydayLeft(state, today);
    final (payouts, savings) = Forecaster.forecast(
      state,
      canSpend,
      everydayLeft,
      today,
    );
    final reserve = SavingsLedger.reserve(state, today);
    final toConfirm = PayoutMatcher.suggestion(state, today);

    return FeedView(
      rev: state.rev,
      computedFor: today,
      current: CurrentPeriodView(
        kind: period?.kind,
        start: period?.start,
        balances: _balances(all, canSpend, now, isActive: true),
        archivedBalances: _balances(all, canSpend, now, isActive: false),
        reviewCount: state.reviewItems.length,
        everydaySpent: period == null
            ? null
            : EverydaySpending.actual(state, period),
        everydayLeft: everydayLeft,
        payments: CanSpendCalculator.markablePayments(state, today),
        reserve: reserve,
        allocation: Forecaster.allocationView(state, today),
      ),
      canSpend: canSpend,
      payouts: payouts,
      savings: savings,
      debts: DebtLedger.views(state),
      shared: _shared(state),
      warnings: [
        for (final source in state.sources)
          if (_isSilent(source, now))
            Silence(
              deviceId: source.deviceId,
              package: source.package,
              appLabel: source.appLabel,
              days: now.difference(source.heardAt).inDays,
            ),
        if ([
              for (final item in state.reviewItems)
                if (item.kind == ReviewItemKind.duplicate) item.id,
            ]
            case final ids when ids.isNotEmpty)
          DuplicatesWaiting(ids),
        for (final view in savings)
          if (view.status == SavingsStatus.notOnTrack) NotOnTrack(view.itemId),
        ...SavingsLedger.aboveBalance(state, savings, reserve),
        for (final SavingsView(:target, :left) in savings)
          if (left.minor > 0) Undeposited(target: target, amount: left),
        ...SavingsLedger.byRule(state),
        // Without the line the forecast is too high.
        if (payouts.isNotEmpty &&
            !state.planItems.any(
              (item) => item
                  .contentFrom(payouts.first.expectedDate)
                  .any((data) => data is PeopleLine),
            ))
          const LineNotSet(),
      ],
      suggestions: [
        ?toConfirm,
        for (final Transaction(:id) in PayoutMatcher.delayed(state))
          if (id != toConfirm?.transactionId) DelayedPayoutCandidate(id),
        ...PaymentMatcher.suggestions(state, canSpend, today),
      ],
      hints: Hints.compute(state, today),
      layers: [
        for (final scenario in state.scenarios)
          ScenarioPlanner.layer(state, scenario, now),
      ],
    );
  }

  /// The accounts of the second currency too, after the others: they are in no
  /// sum, so nothing depends on them [besides].
  static List<BalanceView> _balances(
    UserState state,
    CanSpendView? canSpend,
    DateTime now, {
    required bool isActive,
  }) => [
    for (final account in state.accounts)
      if (account.isActive == isActive)
        if (BalanceCalculator.current(state, account.id) case final balance?)
          BalanceView(
            accountId: account.id,
            available: balance.available,
            posted: balance.posted,
            source: balance.source,
            asOf: balance.asOf,
            holds: balance.holds,
            besides: canSpend == null
                ? null
                : _besides(state, account, balance.available, canSpend, now),
            firstAt: balance.firstAt,
          ),
    if (state.second case final second?)
      ..._balances(second, null, now, isActive: isActive),
  ];

  /// How much more than by the [balance] of [account] "can spend" changes when
  /// it goes to the archive, or comes back: by its holds and by what was said
  /// there. Null when it does not.
  static Money? _besides(
    UserState state,
    Account account,
    Money balance,
    CanSpendView canSpend,
    DateTime now,
  ) {
    final other = state.withOther(account);
    if (other == null) return null;

    final change =
        CanSpendCalculator.compute(other.counted, now).untilPayout -
        canSpend.untilPayout;
    final besides = account.type != AccountType.everyday
        ? change
        : account.isActive
        ? change + balance
        : change - balance;

    return besides.minor == 0 ? null : besides;
  }

  static List<SharedView> _shared(UserState state) {
    final balances = <String, Money>{};

    if (state.hasLedgers) {
      for (final SharedRecord(:pairId, :claim) in state.shared) {
        balances.update(pairId, (sum) => sum + claim, ifAbsent: () => claim);
      }
    }

    return [
      for (final MapEntry(key: pairId, value: balance) in balances.entries)
        SharedView(pairId: pairId, balance: balance),
    ];
  }

  static bool _isSilent(NotificationSource source, DateTime now) =>
      !source.isWarningHidden &&
      now.difference(source.heardAt) > Duration(days: source.silenceDays);

  static bool _isOver(_Entry entry, DateTime now) =>
      entry.validUntil?.isBefore(now) ?? false;

  /// The feed changes within a day when a balance becomes too old, and when an
  /// app is silent for one more day. Null when none will.
  static DateTime? _validUntil(UserState state, FeedView feed, DateTime now) {
    final moments = [
      for (final balance in feed.current.balances)
        balance.asOf.add(oldBalanceAfter),
      for (final NotificationSource(:heardAt, :silenceDays) in state.sources)
        for (final days in [silenceDays, now.difference(heardAt).inDays + 1])
          heardAt.add(Duration(days: days)),
    ].where((moment) => !moment.isBefore(now)).toList()..sort();

    return moments.firstOrNull;
  }
}
