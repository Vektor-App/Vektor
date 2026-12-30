import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../module_switch.dart';
import '../refusal_block.dart';
import '../single_action.dart';
import '../theme.dart';

/// The optional parts of the app. A tap turns one on at once (UC-24).
class ModulesCard extends StatefulWidget {
  const ModulesCard({required this.data, required this.modules, super.key});

  final UserData data;

  /// Those that are on.
  final Set<Module> modules;

  @override
  State<ModulesCard> createState() => _ModulesCardState();
}

class _ModulesCardState extends State<ModulesCard> with SingleAction {
  void _handleTurnOn(Module module) {
    final ModulesCard(:data, :modules) = widget;
    final command = UpdateSettings(
      data.newCommandId(),
      modules: {...modules, module},
    );

    start(() => data.submit(command));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:textTheme, :colorScheme) = Theme.of(context);
    final isOn = widget.modules.contains(Module.debts);

    return buildAction(
      ({required isRunning, required isEdited, required error}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          if (error != null && !isOn) RefusalBlock(code: error.code),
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
                  child: Semantics(
                    header: true,
                    child: Text(texts.modules, style: textTheme.titleMedium),
                  ),
                ),
                ModuleSwitch(
                  title: texts.debts,
                  text: texts.modulesDebtsText,
                  value: isOn,
                  onChanged: isOn || isRunning
                      ? null
                      : (_) => _handleTurnOn(Module.debts),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppCard.rowPadding,
                  ),
                  child: Text(
                    texts.modulesStayOn,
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
