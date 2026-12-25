import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../control.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../pill.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'savings_bar.dart';
import 'savings_text.dart';

/// A goal or the cushion in the list. Opens its screen.
class PotCard extends StatelessWidget {
  const PotCard({
    required this.view,
    required this.name,
    required this.accountName,
    required this.today,
    required this.onTap,
    super.key,
  });

  final SavingsView view;
  final String name;
  final String accountName;

  /// Of the user.
  final LocalDate today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final SavingsView(:accumulated, :size, :contribution) = view;
    final status = statusOf(texts, view);
    final state = contributionOf(context, view);
    final muted = textTheme.bodySmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Control(
      onTap: onTap,
      radius: AppRadius.card,
      padding: const EdgeInsets.all(AppSpace.cardPadding),
      style: controlStyle(
        colorScheme,
        content: colorScheme.onSurface,
        fill: colorScheme.surface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpace.inline,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpace.inline,
                      children: [
                        WholeWords(name, style: textTheme.titleMedium!),
                        // A label is always whole.
                        if (status case (:final label, :final tone))
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Pill(label: label, tone: tone),
                          ),
                      ],
                    ),
                    Text(accountName, style: muted),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 24),
            ],
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpace.betweenCards,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  moneyText(context, accumulated),
                  style: textTheme.headlineMedium,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  texts.savingsOf(moneyText(context, size)),
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          SavingsBar(
            accumulated: accumulated,
            size: size,
            color: colorScheme.primary,
            rest: Theme.of(context).scaffoldBackgroundColor,
          ),
          if (state case (:final label, :final tone))
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpace.inline,
              children: [
                WholeWords(
                  texts.savingsThisPeriod(moneyText(context, contribution)),
                  style: textTheme.bodyMedium!,
                ),
                WholeWords(
                  label,
                  style: textTheme.bodyMedium!.copyWith(
                    color: tone.colors(context).foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          if (_forecast(context) case final text?)
            WholeWords(text, style: muted),
        ],
      ),
    );
  }

  /// Null when nothing is expected any more.
  String? _forecast(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SavingsView(:date, :forecast, :status, :target) = view;

    if (status == SavingsStatus.reached || status == SavingsStatus.full) {
      return null;
    }

    if (date != null) {
      return texts.savingsNeededBy(dayText(context, date, today: today));
    }

    if (forecast == null) return null;

    final dates = forecastText(context, forecast, today: today);

    return target.itemId == null
        ? texts.savingsFullOn(dates)
        : texts.savingsReachedOn(dates);
  }
}
