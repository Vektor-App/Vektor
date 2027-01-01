import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'card_columns.dart';
import 'screen_layout.dart';
import 'theme.dart';
import 'tone.dart';
import 'whole_words.dart';

/// A place with nothing in it: what will be here, and at most one action.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.text,
    this.isDone = false,
    this.action,
    super.key,
  });

  final String title;
  final String text;

  /// Empty because everything is done: with a check mark.
  final bool isDone;
  final ({String label, VoidCallback? onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final (:background, :foreground) = Tone.ok.colors(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenFields,
        children: [
          if (isDone)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: background,
                child: Icon(Icons.check_rounded, color: foreground),
              ),
            ),
          WholeWords(title, style: textTheme.titleLarge!),
          AtMost(
            width: AtMost.line,
            child: Text(
              text,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (action case (:final label, :final onPressed))
            MainButton(label: label, onPressed: onPressed),
        ],
      ),
    );
  }
}
