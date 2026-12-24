import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'control.dart';
import 'labeled_field.dart';

/// Up to 12 digits, then a point or a comma and the minor units.
const _maxWholeDigits = 12;

/// An amount of money, zero or more unless it [allowsNegative]. The large one
/// stands in a `SunBlock`.
class AmountField extends StatelessWidget {
  const AmountField({
    required this.label,
    required this.controller,
    required this.currency,
    this.isLarge = false,
    this.allowsNegative = false,
    this.hint,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    super.key,
  });

  /// The amount in a [text] of this field. Null when there is none yet.
  static Money? parse(
    String text,
    Currency currency, {
    bool allowsNegative = false,
  }) {
    final amount = _plain(text);
    if (!_pattern(currency, allowsNegative).hasMatch(amount)) return null;
    if (!amount.contains(RegExp(r'\d'))) return null;

    final [whole, ...rest] = amount.replaceFirst('-', '').split(RegExp('[.,]'));
    final fraction = rest.firstOrNull ?? '';
    final minor = int.parse(
      '$whole${fraction.padRight(currency.minorDigits, '0')}',
    );

    // Not `-minor`: on the web that makes a negative zero.
    return Money(amount.startsWith('-') ? 0 - minor : minor, currency);
  }

  final String label;
  final TextEditingController controller;
  final Currency currency;
  final bool isLarge;
  final bool allowsNegative;
  final String? hint;
  final String? error;
  final ValueChanged<Money?>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    final zero = NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: currency.minorDigits,
    ).format(0);
    final pattern = _pattern(currency, allowsNegative);
    final keyboardType = TextInputType.numberWithOptions(
      decimal: currency.minorDigits > 0,
      signed: allowsNegative,
    );
    // Keeps the old text when the new one cannot become an amount.
    final formatter = TextInputFormatter.withFunction((old, next) {
      final amount = _plainValue(next);

      return pattern.hasMatch(amount.text) ? amount : old;
    });
    void handleChanged(String text) =>
        onChanged?.call(parse(text, currency, allowsNegative: allowsNegative));
    void handleSubmitted(String _) => onSubmitted?.call();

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
        onSubmitted: handleSubmitted,
        textInputAction: textInputAction,
      );
    }

    final ThemeData(:textTheme, :colorScheme) = Theme.of(context);
    final note = error ?? hint;
    final isLocked = Locked.of(context);
    final pale = textTheme.displayLarge?.copyWith(
      color: colorScheme.onSurface.withValues(alpha: 0.55),
    );

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodyLarge),
          TextField(
            controller: controller,
            enabled: !isLocked,
            style: isLocked ? pale : textTheme.displayLarge,
            keyboardType: keyboardType,
            inputFormatters: [formatter],
            onChanged: handleChanged,
            onSubmitted: handleSubmitted,
            textInputAction: textInputAction,
            // The theme gives every field a fill and a frame.
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              filled: false,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              hintText: zero,
              hintStyle: pale,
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

/// Without spaces, and with the minus of the keyboard for the one of a copied
/// amount.
String _plain(String text) =>
    text.replaceAll(_spaces, '').replaceAll('\u2212', '-');

TextEditingValue _plainValue(TextEditingValue value) {
  final text = _plain(value.text);
  if (text == value.text) return value;

  final beforeCursor = value.selection.textBefore(value.text);

  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: _plain(beforeCursor).length),
  );
}

RegExp _pattern(Currency currency, bool allowsNegative) {
  final sign = allowsNegative ? '-?' : '';

  return switch (currency.minorDigits) {
    0 => RegExp('^$sign\\d{0,$_maxWholeDigits}\$'),
    final digits => RegExp(
      '^$sign\\d{0,$_maxWholeDigits}([.,]\\d{0,$digits})?\$',
    ),
  };
}
