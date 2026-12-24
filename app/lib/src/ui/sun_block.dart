import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Carries the main number of the screen: at most one per screen.
class SunBlock extends StatelessWidget {
  const SunBlock({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final AppColors(:sun, :onSun) = AppColors.of(context);

    return Theme(
      // The block is yellow in both themes, so everything on it is dark.
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: onSun,
          onPrimary: sun,
          onSurface: onSun,
          onSurfaceVariant: onSun,
        ),
        textTheme: theme.textTheme.apply(bodyColor: onSun, displayColor: onSun),
      ),
      child: Material(
        color: sun,
        borderRadius: const BorderRadius.all(AppRadius.sunBlock),
        clipBehavior: Clip.antiAlias,
        textStyle: theme.textTheme.bodyMedium?.copyWith(color: onSun),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: child,
        ),
      ),
    );
  }
}
