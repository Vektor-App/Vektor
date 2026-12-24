import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A label and the chips of one choice under it.
class ChipField extends StatelessWidget {
  const ChipField({required this.label, required this.chips, super.key});

  final String label;
  final List<Widget> chips;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        Wrap(
          spacing: AppSpace.inline,
          runSpacing: AppSpace.inline,
          children: chips,
        ),
      ],
    );
  }
}
