import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A label and the chips of one choice under it.
class ChipField extends StatelessWidget {
  const ChipField({
    required this.label,
    required this.chips,
    this.hint,
    this.error,
    super.key,
  });

  final String label;
  final List<Widget> chips;
  final String? hint;

  /// Takes the place of the [hint].
  final String? error;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(label, style: muted),
        Wrap(
          spacing: AppSpace.inline,
          runSpacing: AppSpace.inline,
          children: chips,
        ),
        if (error case final error?)
          Text(
            error,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.error,
              fontWeight: FontWeight.w700,
            ),
          )
        else if (hint case final hint?)
          Text(hint, style: muted),
      ],
    );
  }
}
