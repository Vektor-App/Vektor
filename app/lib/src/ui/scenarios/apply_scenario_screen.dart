import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'change_content.dart';
import 'scenario_notes.dart';
import 'scenarios_builder.dart';

/// Asks for the reason before the changes of a scenario go into the plan
/// (UC-19, UC-10). Closes with true when they have.
class ApplyScenarioScreen extends StatefulWidget {
  const ApplyScenarioScreen({
    required this.data,
    required this.timeZone,
    required this.plan,
    required this.scenario,
    required this.reason,
    required this.onOpen,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// As it was when this screen was opened, and so the [scenario], which is on.
  final ScenariosData plan;
  final Scenario scenario;

  /// Kept by the form of the scenario.
  final TextEditingController reason;

  /// Opens the change that begins in a closed period.
  final void Function(
    ScenariosData plan,
    Scenario scenario,
    ScenarioChange change,
  )
  onOpen;

  @override
  State<ApplyScenarioScreen> createState() => _ApplyScenarioScreenState();
}

class _ApplyScenarioScreenState extends State<ApplyScenarioScreen> {
  /// What the user has looked at: nothing else is applied.
  late var _seen = _applicable(widget.plan, widget.scenario);

  /// What the server has refused because of a closed period.
  List<ScenarioChange>? _refused;

  /// The command runs or its answer was lost: it may have turned the scenario
  /// off.
  var _isSent = false;

  static List<ScenarioChange> _applicable(
    ScenariosData plan,
    Scenario scenario,
  ) {
    final ignored = plan.layerOf(scenario.id)?.notApplicable ?? const <int>[];

    return [
      for (final (index, change) in scenario.changes.indexed)
        if (!ignored.contains(index)) change,
    ];
  }

  Future<void> _send(Command command) async {
    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      if (error.code == DomainErrorCode.closedPeriodsNotRewritten && mounted) {
        setState(() => _refused = _seen);
      }

      rethrow;
    }
  }

  void _handleOpen(
    ScenariosData plan,
    Scenario scenario,
    ScenarioChange change,
  ) {
    Navigator.of(context).pop();
    widget.onOpen(plan, scenario, change);
  }

  @override
  Widget build(BuildContext context) => ScenariosBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, plan) => _build(context, plan ?? widget.plan),
  );

  Widget _build(BuildContext context, ScenariosData plan) {
    final texts = AppLocalizations.of(context);
    final data = widget.data;
    final current = plan.scenario(widget.scenario.id);
    final scenario = current ?? widget.scenario;
    final isShown = current?.isEnabled ?? false;
    // While it is off, nobody says what is not applicable.
    final changes = isShown ? _applicable(plan, scenario) : _seen;
    final ignoredCount = isShown ? scenario.changes.length - changes.length : 0;
    final isReady = isShown || _isSent;
    final isSeen = textOf(changes) == textOf(_seen);
    final closed = _closedOf(plan, changes);
    final reason = widget.reason.text.trim();
    final missing = !isReady
        ? current == null
              ? texts.scenarioGone
              : texts.scenarioTurnOnFirst
        : changes.isEmpty
        ? texts.scenarioApplyNothing
        : closed != null
        ? texts.scenarioClosedFirst
        : !isSeen
        ? texts.scenarioCheckFirst
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;
    final off = Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.scenarioIsOff,
        text: texts.scenarioIsOffText,
      ),
    );

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => ApplyScenario(id, scenarioId: scenario.id, reason: reason),
      missing: plan.isOn ? missing : texts.moduleOff(texts.scenarios),
      moduleOff: plan.isOn ? null : [ScenariosOffBlock(data: data)],
      send: _send,
      onSubmit: () => setState(() => _isSent = true),
      onFailed: ({required isUnconfirmed}) {
        if (mounted) setState(() => _isSent = isUnconfirmed);
      },
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: texts.scenarioApplyTitle,
        subtitle: scenario.name,
      ),
      label: texts.scenarioApply,
      runningLabel: texts.scenarioApplying,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      finalRefusal: (error) => switch (error) {
        DomainError(code: DomainErrorCode.notFound) => const ScenarioGone(),
        DomainError(params: {'field': 'payload.id'}) => off,
        _ => null,
      },
      onDone: () => closeWith(context, texts.scenarioApplied, true),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.scenarioKeep),
      ),
      builder: (errorOf, _) => [
        if (!isReady)
          current == null ? const ScenarioGone() : off
        else
          CardGroup(
            children: [
              if (closed != null)
                WarningBlock(
                  tone: Tone.bad,
                  title: texts.planClosed,
                  text: texts.scenarioClosed(
                    changeTitle(context, plan, closed),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => _handleOpen(plan, scenario, closed),
                      child: Text(texts.scenarioOpenChange),
                    ),
                  ],
                )
              else if (!isSeen)
                WarningBlock(
                  tone: Tone.warn,
                  title: texts.scenarioChanged,
                  actions: [
                    TextButton(
                      onPressed: () => setState(() => _seen = changes),
                      child: Text(texts.scenarioChecked),
                    ),
                  ],
                ),
              if (changes.isNotEmpty)
                _PlanChanges(plan: plan, changes: changes),
              if (ignoredCount > 0) IgnoredNote(count: ignoredCount),
            ],
          ),
        AppCard(
          child: CardFields(
            children: [
              ReasonField(
                controller: widget.reason,
                error: errorOf('reason'),
                onChanged: () => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// The one that begins in a closed period. The server does not say which one
  /// it was: the earliest is always one of them.
  ScenarioChange? _closedOf(ScenariosData plan, List<ScenarioChange> changes) {
    if (changes.isEmpty) return null;

    final earliest = changes.reduce(
      (one, other) => other.from.compareTo(one.from) < 0 ? other : one,
    );
    final isClosed = switch (plan.firstDay) {
      null => false,
      final firstDay => earliest.from.compareTo(firstDay) < 0,
    };
    final isRefused = switch (_refused) {
      null => false,
      final refused => textOf(refused) == textOf(changes),
    };

    return isClosed || isRefused ? earliest : null;
  }
}

class _PlanChanges extends StatelessWidget {
  const _PlanChanges({required this.plan, required this.changes});

  final ScenariosData plan;
  final List<ScenarioChange> changes;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        Semantics(
          header: true,
          child: Text(
            AppLocalizations.of(context).scenarioApplyText,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final change in changes) ChangeContent(plan: plan, change: change),
      ],
    ),
  );
}
