import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/pair.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../module_switch.dart';
import '../pairs/pair_text.dart';
import '../pairs/pairs_screen.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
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

  void _handleAnswer() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PairsScreen(
        data: widget.data,
        currency: widget.settings.primaryCurrency!,
        timeZone: widget.settings.timeZone!,
      ),
    ),
  );

  /// What the shared expenses are for, or who waits for an answer there.
  String _sharedText(AppLocalizations texts, List<Pair> pairs) {
    final received = pairs.where((pair) => pair.isReceived);
    if (received.isEmpty) return texts.modulesSharedText;

    final who = received.length == 1
        ? texts.pairsInvitesYou(
            breakableLogin(partnerText(texts, received.first)),
          )
        : texts.pairsWaiting(received.length);

    return widget.settings.hasSharedExpenses
        ? who
        : '$who. ${texts.pairsTurnOn}';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.pairs,
    builder: (context, pairs) => _build(context, pairs.data ?? const []),
  );

  Widget _build(BuildContext context, List<Pair> pairs) {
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
                  text: _sharedText(texts, pairs),
                  value: settings.hasSharedExpenses,
                  onChanged: isRunning
                      ? null
                      : (isOn) =>
                            _handleChanged(Module.sharedExpenses, isOn: isOn),
                ),
                if (settings.hasSharedExpenses &&
                    pairs.any((pair) => pair.isReceived))
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppCard.rowPadding,
                    ),
                    child: SecondaryButton(
                      label: texts.pairsAnswer,
                      onPressed: _handleAnswer,
                    ),
                  ),
                ModuleSwitch(
                  title: texts.scenarios,
                  text: texts.modulesScenariosText,
                  value: settings.hasScenarios,
                  onChanged: isRunning
                      ? null
                      : (isOn) => _handleChanged(Module.scenarios, isOn: isOn),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppCard.rowPadding,
                  ),
                  child: Text(
                    [
                      texts.modulesOffText,
                      if (pairs.any((pair) => pair.status == PairStatus.active))
                        texts.modulesOffShared,
                    ].join(' '),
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
