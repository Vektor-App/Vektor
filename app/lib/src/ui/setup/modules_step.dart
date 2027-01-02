import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../module_switch.dart';
import '../settings/currency_field.dart';
import '../theme.dart';

/// Which optional parts of the app are needed. Each is off by default (UC-2,
/// UC-24).
class ModulesStep extends StatefulWidget {
  const ModulesStep({
    required this.data,
    required this.settings,
    required this.header,
    required this.nextStep,
    required this.onDone,
    required this.above,
    super.key,
  });

  final UserData data;

  final Settings settings;
  final Widget Function(bool isRunning) header;

  /// The step to go on with if it is not saved yet.
  final SetupStep? nextStep;
  final VoidCallback onDone;
  final Widget? above;

  @override
  State<ModulesStep> createState() => _ModulesStepState();
}

class _ModulesStepState extends State<ModulesStep> {
  late final _modules = {...widget.settings.modules};
  late final _currency = CurrencyChoice(widget.settings, isSecond: true);

  @override
  void dispose() {
    _currency.dispose();
    super.dispose();
  }

  void _handleChanged(Module module, {required bool isOn}) =>
      setState(() => isOn ? _modules.add(module) : _modules.remove(module));

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final hasSecond = _modules.contains(Module.secondCurrency);
    final missing = hasSecond ? _currency.missing(texts) : null;

    return CommandForm(
      data: widget.data,
      command: missing != null
          ? null
          : (id) => UpdateSettings(
              id,
              // A copy: it can be sent again later.
              modules: {..._modules},
              secondCurrency: hasSecond ? _currency.currency : null,
              thresholds: hasSecond ? _currency.thresholds : null,
              setupStep: widget.nextStep,
            ),
      missing: missing,
      header: widget.header,
      label: texts.continueAction,
      runningLabel: texts.saving,
      onDone: widget.onDone,
      fieldErrors: CurrencyField.errors(texts),
      builder: (errorOf, submit) => [
        ?widget.above,
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              for (final (module, title, text) in [
                (Module.debts, texts.debts, texts.modulesDebtsText),
                (
                  Module.secondCurrency,
                  texts.secondCurrency,
                  texts.modulesSecondCurrencyText,
                ),
                (
                  Module.sharedExpenses,
                  texts.sharedExpenses,
                  texts.modulesSharedText,
                ),
                (Module.scenarios, texts.scenarios, texts.modulesScenariosText),
              ])
                ModuleSwitch(
                  title: title,
                  text: text,
                  value: _modules.contains(module),
                  onChanged: (isOn) => _handleChanged(module, isOn: isOn),
                ),
            ],
          ),
        ),
        if (hasSecond)
          AppCard(
            child: CurrencyField(
              data: widget.data,
              choice: _currency,
              onChanged: () => setState(() {}),
              errorOf: errorOf,
              onSubmitted: submit,
            ),
          ),
      ],
    );
  }
}
