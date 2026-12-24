import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../money_text.dart';
import '../tone.dart';
import '../warning_block.dart';

/// The average of the closed periods. It changes nothing by itself.
class HintBlock extends StatelessWidget {
  const HintBlock({
    required this.hint,
    required this.planned,
    required this.noData,
    required this.onUse,
    super.key,
  });

  final Hint hint;
  final Money? planned;

  /// What is needed for a hint.
  final String noData;

  /// Opens the form with this amount.
  final ValueChanged<Money> onUse;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final Hint(:amount, :periods) = hint;

    if (amount == null) {
      return WarningBlock(
        tone: Tone.info,
        title: texts.everydayNoData,
        text: noData,
      );
    }

    return WarningBlock(
      tone: Tone.info,
      title: texts.everydayUsually(moneyText(context, amount)),
      text: [
        texts.everydayAverage(periods),
        if (amount.isNegative) texts.everydayBack,
      ].join('\n'),
      actions: [
        if (amount.minor > 0 && amount != planned)
          TextButton(
            onPressed: () => onUse(amount),
            child: Text(texts.everydayUse),
          ),
      ],
    );
  }
}
