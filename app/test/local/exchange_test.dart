import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/exchange.dart';
import 'package:vektor_app/src/ui/exchange/exchange_text.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  const row = {
    'id': 'e',
    'from_account': 'card',
    'from_amount': 40000,
    'to_account': 'crowns',
    'to_amount': 900100,
    'date': '2026-12-20',
    'from_tx': 'a',
    'to_tx': 'b',
    'history': <Object?>[],
  };
  Map<String, Object?> amounts(int from, int to) => {
    'from': {'minor': from, 'currency': 'EUR'},
    'to': {'minor': to, 'currency': 'CZK'},
  };

  test('AC-193: a row is read with both amounts as they are', () {
    final record = readExchange(row);

    expect((record.fromMinor, record.toMinor), (40000, 900100));
    expect(record.date, LocalDate(2026, 12, 20));
    expect((record.fromId, record.toId), ('a', 'b'));
    expect(record.changes, isEmpty);
  });

  test('the last correction comes first', () {
    final record = readExchange({
      ...row,
      'history': [
        for (final (at, was, became) in [
          ('2026-12-21T09:00:00Z', 900000, 890000),
          ('2026-12-22T09:00:00Z', 890000, 900100),
        ])
          {
            'at': at,
            'was': amounts(40000, was),
            'became': amounts(40000, became),
          },
      ],
    });

    expect(
      [for (final change in record.changes) change.became.to.minor],
      [900100, 890000],
    );
  });

  test('a row that this version cannot read is refused', () {
    for (final change in [
      {'date': null},
      {'from_amount': '400'},
      {
        'history': ['x'],
      },
      {
        'history': [
          {'at': '2026-12-21T09:00:00Z', 'was': 1, 'became': 2},
        ],
      },
    ]) {
      expect(() => readExchange({...row, ...change}), throwsFormatException);
    }
  });

  testWidgets('S-22d: AC-44: the rate is rounded only as a text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: SizedBox(),
      ),
    );
    await tester.pump();
    final context = tester.element(find.byType(SizedBox));
    Money money(int minor, String code) => Money(minor, currencies[code]!);
    String rate(Money from, Money to) {
      final (:rate, :unit) = rateText(context, (from: from, to: to));

      return '$rate $unit';
    }

    const crowns = 'CZK per 1 EUR';
    expect(rate(money(40000, 'EUR'), money(900000, 'CZK')), '22.5 $crowns');
    expect(rate(money(40000, 'EUR'), money(900100, 'CZK')), '22.5025 $crowns');
    expect(rate(money(39000, 'EUR'), money(880000, 'CZK')), '22.5641 $crowns');
    expect(rate(money(30000, 'EUR'), money(680000, 'CZK')), '22.6667 $crowns');
    // The same back again: never below 1.
    expect(rate(money(900000, 'CZK'), money(40000, 'EUR')), '22.5 $crowns');
    expect(rate(money(95, 'EUR'), money(100, 'USD')), '1.0526 USD per 1 EUR');
    expect(rate(money(100, 'EUR'), money(95, 'USD')), '1.0526 EUR per 1 USD');
    expect(rate(money(100, 'EUR'), money(100, 'CZK')), '1 $crowns');
    // Without cents.
    expect(
      rate(money(10000, 'EUR'), money(17250, 'JPY')),
      '172.5 JPY per 1 EUR',
    );
    expect(
      rate(money(17250, 'JPY'), money(10000, 'EUR')),
      '172.5 JPY per 1 EUR',
    );
    // Large ones do not lose anything on the way.
    expect(
      rate(money(maxAmountMinor, 'EUR'), money(maxAmountMinor, 'CZK')),
      '1 $crowns',
    );
    expect(
      rate(money(1, 'EUR'), money(123456789, 'CZK')),
      '123,456,789 $crowns',
    );

    ExchangeAmounts dollars(int minor) =>
        (from: money(10000, 'EUR'), to: money(minor, 'USD'));
    expect(rateChange(context, dollars(10500), dollars(11000)), (
      was: '1.05',
      became: '1.1',
      unit: 'USD per 1 EUR',
    ));
    // The other currency is the larger one now.
    expect(rateChange(context, dollars(10500), dollars(8000)), (
      was: '1.05 USD per 1 EUR',
      became: '1.25 EUR per 1 USD',
      unit: null,
    ));
  });
}
