import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../module_switch.dart';
import '../refusal_block.dart';
import '../single_action.dart';
import '../theme.dart';
import 'currency_screen.dart';

/// The optional parts of the app. A tap turns one on or off at once (UC-24).
class ModulesCard extends StatefulWidget {
  const ModulesCard({required this.data, required this.settings, super.key});

  final UserData data;

  final Settings settings;

  @override
  State<ModulesCard> createState() => _ModulesCardState();
}

class _ModulesCardState extends State<ModulesCard> with SingleAction {
  /// What the last tap was for.
  ({Module module, bool isOn})? _wanted;

  void _handleChanged(Module module, {required bool isOn}) {
    final data = widget.data;
    final wanted = (module: module, isOn: isOn);
    // Only this one: another device can have changed the others.
    final command = UpdateSettings(data.newCommandId(), module: wanted);

    _wanted = wanted;
    start(() => data.submit(command));
  }

  void _handleSecondCurrency(bool isOn) {
    final ModulesCard(:data, :settings) = widget;

    // The module is nothing without the currency.
    if (isOn && settings.secondCurrency == null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              CurrencyScreen(data: data, settings: settings, isSecond: true),
        ),
      );
    } else {
      _handleChanged(Module.secondCurrency, isOn: isOn);
    }
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:textTheme, :colorScheme) = Theme.of(context);
    final settings = widget.settings;
    final isDone = switch (_wanted) {
      null => false,
      (:final module, :final isOn) => settings.modules.contains(module) == isOn,
    };

    return buildAction(
      ({required isRunning, required isEdited, required error}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          if (error != null && !isDone) RefusalBlock(code: error.code),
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
                  child: Row(
                    spacing: AppSpace.betweenCards,
                    children: [
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            texts.modules,
                            style: textTheme.titleMedium,
                          ),
                        ),
                      ),
                      if (isRunning)
                        Semantics(
                          liveRegion: true,
                          child: Text(texts.saving, style: textTheme.bodySmall),
                        ),
                    ],
                  ),
                ),
                ModuleSwitch(
                  title: texts.debts,
                  text: texts.modulesDebtsText,
                  value: settings.hasDebts,
                  onChanged: isRunning
                      ? null
                      : (isOn) => _handleChanged(Module.debts, isOn: isOn),
                ),
                ModuleSwitch(
                  title: texts.secondCurrency,
                  text: texts.modulesSecondCurrencyText,
                  value: settings.hasSecondCurrency,
                  onChanged: isRunning ? null : _handleSecondCurrency,
                ),
                ModuleSwitch(
                  title: texts.sharedExpenses,
                  text: texts.modulesSharedText,
                  value: settings.hasSharedExpenses,
                  onChanged: isRunning
                      ? null
                      : (isOn) =>
                            _handleChanged(Module.sharedExpenses, isOn: isOn),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppCard.rowPadding,
                  ),
                  child: Text(
                    texts.modulesOffText,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
