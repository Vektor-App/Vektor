import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart' hide Chip;

import '../../../l10n/app_localizations.dart';
import '../../local/theme_setting.dart';
import '../app_card.dart';
import '../app_scope.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../control.dart';
import '../module_switch.dart';
import '../palettes.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../whole_words.dart';

/// A tap changes the theme or the palette at once and saves it on this device.
class ThemeScreen extends StatelessWidget {
  const ThemeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final AppScope(:theme, :appIcon) = AppScope.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    Future<void>? showIcon() => appIcon?.show(theme.value.iconPalette);

    return ScreenLayout(
      header: BackHeader(title: texts.theme, subtitle: texts.themeNote),
      children: [
        AppCard(
          child: ChipField(
            label: texts.themeMode,
            chips: [
              for (final mode in ThemeMode.values)
                Chip(
                  label: themeName(texts, mode),
                  isSelected: mode == theme.value.mode,
                  onTap: () => theme.chooseMode(mode),
                ),
            ],
          ),
        ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppCard.rowPadding,
                ),
                child: Text(
                  texts.palette,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final palette in AppPalette.values)
                _PaletteOption(
                  palette: palette,
                  isSelected: palette == theme.value.palette,
                  onTap: () {
                    theme.choosePalette(palette);
                    showIcon();
                  },
                ),
            ],
          ),
        ),
        if (appIcon != null)
          AppCard(
            hasRows: true,
            child: ModuleSwitch(
              title: texts.iconFollowsTheme,
              text: kIsWeb
                  ? texts.iconFollowsThemeWeb
                  : texts.iconFollowsThemeAndroid,
              value: theme.value.isIconFollowing,
              onChanged: (isOn) {
                theme.followWithIcon(isOn);
                showIcon();
              },
            ),
          ),
      ],
    );
  }
}

class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  final AppPalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Control(
    onTap: onTap,
    isSelected: isSelected,
    padding: const EdgeInsets.symmetric(
      horizontal: AppCard.rowPadding,
      vertical: AppSpace.inline,
    ),
    child: Row(
      spacing: AppSpace.betweenFields,
      children: [
        _PaletteSample(palette),
        Expanded(
          child: Builder(
            builder: (context) => WholeWords(
              paletteName(AppLocalizations.of(context), palette),
              style: DefaultTextStyle.of(context).style,
            ),
          ),
        ),
        if (isSelected) const Icon(Icons.check_rounded),
      ],
    ),
  );
}

/// The colours of the variant that is used now: the background, the accent and
/// the sun.
class _PaletteSample extends StatelessWidget {
  const _PaletteSample(this.palette);

  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :brightness) = Theme.of(context);
    final theme = brightness == Brightness.light ? palette.light : palette.dark;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: ShapeDecoration(
        color: theme.scaffoldBackgroundColor,
        shape: StadiumBorder(side: BorderSide(color: colorScheme.outline)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          for (final color in [
            theme.colorScheme.primary,
            theme.extension<AppColors>()!.sun,
          ])
            CircleAvatar(radius: 8, backgroundColor: color),
        ],
      ),
    );
  }
}

String themeName(AppLocalizations texts, ThemeMode mode) => switch (mode) {
  ThemeMode.system => texts.themeSystem,
  ThemeMode.light => texts.themeLight,
  ThemeMode.dark => texts.themeDark,
};

String paletteName(AppLocalizations texts, AppPalette palette) =>
    switch (palette) {
      AppPalette.warmRoad => texts.paletteWarmRoad,
      AppPalette.sea => texts.paletteSea,
      AppPalette.forest => texts.paletteForest,
      AppPalette.graphite => texts.paletteGraphite,
    };
