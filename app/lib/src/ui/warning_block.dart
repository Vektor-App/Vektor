import 'package:material_ui/material_ui.dart';

import 'theme.dart';
import 'tone.dart';

/// At the sides of an action. The texts above are in line with its label.
const _actionPadding = 12.0;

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
    final TextTheme(:bodyMedium, :bodySmall) = Theme.of(context).textTheme;
    final (:background, :foreground) = tone.colors(context);
    final bold = bodyMedium?.copyWith(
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
        spacing: 14 - _actionPadding,
        children: [
          Icon(icon ?? _toneIcon, size: 20, color: foreground),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: _actionPadding),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: bold),
                      if (text case final text?) Text(text, style: bodySmall),
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  TextButtonTheme(
                    data: TextButtonThemeData(
                      style: TextButton.styleFrom(
                        foregroundColor: foreground,
                        textStyle: bold,
                        padding: const EdgeInsets.symmetric(
                          horizontal: _actionPadding,
                        ),
                        minimumSize: const Size(
                          AppSize.touchTarget,
                          AppSize.touchTarget,
                        ),
                      ),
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
