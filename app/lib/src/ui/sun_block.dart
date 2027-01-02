import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Carries the main number of the screen: at most one per screen. Below zero the
/// block is red.
class SunBlock extends StatelessWidget {
  const SunBlock({
    required this.child,
    this.isNegative = false,
    this.hasRows = false,
    super.key,
  });

  /// As in an `AppCard`.
  static const rowPadding = AppSpace.rowPadding;

  final Widget child;
  final bool isNegative;

  /// The [child] adds [rowPadding] at the sides itself.
  final bool hasRows;

  @override
  Widget build(BuildContext context) {
    final AppColors(:sun, :onSun, :light) = AppColors.of(context);
    final lightTheme = light();
    final textTheme = lightTheme.textTheme;
    final content = Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: hasRows
            ? AppSpace.cardPadding - rowPadding
            : AppSpace.cardPadding,
        vertical: AppSpace.cardPadding,
      ),
      child: child,
    );

    if (isNegative) {
      return Material(
        color: Theme.of(context).colorScheme.errorContainer,
        borderRadius: const BorderRadius.all(AppRadius.sunBlock),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }

    return Theme(
      // The block is bright in both themes, so everything on it is as in the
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
        child: content,
      ),
    );
  }
}
