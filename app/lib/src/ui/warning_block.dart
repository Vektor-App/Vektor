import 'package:material_ui/material_ui.dart';

import 'app_card.dart';
import 'card_columns.dart';
import 'theme.dart';
import 'tone.dart';
import 'whole_words.dart';

/// A warning, an error, a refusal or a note.
class WarningBlock extends StatelessWidget {
  const WarningBlock({
    required this.tone,
    required this.title,
    this.text,
    this.icon,
    this.actions = const [],
    super.key,
  });

  final Tone tone;
  final String title;
  final String? text;

  /// Instead of the usual icon of the [tone].
  final IconData? icon;

  /// Text buttons in the colour of the [tone].
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme, :textButtonTheme) = Theme.of(
      context,
    );
    final TextTheme(:bodyMedium, :bodySmall) = textTheme;
    final (:background, :foreground) = tone.colors(context);
    final bold = bodyMedium!.copyWith(
      color: foreground,
      fontWeight: FontWeight.w700,
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: const BorderRadius.all(AppRadius.inner),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14 - AppCard.rowPadding,
        children: [
          Icon(icon ?? _toneIcon, size: 20, color: foreground),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // In line with the labels of the actions.
                Padding(
                  padding: const EdgeInsets.only(left: AppCard.rowPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AtMost(
                        width: AtMost.line,
                        child: WholeWords(title, style: bold),
                      ),
                      if (text case final text?)
                        AtMost(
                          width: AtMost.line,
                          child: WholeWords(text, style: bodySmall!),
                        ),
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  TextButtonTheme(
                    data: TextButtonThemeData(
                      style: controlStyle(colorScheme, content: foreground)
                          .copyWith(textStyle: WidgetStatePropertyAll(bold))
                          .merge(textButtonTheme.style),
                    ),
                    child: Wrap(children: actions),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData get _toneIcon => switch (tone) {
    Tone.info => Icons.info_outline_rounded,
    Tone.warn || Tone.bad => Icons.warning_amber_rounded,
    Tone.ok => Icons.check_rounded,
  };
}
