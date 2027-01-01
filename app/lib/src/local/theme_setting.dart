import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/palettes.dart';

const _modeKey = 'theme';
const _paletteKey = 'palette';

typedef AppLook = ({ThemeMode mode, AppPalette palette});

/// The look of this installation, whoever is signed in. It is in the same plain
/// preferences file as `SessionPrefs`, so a sign-out keeps it.
class ThemeSetting extends ValueNotifier<AppLook> {
  ThemeSetting._(super.value);

  /// Before the first frame. What cannot be read has its default: the theme of
  /// the system, Warm road.
  static Future<ThemeSetting> read() async => ThemeSetting._((
    mode: await _read(_modeKey, ThemeMode.values) ?? ThemeMode.system,
    palette: await _read(_paletteKey, AppPalette.values) ?? AppPalette.warmRoad,
  ));

  Future<void> chooseMode(ThemeMode mode) {
    value = (mode: mode, palette: value.palette);

    return _save(_modeKey, mode);
  }

  Future<void> choosePalette(AppPalette palette) {
    value = (mode: value.mode, palette: palette);

    return _save(_paletteKey, palette);
  }
}

Future<T?> _read<T extends Enum>(String key, List<T> values) async {
  try {
    return values.asNameMap()[await SharedPreferencesAsync().getString(key)];
  } on Object {
    // A broken file is shown by `Auth`.
    return null;
  }
}

Future<void> _save(String key, Enum choice) async {
  try {
    await SharedPreferencesAsync().setString(key, choice.name);
  } on Object {
    // Then it is for this run only.
  }
}
