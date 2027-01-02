import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../feed/can_spend.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'became_text.dart';

typedef RoadChange = ({String was, String became});

class RoadEvent {
  const RoadEvent({
    required this.title,
    required this.time,
    this.change,
    this.dates,
    this.value,
    this.end,
    this.text,
    this.action,
    this.isMuted = false,
  });

  final String title;
  final String time;
  final RoadChange? change;

  /// When a goal is reached, if that has changed.
  final RoadChange? dates;

  /// Instead of a [change]: what was added or deleted, or an amount.
  final String? value;

  /// At the end of the line of the [title].
  final String? end;
  final String? text;

  /// A button, or why there is none.
  final Widget? action;

  /// It does not count any more.
  final bool isMuted;
}

/// What has happened, the last event first.
class HistoryRoad extends StatelessWidget {
  const HistoryRoad({required this.events, super.key});

  final List<RoadEvent> events;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (
              index,
              RoadEvent(
                :title,
                :time,
                :change,
                :dates,
                :value,
                :end,
                :text,
                :action,
                :isMuted,
              ),
            )
            in events.indexed)
          Stack(
            children: [
              Positioned(
                left: 18,
                top: 6,
                bottom: 0,
                child: Column(
                  spacing: 4,
                  children: [
                    CircleAvatar(
                      radius: 6,
                      backgroundColor: isMuted
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.primary,
                    ),
                    if (index < events.length - 1)
                      Expanded(
                        child: SizedBox(
                          width: 4,
                          child: ColoredBox(color: AppColors.of(context).rail),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(
                  left: 18 + 12 + AppSpace.cardPadding - AppCard.rowPadding,
                  bottom: AppSpace.cardPadding,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // In line with the label of the action.
                    Padding(
                      padding: const EdgeInsets.only(left: AppCard.rowPadding),
                      child: MergeSemantics(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (end == null)
                              WholeWords(title, style: textTheme.titleMedium!)
                            else
                              EndLine(
                                label: title,
                                style: textTheme.titleMedium!,
                                end: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    end,
                                    style: textTheme.titleMedium,
                                  ),
                                ),
                              ),
                            Text(
                              time,
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (change case (:final was, :final became))
                              BecameText(
                                was: was,
                                became: became,
                                style: textTheme.bodyLarge!,
                              ),
                            if (value != null)
                              AtMost(
                                width: AtMost.line,
                                child: WholeWords(
                                  value,
                                  style: textTheme.bodyLarge!,
                                ),
                              ),
                            if (dates case (:final was, :final became))
                              BecameText(
                                was: AppLocalizations.of(context)
                                    .savingsReachedOn(was),
                                became: became,
                                style: textTheme.bodyMedium!,
                              ),
                            if (text != null)
                              AtMost.of(
                                Text(text, style: textTheme.bodyMedium),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (action != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: action,
                      ),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
