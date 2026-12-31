import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;

Money _money(int minor) => Money(minor, _eur);

void main() {
  // (amount, shares, payer, of the payer, of the other one)
  final splits = <(int, ShareSpec, Payer, int, int)>[
    (10001, const EqualShares(), Payer.me, 5001, 5000),
    (10001, const EqualShares(), Payer.partner, 5001, 5000),
    // Half to even: up here.
    (10003, const EqualShares(), Payer.me, 5001, 5002),
    (10000, const PercentShares(33), Payer.partner, 6700, 3300),
    (10000, const PercentShares(67), Payer.me, 6700, 3300),
    // 0.33 and 0.67 of a cent.
    (1, const PercentShares(33), Payer.partner, 1, 0),
    (1, const PercentShares(67), Payer.partner, 0, 1),
    (10000, const PercentShares(0), Payer.me, 0, 10000),
    (10000, const PercentShares(100), Payer.me, 10000, 0),
    (
      maxAmountMinor,
      const PercentShares(1),
      Payer.partner,
      990000000000000,
      10000000000000,
    ),
    (
      10000,
      AmountShares(own: _money(7000), partner: _money(3000)),
      Payer.me,
      7000,
      3000,
    ),
    (
      10000,
      AmountShares(own: _money(7000), partner: _money(3000)),
      Payer.partner,
      3000,
      7000,
    ),
  ];

  for (final (amount, spec, payer, ofPayer, ofOther) in splits) {
    test('S-24b: ${spec.toJson()} of $amount paid by ${payer.name}', () {
      expect(Shares.split(_money(amount), spec, payer), (
        payer: _money(ofPayer),
        other: _money(ofOther),
      ));
    });
  }

  test('S-24b: the parts are always the whole amount', () {
    for (var amount = 1; amount < 300; amount++) {
      for (var percent = 0; percent <= 100; percent++) {
        for (final payer in Payer.values) {
          final spec = PercentShares(percent);
          final (payer: a, other: b) = Shares.split(
            _money(amount),
            spec,
            payer,
          );

          expect(a + b, _money(amount));
          expect(a.isNegative || b.isNegative, isFalse);
        }
      }
    }
  });

  test('amounts that are not the whole one are refused', () {
    for (final (own, partner) in [
      (_money(7000), _money(2999)),
      (_money(7000), _money(3001)),
      (_money(7000), Money(3000, currencies['USD']!)),
    ]) {
      expect(
        () => Shares.split(
          _money(10000),
          AmountShares(own: own, partner: partner),
          Payer.me,
        ),
        throwsA(
          isA<DomainError>().having(
            (e) => e.code,
            'code',
            DomainErrorCode.sharesMismatch,
          ),
        ),
      );
    }
  });
}
