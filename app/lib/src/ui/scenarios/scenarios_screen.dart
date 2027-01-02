import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../feed/feed_notes.dart';
import '../module_switch.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../single_action.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'change_content.dart';
import 'scenario_form_screen.dart';
import 'layer_shortfall.dart';
import 'scenarios_builder.dart';

/// The what-if scenarios. A tap shows the forecast under one of them in the
/// feed, or hides it (UC-19).
class ScenariosScreen extends StatefulWidget {
  const ScenariosScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.onFeed,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Opens the feed under this screen.
  final VoidCallback onFeed;

  @override
  State<ScenariosScreen> createState() => _ScenariosScreenState();
}

class _ScenariosScreenState extends State<ScenariosScreen> with SingleAction {
  /// What the last tap was for.
  ({String id, bool isOn})? _wanted;

  void _handleToggle(String id, {required bool isOn, bool opensFeed = false}) {
    final data = widget.data;
    final command = ToggleScenario(
      data.newCommandId(),
      scenarioId: id,
      enabled: isOn,
    );

    _wanted = (id: id, isOn: isOn);
    start(() async {
      await data.submit(command);

      if (opensFeed && mounted && ModalRoute.isCurrentOf(context) == true) {
        _handleFeed();
      }
    });
  }

  void _handleFeed() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.onFeed();
  }

  Future<void> _handleForm({
    Scenario? scenario,
    ScenarioDraft draft = (name: '', changes: const []),
  }) async {
    final toShow = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ScenarioFormScreen(
          data: widget.data,
          currency: widget.currency,
          timeZone: widget.timeZone,
          scenario: scenario,
          draft: draft,
        ),
      ),
    );

    if (toShow != null && mounted) {
      _handleToggle(toShow, isOn: true, opensFeed: true);
    }
  }

  @override
  Widget build(BuildContext context) => ScenariosBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, plan) {
      final texts = AppLocalizations.of(context);
      final header = BackHeader(
        title: texts.scenarios,
        subtitle: texts.scenariosText,
      );

      if (plan == null || !widget.data.isLoaded && plan.scenarios.isEmpty) {
        return ScreenLayout(
          header: header,
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      if (!plan.isOn) {
        return ScreenLayout(
          header: header,
          children: [ScenariosOffBlock(data: widget.data)],
        );
      }

      return buildAction(({
        required isRunning,
        required isEdited,
        required error,
      }) {
        final wanted = _wanted;
        final isDone =
            wanted != null &&
            plan.scenario(wanted.id)?.isEnabled == wanted.isOn;

        return _build(
          context,
          plan,
          header: header,
          isRunning: isRunning,
          error: isDone ? null : error,
        );
      });
    },
  );

  Widget _build(
    BuildContext context,
    ScenariosData plan, {
    required Widget header,
    required bool isRunning,
    required DomainError? error,
  }) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final scenarios = plan.scenarios;

    return ScreenLayout(
      header: header,
      notice: error == null ? null : RefusalBlock(code: error.code),
      actions: [
        if (isRunning)
          Semantics(liveRegion: true, child: ButtonNote(texts.saving)),
        if (scenarios.isEmpty)
          SecondaryButton(label: texts.scenarioNew, onPressed: _handleForm)
        else
          MainButton(
            label: texts.scenarioNew,
            onPressed: isRunning ? null : _handleForm,
          ),
      ],
      children: [
        if (plan.shown.offlineSince != null) OfflineMark(shown: plan.shown),
        if (scenarios.isEmpty) _example(context, plan),
        for (final scenario in scenarios)
          CardGroup(
            key: ValueKey(scenario.id),
            children: [
              AppCard(
                hasRows: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpace.inline,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppCard.rowPadding,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          WholeWords(
                            scenario.name,
                            style: textTheme.titleMedium!,
                          ),
                          Text(
                            changeLines(context, plan, scenario),
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ModuleSwitch(
                      title: texts.scenarioShown,
                      semanticsLabel: texts.scenarioShownOf(scenario.name),
                      value: scenario.isEnabled,
                      onChanged: isRunning
                          ? null
                          : (isOn) => _handleToggle(scenario.id, isOn: isOn),
                    ),
                    Wrap(
                      children: [
                        TextButton(
                          onPressed: () => _handleForm(scenario: scenario),
                          child: Text(
                            texts.transferOpen,
                            semanticsLabel: texts.savingsUsedOpen(
                              scenario.name,
                            ),
                          ),
                        ),
                        if (scenario.isEnabled)
                          TextButton(
                            onPressed: _handleFeed,
                            child: Text(texts.scenarioShowFeed),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (plan.layerOf(scenario.id) case final layer?)
                ?layerShortfall(
                  context,
                  layer,
                  payouts: plan.shown.feed!.payouts,
                  today: plan.today,
                ),
            ],
          ),
      ],
    );
  }

  /// A quarter less income than in the plan, from the next payout on.
  Widget _example(BuildContext context, ScenariosData plan) {
    final texts = AppLocalizations.of(context);
    final ScenariosData(:from, :today) = plan;
    final income = contentOn(
      planItemOf<ExpectedIncome>(plan.items, today),
      from,
    );

    if (income is! ExpectedIncome || income.usual.amount().minor == 0) {
      return EmptyState(
        title: texts.scenarioEmpty,
        text: texts.scenarioEmptyText,
      );
    }

    Money less(IncomeValue value) {
      final Money(:minor, :currency) = value.amount();

      return Money(minor * 3 ~/ 4, currency);
    }

    final example = texts.scenarioEmptyExample(
      moneyText(context, less(income.usual)),
      moneyText(context, income.usual.amount()),
      dayText(context, from, today: today),
    );

    return EmptyState(
      title: texts.scenarioEmpty,
      text: '$example ${texts.scenarioEmptyText}',
      action: (
        label: texts.scenarioTry,
        onPressed: () => _handleForm(
          draft: (
            name: texts.scenarioExample,
            changes: [
              IncomeChange(
                from,
                usual: IncomeAmount(less(income.usual)),
                cautious: IncomeAmount(less(income.cautious)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
