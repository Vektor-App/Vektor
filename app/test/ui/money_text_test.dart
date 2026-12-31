import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/money_text.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  for (final (language, texts) in [
    (
      'en',
      [
        '1,684.20',
        '-0.05',
        '0.00',
        '1,234,567',
        '-1.234',
        '9,999,999,999,999.99',
      ],
    ),
    (
      'ru',
      [
        '1\u00A0684,20',
        '-0,05',
        '0,00',
        '1\u00A0234\u00A0567',
        '-1,234',
        '9\u00A0999\u00A0999\u00A0999\u00A0999,99',
      ],
    ),
    (
      'uk',
      [
        '1\u00A0684,20',
        '-0,05',
        '0,00',
        '1\u00A0234\u00A0567',
        '-1,234',
        '9\u00A0999\u00A0999\u00A0999\u00A0999,99',
      ],
    ),
  ]) {
    testWidgets('amounts are exact and in the language: $language', (
      tester,
    ) async {
      late BuildContext context;
      await tester.pumpWidget(
        Localizations(
          locale: Locale(language),
          delegates: GlobalMaterialLocalizations.delegates,
          child: Builder(
            builder: (inner) {
              context = inner;

              return const SizedBox();
            },
          ),
        ),
      );
      await tester.pump();
      final amounts = [
        for (final (minor, code) in [
          (168420, 'EUR'),
          (-5, 'EUR'),
          (0, 'EUR'),
          (1234567, 'JPY'),
          (-1234, 'KWD'),
          (999999999999999, 'EUR'),
        ])
          Money(minor, currencies[code]!),
      ];

      expect([for (final amount in amounts) moneyText(context, amount)], texts);

      // What a field starts with is read back as the same amount. The last one
      // is longer than a field takes.
      for (final amount in amounts.take(5)) {
        expect(
          AmountField.parse(
            moneyInputText(context, amount),
            amount.currency,
            allowsNegative: true,
          ),
          amount,
        );
      }
    });
  }
}
