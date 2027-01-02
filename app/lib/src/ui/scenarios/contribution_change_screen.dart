import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../money_text.dart';
import '../savings/savings_text.dart';
import '../sun_block.dart';
import 'change_content.dart';
import 'change_form.dart';

/// Another contribution to the cushion or to a savings pot without a date: that
/// of one with a date is counted by the server (UC-19).
class ContributionChangeScreen extends StatefulWidget {
  const ContributionChangeScreen({required this.of, this.change, super.key});

  final ChangeContext of;

  /// Null for a new one.
  final ContributionChange? change;

  @override
  State<ContributionChangeScreen> createState() =>
      _ContributionChangeScreenState();
}

class _ContributionChangeScreenState extends State<ContributionChangeScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.change) {
      null => '',
      ContributionChange(:final amount) => moneyInputText(context, amount),
    },
  );
  late final _targets = [
    for (final view in widget.of.plan.shown.feed?.savings ?? <SavingsView>[])
      if (view.date == null) view.target,
  ];
  late var _target = switch (widget.change) {
    null => _targets.length == 1 ? _targets.single : null,
    ContributionChange(:final target) =>
      _targets.contains(target) ? target : null,
  };
  late var _from = widget.change?.from ?? widget.of.plan.from;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ContributionChangeScreen(of: (:plan, :currency, :scenario), :change) =
        widget;
    final amount = AmountField.parse(_amount.text, currency);
    final target = _target;
    final was = target == null
        ? null
        : amountOf(contentOn(potOf(plan, target), _from));
    final missing = _targets.isEmpty
        ? texts.scenarioNoPots
        : amount == null
        ? texts.everydayMissing
        : target == null
        ? texts.ruleTargetMissing
        : amount == was
        ? texts.planUnchanged
        : null;

    return ChangeForm(
      title: texts.scenarioContribution,
      scenario: scenario,
      isNew: change == null,
      missing: missing,
      change: missing != null
          ? null
          : ContributionChange(_from, target: target!, amount: amount!),
      children: [
        SunBlock(
          child: AmountField(
            label: texts.potEach,
            controller: _amount,
            currency: currency,
            isLarge: true,
            hint: was == null
                ? null
                : texts.scenarioInPlan(moneyText(context, was)),
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
          ),
        ),
        AppCard(
          child: CardFields(
            children: [
              if (_targets.isNotEmpty)
                ChipField(
                  label: texts.ruleFor,
                  chips: [
                    for (final target in _targets)
                      Chip(
                        label: targetName(texts, plan.items, target),
                        isSelected: target == _target,
                        onTap: () => setState(() => _target = target),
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
