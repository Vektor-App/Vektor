import 'package:material_ui/material_ui.dart' hide Chip;

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../screen_layout.dart';

/// A tap changes the theme at once and saves it on this device.
class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final theme = AppScope.of(context).theme;

    return ScreenLayout(
      header: BackHeader(title: texts.theme, subtitle: texts.themeNote),
      children: [
        AppCard(
          child: ChipField(
            label: texts.theme,
            chips: [
              for (final mode in ThemeMode.values)
                Chip(
                  label: themeName(texts, mode),
                  isSelected: mode == theme.value,
                  onTap: () => theme.choose(mode),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String themeName(AppLocalizations texts, ThemeMode mode) => switch (mode) {
  ThemeMode.system => texts.themeSystem,
  ThemeMode.light => texts.themeLight,
  ThemeMode.dark => texts.themeDark,
};
