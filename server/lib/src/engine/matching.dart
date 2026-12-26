import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import 'user_state.dart';

/// The rules that the matching of transactions and payments shares. Every bound
/// is included (spec "Time").
bool isNear(LocalDate a, LocalDate b) => a.daysUntil(b).abs() <= matchingDays;

/// Whether [amount] differs from [base] by [percent] of [base] or less,
/// compared in whole minor units, so nothing is rounded.
bool isWithin(int percent, Money amount, Money base) =>
    (amount - base).minor.abs() * 100 <= base.minor.abs() * percent;

/// The best of [candidates]: that with the nearest amount to [t], then with the
/// nearest day, the earlier day and the smaller id, so the order of the rows
/// does not matter.
Transaction? nearestTo(Transaction t, Iterable<Transaction> candidates) {
  int byDistance(Transaction a, Transaction b) {
    int compare(int Function(Transaction) of) => of(a).compareTo(of(b));

    return [
      compare((x) => (x.amount.minor.abs() - t.amount.minor.abs()).abs()),
      compare((x) => x.occurredOn.daysUntil(t.occurredOn).abs()),
      a.occurredOn.compareTo(b.occurredOn),
      a.id.compareTo(b.id),
    ].firstWhere((result) => result != 0, orElse: () => 0);
  }

  return candidates.isEmpty
      ? null
      : candidates.reduce((a, b) => byDistance(b, a) < 0 ? b : a);
}
