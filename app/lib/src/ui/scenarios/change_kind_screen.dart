import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../screen_layout.dart';
import 'change_form.dart';
import 'contribution_change_screen.dart';
import 'expense_change_screen.dart';
import 'income_change_screen.dart';
import 'item_change_screen.dart';

enum _Kind { income, expense, contribution, item }

/// Asks what a new change is about, and closes with it.
class ChangeKindScreen extends StatefulWidget {
  const ChangeKindScreen({required this.of, super.key});

  final ChangeContext of;

  @override
  State<ChangeKindScreen> createState() => _ChangeKindScreenState();
}

class _ChangeKindScreenState extends State<ChangeKindScreen> {
  var _kind = _Kind.income;

  Future<void> _handleContinue() async {
    final of = widget.of;
    final result = await pushChange(context, switch (_kind) {
      _Kind.income => IncomeChangeScreen(of: of),
      _Kind.expense => ExpenseChangeScreen(of: of),
      _Kind.contribution => ContributionChangeScreen(of: of),
      _Kind.item => ItemChangeScreen(of: of),
    });

    if (result != null && mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScreenLayout(
      header: BackHeader(
        title: texts.scenarioKind,
        subtitle: widget.of.scenario,
      ),
      actions: [
        MainButton(label: texts.continueAction, onPressed: _handleContinue),
      ],
      children: [
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (kind, label, note) in [
                (_Kind.income, texts.incomeExpected, texts.scenarioIncomeText),
                (
                  _Kind.expense,
                  texts.scenarioExpense,
                  texts.scenarioExpenseText,
                ),
                (
                  _Kind.contribution,
                  texts.scenarioContribution,
                  texts.scenarioContributionText,
                ),
                (_Kind.item, texts.scenarioItem, texts.scenarioItemText),
              ])
                ChoiceOption(
                  label: label,
                  note: note,
                  isSelected: kind == _kind,
                  onTap: () => setState(() => _kind = kind),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
