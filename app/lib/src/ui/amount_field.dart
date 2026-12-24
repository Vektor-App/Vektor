import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'labeled_field.dart';

/// Up to 12 digits, then a point or a comma and the minor units.
const _maxWholeDigits = 12;

/// An amount of money, zero or more. The large one stands in a `SunBlock`.
class AmountField extends StatelessWidget {
  const AmountField({
    required this.label,
    required this.controller,
    required this.currency,
    this.isLarge = false,
    this.hint,
    this.error,
    this.onChanged,
    super.key,
  });

  /// The amount in a [text] of this field. Null when there is none yet.
  static Money? parse(String text, Currency currency) {
    final amount = text.replaceAll(_spaces, '');
    if (!_pattern(currency).hasMatch(amount)) return null;
    if (!amount.contains(RegExp(r'\d'))) return null;

    final [whole, ...rest] = amount.split(RegExp('[.,]'));
    final fraction = rest.firstOrNull ?? '';

    return Money(
      int.parse('$whole${fraction.padRight(currency.minorDigits, '0')}'),
      currency,
    );
  }

  final String label;
  final TextEditingController controller;
  final Currency currency;
  final bool isLarge;
  final String? hint;
  final String? error;
  final ValueChanged<Money?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final zero = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: currency.minorDigits,
    ).format(0);
    final pattern = _pattern(currency);
    final keyboardType = TextInputType.numberWithOptions(
      decimal: currency.minorDigits > 0,
    );
    // Keeps the old text when the new one cannot become an amount.
    final formatter = TextInputFormatter.withFunction((old, next) {
      final amount = _withoutSpaces(next);

      return pattern.hasMatch(amount.text) ? amount : old;
    });
    void handleChanged(String text) => onChanged?.call(parse(text, currency));

    if (!isLarge) {
      return LabeledField(
        label: label,
        controller: controller,
        placeholder: zero,
        hint: hint,
        error: error,
        keyboardType: keyboardType,
        inputFormatters: [formatter],
        onChanged: handleChanged,
      );
    }

    final ThemeData(:textTheme, :colorScheme) = Theme.of(context);
    final note = error ?? hint;

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodyLarge),
          TextField(
            controller: controller,
            style: textTheme.displayLarge,
            keyboardType: keyboardType,
            inputFormatters: [formatter],
            onChanged: handleChanged,
            // The theme gives every field a fill and a frame.
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              hintText: zero,
              hintStyle: textTheme.displayLarge?.copyWith(
                color: colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
          if (note != null)
            Text(
              note,
              style: error == null
                  ? textTheme.bodyMedium
                  : textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}

/// Between thousands in a copied amount, some of them do not break a line.
final _spaces = RegExp('[ \u00A0\u202F]');

TextEditingValue _withoutSpaces(TextEditingValue value) {
  if (!value.text.contains(_spaces)) return value;

  final beforeCursor = value.selection.textBefore(value.text);

  return TextEditingValue(
    text: value.text.replaceAll(_spaces, ''),
    selection: TextSelection.collapsed(
      offset: beforeCursor.replaceAll(_spaces, '').length,
    ),
  );
}

RegExp _pattern(Currency currency) => switch (currency.minorDigits) {
  0 => RegExp('^\\d{0,$_maxWholeDigits}\$'),
  final digits => RegExp('^\\d{0,$_maxWholeDigits}([.,]\\d{0,$digits})?\$'),
};
