import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// An area with any content that can be pressed: a chip, a line, a tab. Its
/// states are those of every button.
class Control extends StatelessWidget {
  const Control({
    required this.onTap,
    required this.padding,
    required this.child,
    this.radius = AppRadius.inner,
    this.isSelected,
    this.style,
    this.textStyle,
    super.key,
  });

  /// Null: disabled.
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Radius radius;

  /// Null: it is not one of several.
  final bool? isSelected;

  /// The colours, those of a line by default.
  final ButtonStyle? style;

  /// Without the colour: that is of the [style].
  final TextStyle? textStyle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final colors =
        style ??
        controlStyle(
          colorScheme,
          content: colorScheme.onSurface,
          layer: colorScheme.primary,
        );

    return MergeSemantics(
      child: Semantics(
        selected: isSelected,
        child: TextButton(
          onPressed: Locked.of(context) ? null : onTap,
          style: colors.merge(
            TextButton.styleFrom(
              padding: padding,
              minimumSize: const Size.square(AppSize.touchTarget),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(radius),
              ),
              textStyle: textStyle ?? textTheme.bodyLarge,
              iconSize: 24,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The fields, chips and buttons below it are disabled while [isLocked].
class Locked extends InheritedWidget {
  const Locked({required this.isLocked, required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Locked>()?.isLocked ?? false;

  final bool isLocked;

  @override
  bool updateShouldNotify(Locked oldWidget) => isLocked != oldWidget.isLocked;
}
