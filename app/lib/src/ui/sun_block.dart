import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Carries the main number of the screen: at most one per screen.
class SunBlock extends StatelessWidget {
  const SunBlock({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors(:sun, :onSun) = AppColors.of(context);
    final textTheme = lightTheme.textTheme;

    return Theme(
      // The block is yellow in both themes, so everything on it is as in the
      // light one. Its accent, grey and red are too pale here.
      data: lightTheme.copyWith(
        colorScheme: lightTheme.colorScheme.copyWith(
          primary: onSun,
          onPrimary: sun,
          onSurface: onSun,
          onSurfaceVariant: onSun,
          error: onSun,
        ),
        textTheme: textTheme.apply(bodyColor: onSun, displayColor: onSun),
      ),
      child: Material(
        color: sun,
        borderRadius: const BorderRadius.all(AppRadius.sunBlock),
        clipBehavior: Clip.antiAlias,
        textStyle: textTheme.bodyMedium?.copyWith(color: onSun),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: child,
        ),
      ),
    );
  }
}
