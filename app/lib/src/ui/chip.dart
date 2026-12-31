import 'package:material_ui/material_ui.dart';

import 'control.dart';
import 'theme.dart';
import 'whole_words.dart';

/// One of 2–4 options, or a filter. Hide the `Chip` of Material where it is
/// used.
class Chip extends StatelessWidget {
  const Chip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.isName = false,
    super.key,
  });

  final String label;
  final bool isSelected;

  /// Null: disabled.
  final VoidCallback? onTap;

  /// Somebody has thought it up, so it can be one long word: that is broken,
  /// its letters do not get smaller.
  final bool isName;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final style = isSelected
        ? controlStyle(
            colorScheme,
            content: colorScheme.onPrimary,
            fill: colorScheme.primary,
            isChosen: true,
          )
        : controlStyle(
            colorScheme,
            content: colorScheme.onPrimaryContainer,
            fill: colorScheme.primaryContainer,
          );

    return Control(
      onTap: onTap,
      isSelected: isSelected,
      radius: AppRadius.chip,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      style: style,
      textStyle: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
      child: isName
          ? Text(label)
          : Builder(
              builder: (context) =>
                  WholeWords(label, style: DefaultTextStyle.of(context).style),
            ),
    );
  }
}
