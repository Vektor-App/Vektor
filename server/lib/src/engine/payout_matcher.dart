import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import 'plan_resolver.dart';
import 'user_state.dart';

/// The payout that the user can confirm now (UC-9).
abstract final class PayoutMatcher {
  /// From the payday on, with the largest inflow of the open period that has no
  /// purpose and is not much older: a salary can be below the threshold. Before it
  /// only with a large one that waits in the review, the nearest to the payday.
  static PayoutToConfirm? suggestion(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final expected = period?.nextExpectedDate;
    if (period == null || expected == null) return null;

    final isPayday = today.compareTo(expected) >= 0;
    final waiting = {
      for (final item in state.reviewItems)
        if (item.kind == ReviewItemKind.large ||
            item.kind == ReviewItemKind.discrepancy)
          item.transactionId,
    };
    final inflows =
        [
          for (final inflow in state.transactionsOf(accountOf(state, expected)))
            if ((isPayday
                    ? inflow.assignment == null &&
                          inflow.occurredOn.daysUntil(expected) <= matchingDays
                    : waiting.contains(inflow.id)) &&
                inflow.transferId == null &&
                inflow.amount.minor > 0 &&
                inflow.occurredOn.compareTo(period.start) >= 0)
              inflow,
        ]..sort((a, b) {
          int distance(Transaction t) => t.occurredOn.daysUntil(expected).abs();
          final byAmount = isPayday ? b.amount.minor - a.amount.minor : 0;
          if (byAmount != 0) return byAmount;

          final byDay = distance(a).compareTo(distance(b));

          return byDay != 0 ? byDay : a.id.compareTo(b.id);
        });

    return inflows.isEmpty && !isPayday
        ? null
        : PayoutToConfirm(expected, transactionId: inflows.firstOrNull?.id);
  }

  /// The account of the payout of [expected]. Null when its schedule has ended:
  /// the payout stays.
  static String? accountOf(UserState state, LocalDate expected) =>
      PlanResolver.planAt(state, expected).schedule?.accountId;
}
