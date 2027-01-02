import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../refusal_block.dart';
import '../single_action.dart';
import '../theme.dart';
import '../whole_words.dart';

/// Which scenarios are over the forecast. Each can be turned off here (UC-19).
class LayersLegend extends StatefulWidget {
  const LayersLegend({required this.data, required this.layers, super.key});

  final UserData data;
  final List<ScenarioLayer> layers;

  @override
  State<LayersLegend> createState() => _LayersLegendState();
}

class _LayersLegendState extends State<LayersLegend> with SingleAction {
  /// The id of the last one that was turned off.
  String? _last;

  void _handleTurnOff(String id) {
    final data = widget.data;
    final command = ToggleScenario(
      data.newCommandId(),
      scenarioId: id,
      enabled: false,
    );

    _last = id;
    start(() => data.submit(command));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final color = AppColors.of(context).warn;
    final style = Theme.of(context).textTheme.bodyMedium!
        .copyWith(color: color, fontWeight: FontWeight.w700);
    final layers = widget.layers;

    return buildAction(
      ({required isRunning, required isEdited, required error}) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          for (final (index, ScenarioLayer(:scenarioId, :name))
              in layers.indexed)
            Column(
              key: ValueKey(scenarioId),
              children: [
                if (index > 0) const Divider(height: AppSpace.cardPadding),
                Row(
                  spacing: AppSpace.inline,
                  children: [
                    if (layers.length == 1)
                      SizedBox(
                        width: 24,
                        height: 3,
                        child: ColoredBox(color: color),
                      )
                    else
                      LayerNumber(index + 1),
                    // The button goes under a long name.
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          WholeWords(name, style: style),
                          TextButton(
                            onPressed: isRunning
                                ? null
                                : () => _handleTurnOff(scenarioId),
                            child: Text(
                              texts.scenarioTurnOff,
                              semanticsLabel: texts.scenarioTurnOffOf(name),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          if (error != null && layers.any((layer) => layer.scenarioId == _last))
            RefusalBlock(code: error.code),
        ],
      ),
    );
  }
}

/// Which of several lines it is: the chart has the same number on the line.
class LayerNumber extends StatelessWidget {
  const LayerNumber(this.number, {super.key});

  static const size = 20.0;

  final int number;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: size / 2,
      backgroundColor: AppColors.of(context).warn,
      child: Text(
        '$number',
        style: numberStyle(context),
        textScaler: TextScaler.noScaling,
      ),
    ),
  );

  static TextStyle numberStyle(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return textTheme.labelSmall!.copyWith(
      color: colorScheme.surface,
      fontWeight: FontWeight.w700,
    );
  }
}
