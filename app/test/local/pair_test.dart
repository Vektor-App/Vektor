import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/local/pair.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  const row = {
    'id': 'p',
    'partner': 'sam',
    'status': 'invited',
    'is_inviter': false,
    'invited_at': '2026-12-20T09:00:00.000Z',
    'currency': 'EUR',
    'default_shares': {'type': 'equal'},
  };
  Pair read(PairStatus status, {required bool isInviter}) =>
      readPair({...row, 'status': status.name, 'is_inviter': isInviter});

  test('a row is read, also without the other one', () {
    final pair = readPair(row);

    expect(pair.partner, 'sam');
    expect(pair.currency.code, 'EUR');
    expect(pair.invitedAt, DateTime.utc(2026, 12, 20, 9));
    expect(readPair({...row, 'partner': null}).partner, isNull);
    expect(pair.defaultShares, isA<EqualShares>());
    expect(
      readPair({
        ...row,
        'default_shares': {'type': 'percent', 'own': 60},
      }).defaultShares.toJson(),
      {'type': 'percent', 'own': 60},
    );
  });

  test('S-23e: a refusal is only shown to the one who has asked', () {
    for (final (status, isInviter, isReceived, isSent, isLinked) in [
      (PairStatus.invited, false, true, false, false),
      (PairStatus.invited, true, false, true, false),
      (PairStatus.declined, false, false, false, false),
      (PairStatus.declined, true, false, true, false),
      (PairStatus.active, false, false, false, true),
      (PairStatus.active, true, false, false, true),
      (PairStatus.broken, false, false, false, true),
      (PairStatus.broken, true, false, false, true),
    ]) {
      final pair = read(status, isInviter: isInviter);

      expect(
        (pair.isReceived, pair.isSent, pair.isLinked),
        (isReceived, isSent, isLinked),
        reason: '$status, inviter: $isInviter',
      );
    }
  });

  test('a row that this version cannot read is refused', () {
    for (final change in [
      {'id': null},
      {'status': 'paused'},
      {'is_inviter': null},
      {'invited_at': null},
      {'invited_at': 'yesterday'},
      {'currency': null},
      {'currency': 'XYZ'},
    ]) {
      expect(() => readPair({...row, ...change}), throwsFormatException);
    }
    // It is refused by the core.
    expect(
      () => readPair({...row, 'default_shares': null}),
      throwsA(isA<Exception>()),
    );
  });
}
