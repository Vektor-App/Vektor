import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import 'plan_resolver.dart';
import 'user_state.dart';

/// The payout that the user can confirm now (UC-9).
abstract final class PayoutMatcher {
  /// From the payday on, with the largest inflow of the open period that has no
  /// purpose and is not much older: a salary can be below the threshold. Before
  /// it, or without such a one, only with a large one that waits in the review,
  /// the nearest to the payday, and not when it can be the payout of the open
  /// period, see [delayed]. One that was not the delayed payout can still be
  /// this one, from the payday on.
  static PayoutToConfirm? suggestion(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final expected = period?.nextExpectedDate;
    if (period == null || expected == null) return null;

    final isPayday = today.compareTo(expected) >= 0;
    final large = _waiting(state);
    final waiting = delayed(state).isEmpty ? large : const <String>{};
    final isAfterNone = isPayday && _payoutOf(state)?.amount.minor == 0;
    bool isRefused(Transaction t) => isAfterNone && t.assignment is OtherIncome;
    int daysBefore(Transaction t) => t.occurredOn.daysUntil(expected);
    final inflows =
        [
          for (final inflow in state.transactionsOf(accountOf(state, expected)))
            if (inflow.transferId == null &&
                inflow.amount.minor > 0 &&
                inflow.occurredOn.compareTo(period.start) >= 0)
              inflow,
        ]..sort((a, b) {
          final byDay = daysBefore(a).abs().compareTo(daysBefore(b).abs());

          return byDay != 0 ? byDay : a.id.compareTo(b.id);
        });
    final recent = [
      if (isPayday)
        for (final inflow in inflows)
          if ((inflow.assignment == null || isRefused(inflow)) &&
              daysBefore(inflow) <= matchingDays)
            inflow,
    ];
    // Not another income of before in the place of a new salary.
    final fresh = recent.where(
      (inflow) => isAfterNone && large.contains(inflow.id),
    );
    final found = recent.isEmpty
        ? inflows
              .where(
                (inflow) =>
                    (waiting.contains(inflow.id) || isRefused(inflow)) &&
                    (!isPayday || daysBefore(inflow) <= earlyPayoutDays),
              )
              .firstOrNull
        : (fresh.isEmpty ? recent : fresh).reduce(
            (a, b) => b.amount.minor > a.amount.minor ? b : a,
          );

    return found == null && !isPayday
        ? null
        : PayoutToConfirm(expected, transactionId: found?.id);
  }

  /// What can be the payout of the open period, after "no payout": the large
  /// inflows on its account that wait in the review, the first ones first.
  static List<Transaction> delayed(UserState state) {
    final period = state.openPeriod;
    final payout = _payoutOf(state);
    if (period == null || payout == null || payout.amount.minor != 0) {
      return const [];
    }

    final waiting = _waiting(state);

    return [
      for (final inflow in state.transactionsOf(
        accountOf(state, payout.dates.expected),
      ))
        if (waiting.contains(inflow.id) &&
            inflow.transferId == null &&
            inflow.amount.minor > 0 &&
            inflow.occurredOn.compareTo(period.start) >= 0)
          inflow,
    ]..sort((a, b) {
      final byDay = a.occurredOn.compareTo(b.occurredOn);
      final byAmount = b.amount.minor.compareTo(a.amount.minor);

      return byDay != 0
          ? byDay
          : byAmount != 0
          ? byAmount
          : a.id.compareTo(b.id);
    });
  }

  static ConfirmedPayout? _payoutOf(UserState state) => state.payouts
      .where((payout) => payout.id == state.openPeriod?.payoutId)
      .firstOrNull;

  static Set<String?> _waiting(UserState state) => {
    for (final item in state.reviewItems)
      if (item.kind == ReviewItemKind.large ||
          item.kind == ReviewItemKind.discrepancy)
        item.transactionId,
  };

  /// The account of the payout of [expected]. Null when its schedule has ended:
  /// the payout stays.
  static String? accountOf(UserState state, LocalDate expected) =>
      PlanResolver.planAt(state, expected).schedule?.accountId;
}
