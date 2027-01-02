import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../feed/can_spend.dart';
import '../labeled_field.dart';
import '../theme.dart';
import 'income_input.dart';

/// The usual and the cautious income of a payout, each an amount or a rate for
/// some hours (UC-3).
class IncomeFields extends StatelessWidget {
  const IncomeFields({
    required this.input,
    required this.currency,
    required this.onChanged,
    this.hasNone = false,
    super.key,
  });

  final IncomeInput input;

  /// The primary one.
  final Currency currency;
  final VoidCallback onChanged;

  /// "No income" can be chosen.
  final bool hasNone;

  void _handleKind({required bool isRate, bool isNone = false}) {
    input
      ..isRate = isRate
      ..isNone = isNone;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final income = input.read(currency);
    final codes = {
      for (final FieldError(:field, :code)
          in income?.validate() ?? const <FieldError>[])
        field: code,
    };
    String? errorOf(String field) => switch (codes[field]) {
      null => null,
      DomainErrorCode.cautiousAboveUsual => texts.incomeCautiousAbove,
      _ => texts.incomeTooLarge,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        ChipField(
          label: texts.incomeExpected,
          chips: [
            for (final (isRate, label) in [
              (false, texts.entryAmount),
              (true, texts.incomeRate),
            ])
              Chip(
                label: label,
                isSelected: !input.isNone && isRate == input.isRate,
                onTap: () => _handleKind(isRate: isRate),
              ),
            if (hasNone)
              Chip(
                label: texts.scenarioNoIncome,
                isSelected: input.isNone,
                onTap: () => _handleKind(isRate: input.isRate, isNone: true),
              ),
          ],
        ),
        for (final (field, value, data, title, amountLabel, hint) in [
          (
            'usual',
            input.usual,
            income?.usual,
            texts.incomeUsualTitle,
            texts.incomeUsual,
            null,
          ),
          (
            'cautious',
            input.cautious,
            income?.cautious,
            texts.incomeCautiousTitle,
            texts.incomeCautious,
            texts.incomeCautiousHint,
          ),
        ])
          if (!input.isNone)
            input.isRate
                ? _RateFields(
                    title: title,
                    hint: hint,
                    input: value,
                    // One that is too large cannot be counted.
                    each: codes[field] == DomainErrorCode.invalidPayload
                        ? null
                        : data?.amount(),
                    error: errorOf(field),
                    onChanged: onChanged,
                  )
                : AmountField(
                    label: amountLabel,
                    hint: hint,
                    controller: value.amount,
                    currency: currency,
                    error: errorOf(field),
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => onChanged(),
                  ),
      ],
    );
  }
}

class _RateFields extends StatelessWidget {
  const _RateFields({
    required this.title,
    required this.hint,
    required this.input,
    required this.each,
    required this.error,
    required this.onChanged,
  });

  final String title;
  final String? hint;
  final IncomeValueInput input;

  /// The income of one payout. Null while it is not known.
  final Money? each;
  final String? error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final fields = [
      for (final (label, controller) in [
        (texts.incomeRateOne, input.rate),
        (texts.incomeHours, input.hours),
      ])
        LabeledField(
          label: label,
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_formatter],
          textInputAction: TextInputAction.next,
          onChanged: (_) => onChanged(),
        ),
    ];

    // The name of the group: the fields of the other one have the same labels.
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          ExcludeSemantics(child: Text(title, style: textTheme.titleMedium)),
          if (hint case final hint?) Text(hint, style: muted),
          // In a large font a number does not fit in a half of the card.
          if (MediaQuery.textScalerOf(context).scale(1) > 1.3)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenFields,
              children: fields,
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpace.betweenFields,
              children: [for (final field in fields) Expanded(child: field)],
            ),
          if (each case final each?)
            AmountLine(
              label: texts.incomeEach,
              amount: each,
              style: textTheme.bodyMedium!.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              amountStyle: textTheme.titleMedium,
            ),
          if (error case final error?)
            Text(
              error,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.error,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

/// The form of `Decimal`, while it is typed.
final _pattern = RegExp(r'^(\d{1,12}([.,]\d{0,6})?)?$');

/// Between thousands in a copied number.
final _spaces = RegExp('[ \u00A0\u202F]');

final _formatter = TextInputFormatter.withFunction((old, next) {
  final text = next.text.replaceAll(_spaces, '');
  if (!_pattern.hasMatch(text)) return old;
  if (text == next.text) return next;

  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
});
