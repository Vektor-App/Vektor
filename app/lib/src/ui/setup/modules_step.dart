import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../module_switch.dart';

/// Which optional parts of the app are needed. Each is off by default (UC-2,
/// UC-24).
class ModulesStep extends StatefulWidget {
  const ModulesStep({
    required this.data,
    required this.modules,
    required this.header,
    required this.nextStep,
    required this.onDone,
    required this.above,
    super.key,
  });

  final UserData data;

  /// Those that are on.
  final Set<Module> modules;
  final Widget Function(bool isRunning) header;

  /// The step to go on with if it is not saved yet.
  final SetupStep? nextStep;
  final VoidCallback onDone;
  final Widget? above;

  @override
  State<ModulesStep> createState() => _ModulesStepState();
}

class _ModulesStepState extends State<ModulesStep> {
  late final _modules = {...widget.modules};

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return CommandForm(
      data: widget.data,
      command: (id) => UpdateSettings(
        id,
        // A copy: it can be sent again later.
        modules: {..._modules},
        setupStep: widget.nextStep,
      ),
      header: widget.header,
      label: texts.continueAction,
      runningLabel: texts.saving,
      onDone: widget.onDone,
      builder: (_, _) => [
        ?widget.above,
        AppCard(
          hasRows: true,
          child: ModuleSwitch(
            title: texts.debts,
            text: texts.modulesDebtsText,
            value: _modules.contains(Module.debts),
            onChanged: (isOn) => setState(
              () => isOn
                  ? _modules.add(Module.debts)
                  : _modules.remove(Module.debts),
            ),
          ),
        ),
      ],
    );
  }
}
