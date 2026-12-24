import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _themeKey = 'theme';

/// The theme of this installation, whoever is signed in. It is in the same plain
/// preferences file as `SessionPrefs`, so a sign-out keeps it.
class ThemeSetting extends ValueNotifier<ThemeMode> {
  ThemeSetting._(super.value);

  /// Before the first frame. What cannot be read is the theme of the system.
  static Future<ThemeSetting> read() async {
    String? name;
    try {
      name = await SharedPreferencesAsync().getString(_themeKey);
    } on Object {
      // A broken file is shown by `Auth`.
    }

    return ThemeSetting._(
      ThemeMode.values.asNameMap()[name] ?? ThemeMode.system,
    );
  }

  Future<void> choose(ThemeMode mode) async {
    value = mode;

    try {
      await SharedPreferencesAsync().setString(_themeKey, mode.name);
    } on Object {
      // Then it is for this run only.
    }
  }
}
