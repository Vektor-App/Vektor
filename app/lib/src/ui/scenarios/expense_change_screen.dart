import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../sun_block.dart';
import 'change_form.dart';

/// An expense that the plan does not have, once or in every period (UC-19).
class ExpenseChangeScreen extends StatefulWidget {
  const ExpenseChangeScreen({required this.of, this.change, super.key});

  final ChangeContext of;

  /// Null for a new one.
  final ExtraExpense? change;

  @override
  State<ExpenseChangeScreen> createState() => _ExpenseChangeScreenState();
}

class _ExpenseChangeScreenState extends State<ExpenseChangeScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.change) {
      null => '',
      ExtraExpense(:final amount) => moneyInputText(context, amount),
    },
  );
  late final _name = TextEditingController(text: widget.change?.name);
  late var _repeat = widget.change?.repeat ?? ExpenseRepeat.everyPeriod;
  late var _from = widget.change?.from ?? widget.of.plan.from;

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    super.dispose();
  }

  void _handleChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ExpenseChangeScreen(of: (:plan, :currency, :scenario), :change) =
        widget;
    final amount = AmountField.parse(_amount.text, currency);
    final name = _name.text.trim();
    final isNameLong = name.length > maxNameLength;
    final missing = amount == null || amount.minor == 0
        ? texts.ruleAmountMissing
        : name.isEmpty
        ? texts.accountNameMissing
        : isNameLong
        ? texts.accountNameRefused
        : null;

    return ChangeForm(
      title: texts.scenarioExpense,
      scenario: scenario,
      isNew: change == null,
      missing: missing,
      change: missing != null
          ? null
          : ExtraExpense(_from, name: name, amount: amount!, repeat: _repeat),
      children: [
        SunBlock(
          child: AmountField(
            label: texts.entryAmount,
            controller: _amount,
            currency: currency,
            isLarge: true,
            textInputAction: TextInputAction.next,
            onChanged: (_) => _handleChange(),
          ),
        ),
        AppCard(
          child: CardFields(
            children: [
              LabeledField(
                label: texts.accountName,
                controller: _name,
                error: isNameLong ? texts.accountNameRefused : null,
                textInputAction: TextInputAction.done,
                onChanged: (_) => _handleChange(),
              ),
              ChipField(
                label: texts.eventRepeat,
                chips: [
                  for (final (repeat, label) in [
                    (ExpenseRepeat.everyPeriod, texts.paymentEveryPeriod),
                    (ExpenseRepeat.once, texts.eventOnce),
                  ])
                    Chip(
                      label: label,
                      isSelected: repeat == _repeat,
                      onTap: () => setState(() => _repeat = repeat),
                    ),
                ],
              ),
              ChangeFromField(
                plan: plan,
                value: _from,
                onChanged: (day) => setState(() => _from = day),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
