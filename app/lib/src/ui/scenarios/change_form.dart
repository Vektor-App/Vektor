import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../plan/date_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'contribution_change_screen.dart';
import 'expense_change_screen.dart';
import 'income_change_screen.dart';
import 'item_change_screen.dart';
import 'scenarios_builder.dart';

/// What the form of a change closes with. A null [change]: it is deleted.
typedef ChangeResult = ({ScenarioChange? change});

/// What the form of a change needs, whatever it is about.
typedef ChangeContext = ({
  ScenariosData plan,

  /// The primary one.
  Currency currency,

  /// The name of the scenario. Null while it has none.
  String? scenario,
});

/// Opens the form of the [change].
Future<ChangeResult?> openChange(
  BuildContext context,
  ChangeContext of,
  ScenarioChange change,
) => pushChange(context, switch (change) {
  IncomeChange() => IncomeChangeScreen(of: of, change: change),
  ExtraExpense() => ExpenseChangeScreen(of: of, change: change),
  ContributionChange() => ContributionChangeScreen(of: of, change: change),
  PlanAmountChange() => ItemChangeScreen(of: of, change: change),
});

Future<ChangeResult?> pushChange(BuildContext context, Widget form) =>
    Navigator.of(context)
        .push(MaterialPageRoute<ChangeResult>(builder: (_) => form));

/// The form of one change. Nothing is sent: the scenario is saved as a whole.
class ChangeForm extends StatelessWidget {
  const ChangeForm({
    required this.title,
    required this.scenario,
    required this.isNew,
    required this.missing,
    required this.change,
    required this.children,
    super.key,
  });

  final String title;
  final String? scenario;
  final bool isNew;

  /// What to fill in before there is a [change].
  final String? missing;
  final ScenarioChange? change;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    void close(ScenarioChange? change) =>
        Navigator.of(context).pop<ChangeResult>((change: change));

    final note = missing == null ? null : ButtonNote(missing!);
    final button = MainButton(
      label: isNew ? texts.scenarioAddIt : texts.planChangeSave,
      onPressed: missing == null ? () => close(change) : null,
    );

    return ScreenLayout(
      header: BackHeader(title: title, subtitle: scenario),
      isForm: true,
      keyboardAction: button,
      keyboardNote: note,
      actions: [
        ?note,
        button,
        if (!isNew)
          TextButton(
            onPressed: () => close(null),
            style: controlStyle(
              Theme.of(context).colorScheme,
              content: Theme.of(context).colorScheme.error,
            ),
            child: Text(texts.scenarioDeleteChange),
          ),
      ],
      children: children,
    );
  }
}

/// The day that a change begins on. Closed periods are not rewritten.
class ChangeFromField extends StatelessWidget {
  const ChangeFromField({
    required this.plan,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final ScenariosData plan;
  final LocalDate value;
  final ValueChanged<LocalDate> onChanged;

  @override
  Widget build(BuildContext context) => DateField(
    label: AppLocalizations.of(context).planFrom,
    value: value,
    today: plan.today,
    first: plan.firstDay,
    onChanged: onChanged,
  );
}
