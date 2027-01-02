import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/scenario.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../control.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../leave_form_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'apply_scenario_screen.dart';
import 'change_content.dart';
import 'change_form.dart';
import 'change_kind_screen.dart';
import 'delete_scenario_screen.dart';
import 'scenario_notes.dart';
import 'scenarios_builder.dart';

/// What a new scenario begins with.
typedef ScenarioDraft = ({String name, List<ScenarioChange> changes});

/// A new scenario, or another content of the [scenario]. Closes with its id when
/// it is to be shown in the feed.
class ScenarioFormScreen extends StatefulWidget {
  const ScenarioFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.scenario,
    this.draft = (name: '', changes: const []),
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Null for a new one.
  final Scenario? scenario;

  /// Of a new one.
  final ScenarioDraft draft;

  @override
  State<ScenarioFormScreen> createState() => _ScenarioFormScreenState();
}

class _ScenarioFormScreenState extends State<ScenarioFormScreen> {
  late final _name = TextEditingController(
    text: widget.scenario?.name ?? widget.draft.name,
  );
  late var _changes = widget.scenario?.changes ?? widget.draft.changes;

  /// Of [ApplyScenarioScreen]: it is still there after a change of the scenario.
  final _reason = TextEditingController();

  /// What is not lost when the form is left.
  late var _base = _draft;

  /// Of what was sent last.
  String? _savedId;

  /// [ApplyScenarioScreen] has led to a change to correct: the form stays open
  /// when it is saved.
  var _isApplying = false;

  /// How many times it was saved here: each time the form begins anew.
  var _saves = 0;

  String get _draft => jsonEncode([_name.text.trim(), textOf(_changes)]);

  @override
  void dispose() {
    _name.dispose();
    _reason.dispose();
    super.dispose();
  }

  ChangeContext _contextOf(ScenariosData plan) {
    final name = _name.text.trim();

    return (
      plan: plan,
      currency: widget.currency,
      scenario: name.isEmpty ? null : name,
    );
  }

  Future<void> _handleAdd(ScenariosData plan) async {
    final result = await pushChange(
      context,
      ChangeKindScreen(of: _contextOf(plan)),
    );

    if (result?.change case final change? when mounted) {
      setState(() => _changes = [..._changes, change]);
    }
  }

  Future<void> _handleChange(ScenariosData plan, int index) async {
    final result = await openChange(context, _contextOf(plan), _changes[index]);

    if (result != null && mounted) {
      setState(
        () => _changes = [
          ..._changes.take(index),
          ?result.change,
          ..._changes.skip(index + 1),
        ],
      );
    }
  }

  /// Opens a screen that closes with true when this one has nothing to do any
  /// more.
  Future<void> _handleOpen(Widget screen) async {
    final navigator = Navigator.of(context);
    final isDone = await navigator.push(
      MaterialPageRoute<bool>(builder: (_) => screen),
    );

    if (isDone == true && mounted) navigator.pop();
  }

  void _handleApply(ScenariosData plan, Scenario scenario) {
    _isApplying = false;
    _handleOpen(
      ApplyScenarioScreen(
        data: widget.data,
        timeZone: widget.timeZone,
        plan: plan,
        scenario: scenario,
        reason: _reason,
        onOpen: _handleClosed,
      ),
    );
  }

  /// A change cannot be applied. Another device may have changed the scenario
  /// since this form was opened.
  void _handleClosed(
    ScenariosData plan,
    Scenario scenario,
    ScenarioChange change,
  ) {
    setState(() {
      _name.text = scenario.name;
      _changes = scenario.changes;
      _base = _draft;
      _isApplying = true;
    });
    _handleChange(plan, _changes.indexOf(change));
  }

