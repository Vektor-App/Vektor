import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'became_text.dart';

typedef RoadChange = ({String was, String became});

/// What has happened to one thing, the last event first.
class HistoryRoad extends StatelessWidget {
  const HistoryRoad({required this.events, super.key});

  final List<({String title, String time, RoadChange? change})> events;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, (:title, :time, :change)) in events.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.cardPadding,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 18, top: 6),
                  child: Column(
                    spacing: 4,
                    children: [
                      CircleAvatar(
                        radius: 6,
                        backgroundColor: colorScheme.primary,
                      ),
                      if (index < events.length - 1)
                        Expanded(
                          child: SizedBox(
                            width: 4,
                            child: ColoredBox(
                              color: AppColors.of(context).rail,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpace.cardPadding,
                    ),
                    child: MergeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: textTheme.titleMedium),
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
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
