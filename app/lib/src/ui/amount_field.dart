import 'dart:math';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'card_columns.dart';
import 'control.dart';
import 'labeled_field.dart';
import 'seen_whole.dart';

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
    this.autofocus = false,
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

  /// Only of the large one: a screen begins with it.
  final bool autofocus;
  final String? hint;
  final String? error;
  final ValueChanged<Money?>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputAction? textInputAction;

  @override
  Widget build(BuildContext context) =>
      AtMost(width: AtMost.field, child: _build(context));

  Widget _build(BuildContext context) {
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
    final pale = colorScheme.onSurface.withValues(alpha: 0.75);

    return SeenWhole(
      hasMessage: error != null,
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: textTheme.bodyLarge),
            _WholeNumber(
              controller: controller,
              placeholder: zero,
              builder: (style, padding) => TextField(
                controller: controller,
                enabled: !isLocked,
                autofocus: autofocus,
                cursorColor: colorScheme.onSurface,
                style: isLocked ? style.copyWith(color: pale) : style,
                keyboardType: keyboardType,
                inputFormatters: [formatter],
                onChanged: handleChanged,
                onSubmitted: handleSubmitted,
                textInputAction: textInputAction,
                // The theme gives every field a fill and a frame.
                decoration: InputDecoration(
                  isCollapsed: true,
                  contentPadding: padding,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  hintText: zero,
                  hintStyle: style.copyWith(color: pale),
                ),
              ),
            ),
            if (note != null)
              Text(
                note,
                style: error == null
                    ? textTheme.bodyMedium
                    : textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Makes the letters of the main number smaller when it does not fit in one
/// line. The height stays, so nothing below moves.
class _WholeNumber extends StatelessWidget {
  const _WholeNumber({
    required this.controller,
    required this.placeholder,
    required this.builder,
  });

  /// The caret after the last letter.
  static const _caretWidth = 4;

  final TextEditingController controller;
  final String placeholder;

  /// The padding fills the height, all of it can be tapped.
  final Widget Function(TextStyle style, EdgeInsets padding) builder;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.displayLarge!;
    final size = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    final height = size * style.height!;
    final textDirection = Directionality.of(context);

    // The scale of the system is in the size already: it does not have to be
    // the same for a smaller one.
    return MediaQuery.withNoTextScaling(
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, constraints) => ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final text = controller.text;
              final painter = TextPainter(
                text: TextSpan(
                  text: text.isEmpty ? placeholder : text,
                  style: style.copyWith(fontSize: size),
                ),
                textDirection: textDirection,
              )..layout();
              final ratio = min(
                1.0,
                (constraints.maxWidth - _caretWidth) / painter.width,
              );
              painter.dispose();

              return builder(
                style.copyWith(fontSize: size * ratio),
                EdgeInsets.symmetric(vertical: height * (1 - ratio) / 2),
              );
            },
          ),
        ),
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
