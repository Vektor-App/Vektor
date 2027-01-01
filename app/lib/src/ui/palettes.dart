import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// The colours of `docs/ui/tokens.json`; the test compares every one with it.
enum AppPalette {
  warmRoad(
    PaletteColors.light(
      bg: Color(0xFFFBECE6),
      surface: Color(0xFFFFFFFF),
      text: Color(0xFF3A1A35),
      muted: Color(0xFF74546C),
      accent: Color(0xFF6D2460),
      onAccent: Color(0xFFFFFFFF),
      accentSoft: Color(0xFFF6DDEA),
      line: Color(0xFFEED6CD),
      sun: Color(0xFFFFC95C),
      onSun: Color(0xFF3A1A35),
      rail: Color(0xFFE3BFB3),
    ),
    PaletteColors.dark(
      bg: Color(0xFF1C111E),
      surface: Color(0xFF2B1C2E),
      text: Color(0xFFFBEFF3),
      muted: Color(0xFFC3A9BF),
      accent: Color(0xFFF2B5E1),
      onAccent: Color(0xFF2C1029),
      accentSoft: Color(0xFF4A2B47),
      line: Color(0xFF47324A),
      sun: Color(0xFFF5BC4B),
      onSun: Color(0xFF3A1A35),
      rail: Color(0xFF644767),
    ),
  ),
  sea(
    PaletteColors.light(
      bg: Color(0xFFE6F0F5),
      surface: Color(0xFFFFFFFF),
      text: Color(0xFF0E2A3D),
      muted: Color(0xFF466277),
      accent: Color(0xFF0F4C75),
      onAccent: Color(0xFFFFFFFF),
      accentSoft: Color(0xFFD5E8F4),
      line: Color(0xFFCBDDE7),
      sun: Color(0xFF86D6E4),
      onSun: Color(0xFF0E2A3D),
      rail: Color(0xFFAECBDA),
    ),
    PaletteColors.dark(
      bg: Color(0xFF0B1822),
      surface: Color(0xFF142735),
      text: Color(0xFFEAF4FA),
      muted: Color(0xFFA3BCCC),
      accent: Color(0xFF9CD0F2),
      onAccent: Color(0xFF08243A),
      accentSoft: Color(0xFF1F4059),
      line: Color(0xFF2A4356),
      sun: Color(0xFF6CC5D6),
      onSun: Color(0xFF0A2333),
      rail: Color(0xFF3D6078),
    ),
  ),
  forest(
    PaletteColors.light(
      bg: Color(0xFFEFF2E4),
      surface: Color(0xFFFFFFFF),
      text: Color(0xFF1E2C1C),
      muted: Color(0xFF556350),
      accent: Color(0xFF34552F),
      onAccent: Color(0xFFFFFFFF),
      accentSoft: Color(0xFFDFEBD2),
      line: Color(0xFFD8DFC6),
      sun: Color(0xFFCFE06E),
      onSun: Color(0xFF1E2C1C),
      rail: Color(0xFFBECBA6),
    ),
    PaletteColors.dark(
      bg: Color(0xFF121A11),
      surface: Color(0xFF1E291C),
      text: Color(0xFFF0F5EA),
      muted: Color(0xFFB0BFA8),
      accent: Color(0xFFBFDDA4),
      onAccent: Color(0xFF16270F),
      accentSoft: Color(0xFF2F4127),
      line: Color(0xFF384834),
      sun: Color(0xFFC3D45F),
      onSun: Color(0xFF1E2C1C),
      rail: Color(0xFF55694C),
    ),
  ),
  graphite(
    PaletteColors.light(
      bg: Color(0xFFF1F1F4),
      surface: Color(0xFFFFFFFF),
      text: Color(0xFF1B1B20),
      muted: Color(0xFF5E5E68),
      accent: Color(0xFF2A2A31),
      onAccent: Color(0xFFFFFFFF),
      accentSoft: Color(0xFFE3E2EC),
      line: Color(0xFFDCDCE2),
      sun: Color(0xFFCBC2FA),
      onSun: Color(0xFF1B1B20),
      rail: Color(0xFFC4C4CE),
    ),
    PaletteColors.dark(
      bg: Color(0xFF111114),
      surface: Color(0xFF1E1E23),
      text: Color(0xFFF3F3F6),
      muted: Color(0xFFB0B0BB),
      accent: Color(0xFFDAD5F7),
      onAccent: Color(0xFF1B1B20),
      accentSoft: Color(0xFF383845),
      line: Color(0xFF3A3A43),
      sun: Color(0xFFB9AEF2),
      onSun: Color(0xFF1B1B20),
      rail: Color(0xFF565662),
    ),
  );

  const AppPalette(this._light, this._dark);

  final PaletteColors _light;
  final PaletteColors _dark;

  static final _lightThemes = {
    for (final palette in values)
      palette: paletteTheme(palette._light, light: () => palette.light),
  };
  static final _darkThemes = {
    for (final palette in values)
      palette: paletteTheme(palette._dark, light: () => palette.light),
  };

  ThemeData get light => _lightThemes[this]!;
  ThemeData get dark => _darkThemes[this]!;

  /// A file of `web/`.
  String get tabIcon => switch (this) {
    warmRoad => '/favicon.png',
    sea => '/favicon-sea.png',
    forest => '/favicon-forest.png',
    graphite => '/favicon-graphite.png',
  };
}
