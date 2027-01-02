import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/palettes.dart';

const _modeKey = 'theme';
const _paletteKey = 'palette';
const _iconKey = 'iconFollowsTheme';

typedef AppLook = ({ThemeMode mode, AppPalette palette, bool isIconFollowing});

extension LookOfIcon on AppLook {
  AppPalette get iconPalette => isIconFollowing ? palette : AppPalette.warmRoad;
}

/// The look of this installation, whoever is signed in. It is in the same plain
/// preferences file as `SessionPrefs`, so a sign-out keeps it.
class ThemeSetting extends ValueNotifier<AppLook> {
  ThemeSetting._(super.value);

  /// Before the first frame. What cannot be read has its default: the theme of
  /// the system, Warm road, an icon that does not follow.
  static Future<ThemeSetting> read() async => ThemeSetting._((
    mode: await _readName(_modeKey, ThemeMode.values) ?? ThemeMode.system,
    palette:
        await _readName(_paletteKey, AppPalette.values) ?? AppPalette.warmRoad,
    isIconFollowing: await _read((file) => file.getBool(_iconKey)) ?? false,
  ));

  Future<void> chooseMode(ThemeMode mode) {
    value = (
      mode: mode,
      palette: value.palette,
      isIconFollowing: value.isIconFollowing,
    );

    return _save((file) => file.setString(_modeKey, mode.name));
  }

  Future<void> choosePalette(AppPalette palette) {
    value = (
      mode: value.mode,
      palette: palette,
      isIconFollowing: value.isIconFollowing,
    );

    return _save((file) => file.setString(_paletteKey, palette.name));
  }

  Future<void> followWithIcon(bool isIconFollowing) {
    value = (
      mode: value.mode,
      palette: value.palette,
      isIconFollowing: isIconFollowing,
    );

    return _save((file) => file.setBool(_iconKey, isIconFollowing));
  }
}

Future<T?> _readName<T extends Enum>(String key, List<T> values) async =>
    values.asNameMap()[await _read((file) => file.getString(key))];

Future<T?> _read<T>(
  Future<T?> Function(SharedPreferencesAsync file) read,
) async {
  try {
    return await read(SharedPreferencesAsync());
  } on Object {
    // A broken file is shown by `Auth`.
    return null;
  }
}

Future<void> _save(
  Future<void> Function(SharedPreferencesAsync file) write,
) async {
  try {
    await write(SharedPreferencesAsync());
  } on Object {
    // Then it is for this run only.
  }
}
