import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../day_text.dart';
import '../history/became_text.dart';
import '../money_text.dart';
import '../pill.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../whole_words.dart';
import 'scenarios_builder.dart';

/// Rent, 950.00 instead of 780.00.
typedef _Value = ({String? label, Money? was, Money became});

/// To compare them.
String textOf(List<ScenarioChange> changes) =>
    jsonEncode([for (final change in changes) change.toJson()]);

/// The content of the [item] on [day], of one that begins later its first one.
PlanItemData? contentOn(PlanItem? item, LocalDate day) =>
    item?.at(day) ?? item?.versions.firstOrNull?.data;

/// What a payment, an event, the everyday spending, the cushion or a savings pot
/// takes from the payouts. Null for anything else.
Money? amountOf(PlanItemData? content) => switch (content) {
  MandatoryPayment(:final amount) ||
  YearlyEvent(:final amount) ||
  EverydaySpending(:final amount) => amount,
  Cushion(:final contribution) => contribution,
  Goal(:final contribution) => contribution,
  _ => null,
};

/// The item that [change] is about. Null for an extra expense, and while this
/// device does not have it.
PlanItem? itemOf(ScenariosData plan, ScenarioChange change) => switch (change) {
  IncomeChange() => planItemOf<ExpectedIncome>(plan.items, plan.today),
  ContributionChange(:final target) => potOf(plan, target),
  PlanAmountChange(:final itemId) =>
    plan.items.where((item) => item.id == itemId).firstOrNull,
  ExtraExpense() => null,
};

PlanItem? potOf(ScenariosData plan, SavingsTarget target) =>
    target.itemId == null
    ? planItemOf<Cushion>(plan.items, plan.today)
    : plan.items.where((item) => item.id == target.itemId).firstOrNull;

/// `Rent, from Jun 15`.
String changeTitle(
  BuildContext context,
  ScenariosData plan,
  ScenarioChange change,
) {
  final texts = AppLocalizations.of(context);
  final name = _nameOf(texts, plan, change);
  final day = dayText(context, change.from, today: plan.today);

  return _isOnce(change) ? '$name, $day' : texts.scenarioFrom(name, day);
}

/// `Rent: 950.00, from Jun 15`, the first two of the [scenario].
String changeLines(
  BuildContext context,
  ScenariosData plan,
  Scenario scenario,
) {
  const shown = 2;
  final texts = AppLocalizations.of(context);
  final changes = scenario.changes;

  return [
    for (final change in changes.take(shown))
      (_isOnce(change) ? texts.scenarioLineOnce : texts.scenarioLine)(
        _nameOf(texts, plan, change),
        switch (_valuesOf(texts, plan, change)) {
          [final only] => moneyText(context, only.became),
          final values => [
            for (final (:label, was: _, :became) in values)
              '$label ${moneyText(context, became)}',
          ].join(', '),
        },
        dayText(context, change.from, today: plan.today),
      ),
    if (changes.length > shown) texts.scenarioLinesMore(changes.length - shown),
  ].join('\n');
}

bool _isOnce(ScenarioChange change) =>
    change is ExtraExpense && change.repeat == ExpenseRepeat.once;

String _nameOf(
  AppLocalizations texts,
  ScenariosData plan,
  ScenarioChange change,
) => switch (change) {
  IncomeChange() => texts.incomeExpected,
  ExtraExpense(:final name) => name,
  ContributionChange(:final target) => targetName(texts, plan.items, target),
  PlanAmountChange(:final itemId) => potName(texts, plan.items, itemId),
};

/// With usual and with cautious income, when these differ.
List<_Value> _valuesOf(
  AppLocalizations texts,
  ScenariosData plan,
  ScenarioChange change,
) {
  final was = contentOn(itemOf(plan, change), change.from);

  switch (change) {
    case IncomeChange(:final usual, :final cautious):
      final income = was is ExpectedIncome ? was : null;
      final wasUsual = income?.usual.amount();
      final wasCautious = income?.cautious.amount();

      return usual.amount() == cautious.amount() && wasUsual == wasCautious
          ? [(label: null, was: wasUsual, became: usual.amount())]
          : [
              (label: texts.roadUsual, was: wasUsual, became: usual.amount()),
              (
                label: texts.roadCautious,
                was: wasCautious,
                became: cautious.amount(),
              ),
            ];
    case ExtraExpense(:final amount):
      return [(label: null, was: null, became: amount)];
    case ContributionChange(:final amount) || PlanAmountChange(:final amount):
      return [(label: null, was: amountOf(was), became: amount)];
  }
}

/// What a change of a scenario is about, and was → becomes.
class ChangeContent extends StatelessWidget {
  const ChangeContent({
    required this.plan,
    required this.change,
    this.isIgnored = false,
    super.key,
  });

  final ScenariosData plan;
  final ScenarioChange change;

  /// It is not applicable.
  final bool isIgnored;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final bold = textTheme.bodyLarge!.copyWith(fontWeight: FontWeight.w700);
    final item = itemOf(plan, change);
    final isGone = item != null && item.contentFrom(change.from).isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        WholeWords(
          changeTitle(context, plan, change),
          style: textTheme.bodyLarge!,
        ),
        for (final (:label, :was, :became) in _valuesOf(texts, plan, change))
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.inline,
            children: [
              if (label != null) Text(label, style: muted),
              if (was == null || was == became)
                Text(moneyText(context, became), style: bold)
              else
                BecameText(
                  was: moneyText(context, was),
                  became: moneyText(context, became),
                  style: bold,
                ),
            ],
          ),
        if (isIgnored && isGone) Text(texts.scenarioItemGone, style: muted),
        if (isIgnored)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Pill(label: texts.scenarioNotApplicable, tone: Tone.warn),
            ),
          ),
      ],
    );
  }
}
