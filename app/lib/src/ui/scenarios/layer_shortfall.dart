import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../payout/payout_text.dart';
import '../tone.dart';
import '../warning_block.dart';

/// Where the money runs short under a scenario, if it does: with usual income,
/// else with cautious one. Or that its sums are out of range.
Widget? layerShortfall(
  BuildContext context,
  ScenarioLayer layer, {
  required List<PayoutView> payouts,
  required LocalDate today,
}) {
  final texts = AppLocalizations.of(context);
  final ScenarioLayer(:name) = layer;

  if (layer.payouts.isEmpty) {
    return payouts.isEmpty
        ? null
        : WarningBlock(tone: Tone.warn, title: texts.scenarioTooLarge(name));
  }

  for (final (amountIn, text) in [
    ((Corridor corridor) => corridor.usual, texts.scenarioShortUsual),
    ((Corridor corridor) => corridor.cautious, texts.scenarioShortCautious),
  ]) {
    for (final LayerPayout(:k, :freeBalance) in layer.payouts) {
      final amount = amountIn(freeBalance);

      if (amount.isNegative) {
        return WarningBlock(
          tone: Tone.warn,
          title: texts.scenarioShort(
            name,
            missingText(context, amount),
            payoutDayText(context, payouts[k - 1].expectedDate, today: today),
          ),
          text: '$text ${texts.scenarioOnlyShown}',
        );
      }
    }
  }

  return null;
}
