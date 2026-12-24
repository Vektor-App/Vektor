import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Is never shown by colour alone: an icon or words go with it.
enum Tone {
  info,
  warn,
  bad,
  ok;

  ({Color background, Color foreground}) colors(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);

    return switch (this) {
      info => (
        background: scheme.primaryContainer,
        foreground: scheme.onPrimaryContainer,
      ),
      warn => (background: colors.sunSoft, foreground: colors.warn),
      bad => (
        background: scheme.errorContainer,
        foreground: scheme.onErrorContainer,
      ),
      ok => (background: colors.okSoft, foreground: colors.ok),
    };
  }
}
