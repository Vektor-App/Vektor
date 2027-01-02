import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../plan/income_fields.dart';
import '../plan/income_input.dart';
import '../plan/plan_item_name.dart';
import 'change_content.dart';
import 'change_form.dart';

/// Another income from some day on, or none (UC-19).
class IncomeChangeScreen extends StatefulWidget {
  const IncomeChangeScreen({required this.of, this.change, super.key});

  final ChangeContext of;

  /// Null for a new one.
  final IncomeChange? change;

  @override
  State<IncomeChangeScreen> createState() => _IncomeChangeScreenState();
}

class _IncomeChangeScreenState extends State<IncomeChangeScreen> {
  late final _income = _start();
  late var _from = widget.change?.from ?? widget.of.plan.from;

  /// That of the change, a new one begins with that of the plan.
  IncomeInput _start() {
    final income = switch (widget.change) {
      null => _ofPlan(widget.of.plan.from),
      IncomeChange(:final usual, :final cautious) => ExpectedIncome(
        usual: usual,
        cautious: cautious,
      ),
    };
    if (income == null) return IncomeInput();

    return IncomeInput.of(context, income)
      ..isNone = income.usual.amount().minor == 0;
  }

  ExpectedIncome? _ofPlan(LocalDate day) {
    final plan = widget.of.plan;
    final item = planItemOf<ExpectedIncome>(plan.items, plan.today);

    return contentOn(item, day) as ExpectedIncome?;
  }

  @override
  void dispose() {
    _income.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final IncomeChangeScreen(of: (:plan, :currency, :scenario), :change) =
        widget;
    final income = _income.read(currency);
    final isSame =
        income != null && '${income.toJson()}' == '${_ofPlan(_from)?.toJson()}';
    final missing =
        _income.missing(texts, currency) ??
        (isSame ? texts.planUnchanged : null);

    return ChangeForm(
      title: texts.incomeExpected,
      scenario: scenario,
      isNew: change == null,
      missing: missing,
      change: income == null
          ? null
          : IncomeChange(_from, usual: income.usual, cautious: income.cautious),
      children: [
        AppCard(
          child: CardFields(
            children: [
              IncomeFields(
                input: _income,
                currency: currency,
                hasNone: true,
                onChanged: () => setState(() {}),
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
