import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// One of 2–4 options, or a filter. Hide the `Chip` of Material where it is
/// used.
class Chip extends StatelessWidget {
  const Chip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? colorScheme.primary : colorScheme.primaryContainer,
        borderRadius: const BorderRadius.all(AppRadius.chip),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minWidth: AppSize.touchTarget,
              minHeight: AppSize.touchTarget,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Align(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: textTheme.bodyMedium?.copyWith(
                  color: isSelected
                      ? colorScheme.onPrimary
                      : colorScheme.onPrimaryContainer,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