  void _handleSaved() {
    setState(() {
      _base = _draft;
      _saves++;
      _isApplying = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).scenarioSaved)),
    );
  }

  Future<void> _send(Command command) async {
    final result = await widget.data.submit(command);

    if (result?.result case {'scenarioId': final String id}) _savedId = id;
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return ScenariosBuilder(
      data: widget.data,
      timeZone: widget.timeZone,
      builder: (context, plan) => plan == null
          ? ScreenLayout(
              header: BackHeader(title: texts.scenario),
              children: [AppCard(child: Text(texts.devicesLoading))],
            )
          : _buildForm(context, plan),
    );
  }

  Widget _buildForm(BuildContext context, ScenariosData plan) {
    final texts = AppLocalizations.of(context);
    final data = widget.data;
    final id = widget.scenario?.id;
    final saved = id == null ? null : plan.scenario(id);
    final layer = id == null ? null : plan.layerOf(id);
    final isShown = saved?.isEnabled ?? false;
    final isOff = !plan.isOn;
    final name = _name.text.trim();
    final isNameLong = name.length > maxNameLength;
    final isFull = _changes.length >= maxScenarioChanges;
    final isSame =
        saved != null &&
        saved.name == name &&
        textOf(saved.changes) == textOf(_changes);
    final missing = name.isEmpty
        ? texts.accountNameMissing
        : isNameLong
        ? texts.accountNameRefused
        : _changes.isEmpty
        ? texts.scenarioChangesMissing
        : isShown && isSame
        ? texts.planUnchanged
        : null;
    // The server says it about what is saved.
    final ignored = {
      if (saved != null)
        for (final index in layer?.notApplicable ?? const <int>[])
          if (saved.changes.elementAtOrNull(index) case final change?)
            textOf([change]),
    };
    final ignoredCount = _changes
        .where((change) => ignored.contains(textOf([change])))
        .length;
    Command command(CommandId commandId) =>
        SaveScenario(commandId, scenarioId: id, name: name, changes: _changes);

    return CommandForm(
      key: ValueKey(_saves),
      data: data,
      command: isOff || missing != null ? null : command,
      missing: isOff ? texts.moduleOff(texts.scenarios) : missing,
      moduleOff: isOff ? [ScenariosOffBlock(data: data)] : null,
      send: _send,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: id == null ? texts.scenarioNew : texts.scenario,
      ),
      label: isShown ? texts.save : texts.scenarioSaveShow,
      runningLabel: texts.saving,
      unconfirmedText: id == null ? texts.planUnconfirmed : null,
      unconfirmedLeave: id == null
          ? (_) => LeaveFormScreen(
              warning: texts.scenarioLeaveWarning,
              text: texts.accountLeaveWarningText,
            )
          : null,
      leave: _draft == _base
          ? null
          : (_) => LeaveFormScreen(
              warning: texts.scenarioChangesLost,
              text: id == null
                  ? texts.scenarioNotAdded
                  : texts.scenarioChangesLostText,
            ),
      finalRefusal: (error) => switch (error) {
        DomainError(code: DomainErrorCode.notFound) => const ScenarioGone(),
        DomainError(params: {'field': 'payload'}) => Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.scenariosFull,
            text: texts.scenariosFullText,
          ),
        ),
        _ => null,
      },
      onDone: isShown
          ? _isApplying
                ? _handleSaved
                : () => closeWith(context, texts.scenarioSaved)
          : () => Navigator.of(context).pop(_savedId),
      onOtherDone: () => closeWith(context, texts.scenarioSaved),
      others: [
        if (!isOff && !isShown && missing == null)
          (label: texts.save, command: command, isFilled: true),
      ],
      secondary: isOff
          ? null
          : ({required mayBeApplied}) => CardGroup(
              children: [
                SecondaryButton(
                  label: texts.scenarioApply,
                  onPressed: mayBeApplied || !isShown || !isSame
                      ? null
                      : () => _handleApply(plan, saved),
                ),
                if (!isSame)
                  ButtonNote(texts.scenarioSaveFirst)
                else if (!isShown)
                  ButtonNote(texts.scenarioTurnOnFirst),
                if (saved != null)
                  TextButton(
                    onPressed: mayBeApplied
                        ? null
                        : () => _handleOpen(
                            DeleteScenarioScreen(data: data, scenario: saved),
                          ),
                    style: controlStyle(
                      Theme.of(context).colorScheme,
                      content: Theme.of(context).colorScheme.error,
                    ),
                    child: Text(texts.scenarioDelete),
                  ),
              ],
            ),
      builder: (_, _) => [
        AppCard(
          child: LabeledField(
            label: texts.accountName,
            controller: _name,
            error: isNameLong ? texts.accountNameRefused : null,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() {}),
          ),
        ),
        CardGroup(
          children: [
            _ChangesCard(
              plan: plan,
              changes: _changes,
              isIgnored: (change) => ignored.contains(textOf([change])),
              onOpen: (index) => _handleChange(plan, index),
              onAdd: isFull ? null : () => _handleAdd(plan),
            ),
            if (ignoredCount > 0) IgnoredNote(count: ignoredCount),
          ],
        ),
      ],
    );
  }
}

class _ChangesCard extends StatelessWidget {
  const _ChangesCard({
    required this.plan,
    required this.changes,
    required this.isIgnored,
    required this.onOpen,
    required this.onAdd,
  });

  final ScenariosData plan;
  final List<ScenarioChange> changes;
  final bool Function(ScenarioChange change) isIgnored;

  /// By the index.
  final ValueChanged<int> onOpen;

  /// Null: there cannot be more of them.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    const row = EdgeInsets.symmetric(horizontal: AppCard.rowPadding);

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpace.inline,
        children: [
          Padding(
            padding: row,
            child: Semantics(
              header: true,
              child: Text(texts.scenarioChanges, style: textTheme.titleMedium),
            ),
          ),
          for (final (index, change) in changes.indexed)
            Control(
              onTap: () => onOpen(index),
              padding: row + const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                spacing: AppSpace.inline,
                children: [
                  Expanded(
                    child: ChangeContent(
                      plan: plan,
                      change: change,
                      isIgnored: isIgnored(change),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 24),
                ],
              ),
            ),
          if (onAdd == null)
            Padding(
              padding: row,
              child: Text(
                texts.scenarioChangesFull(maxScenarioChanges),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            TextButton(onPressed: onAdd, child: Text(texts.scenarioAdd)),
        ],
      ),
    );
  }
}
