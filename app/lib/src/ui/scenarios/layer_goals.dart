import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../history/became_text.dart';
import '../savings/savings_text.dart';
import '../theme.dart';
import '../whole_words.dart';

/// When the goals and the cushion are reached under a scenario, next to the
/// dates of the main forecast (UC-19).
class LayerGoals extends StatelessWidget {
  const LayerGoals({
    required this.layer,
    required this.isOnly,
    required this.savings,
    required this.plan,
    required this.today,
    super.key,
  });

  final ScenarioLayer layer;

  /// No other scenario is on.
  final bool isOnly;
  final Map<SavingsTarget, SavingsView> savings;
  final List<PlanItem> plan;

  /// Of the user.
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    String text(ForecastDates dates) =>
        forecastText(context, dates, today: today);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: WholeWords(
                  texts.scenarioGoals,
                  style: textTheme.titleMedium!,
                ),
              ),
              if (!isOnly) WholeWords(layer.name, style: muted),
            ],
          ),
          for (final LayerDates(:target, :usual, :cautious) in layer.goalDates)
            if (savings[target]?.forecast case final was?)
              MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WholeWords(
                      targetName(texts, plan, target),
                      style: textTheme.bodyLarge!,
                    ),
                    if (was.usual == usual && was.cautious == cautious)
                      Text(texts.scenarioSame(text(was)), style: muted)
                    else
                      BecameText(
                        was: text(was),
                        became: text(
                          ForecastDates(usual: usual, cautious: cautious),
                        ),
                        style: textTheme.bodySmall!,
                      ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}
