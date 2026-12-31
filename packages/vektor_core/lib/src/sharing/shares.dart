import '../errors/domain_error.dart';
import '../money/money.dart';
import 'share_spec.dart';

/// Who of a pair has paid, as one of them sees it.
enum Payer { me, partner }

abstract final class Shares {
  /// The parts of a positive [amount]. That of the one who has not paid is
  /// rounded half to even, the payer has the rest. Throws `sharesMismatch` when
  /// the parts of an [AmountShares] are not the whole of it.
  static ({Money payer, Money other}) split(
    Money amount,
    ShareSpec spec,
    Payer payer,
  ) {
    final isMine = payer == Payer.me;
    final other = switch (spec) {
      EqualShares() => _percentOf(amount, 50),
      PercentShares(:final own) => _percentOf(amount, isMine ? 100 - own : own),
      AmountShares(:final own, :final partner) =>
        own.currency == amount.currency &&
                partner.currency == amount.currency &&
                own + partner == amount
            ? (isMine ? partner : own)
            : throw const DomainError(DomainErrorCode.sharesMismatch),
    };

    return (payer: amount - other, other: other);
  }

  static Money _percentOf(Money amount, int percent) {
    final hundredths = BigInt.from(amount.minor) * BigInt.from(percent);
    final hundred = BigInt.from(100);
    final whole = hundredths ~/ hundred;
    final rest = (hundredths % hundred).toInt();
    final isUp = rest > 50 || rest == 50 && whole.isOdd;

    return Money.fromBigInt(isUp ? whole + BigInt.one : whole, amount.currency);
  }
}
