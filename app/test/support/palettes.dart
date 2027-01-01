import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';

/// Every palette in both modes.
final paletteVariants = [
  for (final palette in AppPalette.values)
    for (final (mode, theme) in [
      ('light', palette.light),
      ('dark', palette.dark),
    ])
      (
        name: '${palette.name} $mode',
        palette: palette,
        mode: mode,
        theme: theme,
      ),
];

/// By the roles of `docs/ui/tokens.json`.
Map<String, Color> rolesOf(ThemeData theme) {
  final scheme = theme.colorScheme;
  final colors = theme.extension<AppColors>()!;

  return {
    'bg': theme.scaffoldBackgroundColor,
    'surface': scheme.surface,
    'line': scheme.outline,
    'text': scheme.onSurface,
    'muted': scheme.onSurfaceVariant,
    'accent': scheme.primary,
    'onAccent': scheme.onPrimary,
    'accentSoft': scheme.primaryContainer,
    'bad': scheme.error,
    'badSoft': scheme.errorContainer,
    'sun': colors.sun,
    'sunDeep': colors.sunDeep,
    'sunSoft': colors.sunSoft,
    'onSun': colors.onSun,
    'rail': colors.rail,
    'ok': colors.ok,
    'okSoft': colors.okSoft,
    'warn': colors.warn,
  };
}
