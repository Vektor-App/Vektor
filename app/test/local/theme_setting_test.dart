import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:vektor_app/src/local/theme_setting.dart';
import 'package:vektor_app/src/ui/palettes.dart';

void main() {
  void save(Map<String, Object> file) =>
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(file);

  Future<AppLook> saved() async => (await ThemeSetting.read()).value;

  // S-34a, AC-208.
  test('S-34a: the system and Warm road until something is chosen', () async {
    save({});
    expect(await saved(), _byDefault);

    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      for (final palette in AppPalette.values) {
        final theme = await ThemeSetting.read();
        await theme.chooseMode(mode);
        await theme.choosePalette(palette);

        expect(theme.value, (mode: mode, palette: palette));
        expect(await saved(), (mode: mode, palette: palette));
      }
    }
  });

  test('S-34a: a mode saved by v1.0.0 is kept', () async {
    save({'theme': 'dark'});

    expect(await saved(), (mode: ThemeMode.dark, palette: AppPalette.warmRoad));
  });

  test('S-34a: a choice writes only its own key', () async {
    save({});
    await (await ThemeSetting.read()).choosePalette(AppPalette.sea);
    expect(await SharedPreferencesAsync().getAll(), {'palette': 'sea'});

    save({});
    await (await ThemeSetting.read()).chooseMode(ThemeMode.dark);
    expect(await SharedPreferencesAsync().getAll(), {'theme': 'dark'});
  });

  test('S-34a: an unknown value is the default of its key alone', () async {
    for (final value in <Object>['sepia', '', 'Dark', 1]) {
      save({'theme': value, 'palette': 'forest'});
      expect(await saved(), (
        mode: ThemeMode.system,
        palette: AppPalette.forest,
      ));
    }

    for (final value in <Object>['sepia', '', 'Sea', 1]) {
      save({'theme': 'light', 'palette': value});
      expect(await saved(), (
        mode: ThemeMode.light,
        palette: AppPalette.warmRoad,
      ));
    }
  });

  test('S-34a: without a file a look is chosen for this run only', () async {
    SharedPreferencesAsyncPlatform.instance = _NoFile();
    final theme = await ThemeSetting.read();
    expect(theme.value, _byDefault);

    await theme.chooseMode(ThemeMode.dark);
    await theme.choosePalette(AppPalette.graphite);

    expect(theme.value, (mode: ThemeMode.dark, palette: AppPalette.graphite));
  });
}

const AppLook _byDefault = (
  mode: ThemeMode.system,
  palette: AppPalette.warmRoad,
);

base class _NoFile extends InMemorySharedPreferencesAsync {
  _NoFile() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      throw const FormatException('Unexpected end of input');

  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) => throw const FormatException('Unexpected end of input');
}
