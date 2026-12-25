import 'package:vektor_core/vektor_core.dart';

/// The contribution of one period (UC-6.1).
abstract final class ContributionPolicy {
  /// Rounded up, so the last contribution is the smallest one.
  static Money byDate(Money target, Money accumulated, int remainingPayouts) {
    final missing = _notNegative(target - accumulated);

    return remainingPayouts > 0
        ? missing.divCeil(remainingPayouts)
        : Money(0, target.currency);
  }

  static Money asap(Money contribution, Money missing) =>
      contribution.minor < missing.minor ? contribution : _notNegative(missing);

  static Money _notNegative(Money amount) =>
      amount.isNegative ? Money(0, amount.currency) : amount;
}
