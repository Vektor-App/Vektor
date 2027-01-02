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

        final look = (mode: mode, palette: palette, isIconFollowing: false);
        expect(theme.value, look);
        expect(await saved(), look);
      }
    }
  });

  test('S-34a: a mode saved by v1.0.0 is kept', () async {
    save({'theme': 'dark'});

    expect(await saved(), (
      mode: ThemeMode.dark,
      palette: AppPalette.warmRoad,
      isIconFollowing: false,
    ));
  });

  test('S-34a: a choice writes only its own key', () async {
    save({});
    await (await ThemeSetting.read()).choosePalette(AppPalette.sea);
    expect(await SharedPreferencesAsync().getAll(), {'palette': 'sea'});

    save({});
    await (await ThemeSetting.read()).chooseMode(ThemeMode.dark);
    expect(await SharedPreferencesAsync().getAll(), {'theme': 'dark'});

    save({});
    await (await ThemeSetting.read()).followWithIcon(true);
    expect(await SharedPreferencesAsync().getAll(), {'iconFollowsTheme': true});
  });

  test('S-34a: an unknown value is the default of its key alone', () async {
    for (final value in <Object>['sepia', '', 'Dark', 1]) {
      save({'theme': value, 'palette': 'forest'});
      expect(await saved(), (
        mode: ThemeMode.system,
        palette: AppPalette.forest,
        isIconFollowing: false,
      ));
    }

    for (final value in <Object>['sepia', '', 'Sea', 1]) {
      save({'theme': 'light', 'palette': value});
      expect(await saved(), (
        mode: ThemeMode.light,
        palette: AppPalette.warmRoad,
        isIconFollowing: false,
      ));
    }
  });

  test('S-34a: without a file a look is chosen for this run only', () async {
    SharedPreferencesAsyncPlatform.instance = _NoFile();
    final theme = await ThemeSetting.read();
    expect(theme.value, _byDefault);

    await theme.chooseMode(ThemeMode.dark);
    await theme.choosePalette(AppPalette.graphite);
    await theme.followWithIcon(true);

    expect(theme.value, (
      mode: ThemeMode.dark,
      palette: AppPalette.graphite,
      isIconFollowing: true,
    ));
  });

  // AC-210.
  test('the icon is that of Warm road until it follows the palette', () async {
    save({'palette': 'forest'});
    final theme = await ThemeSetting.read();
    expect(theme.value.iconPalette, AppPalette.warmRoad);

    await theme.followWithIcon(true);
    expect(theme.value.iconPalette, AppPalette.forest);
    await theme.chooseMode(ThemeMode.dark);
    await theme.choosePalette(AppPalette.sea);
    expect(theme.value.iconPalette, AppPalette.sea);
    expect((await saved()).iconPalette, AppPalette.sea);

    await theme.followWithIcon(false);
    expect(theme.value.palette, AppPalette.sea);
    expect((await saved()).iconPalette, AppPalette.warmRoad);
  });

  test('an unknown value does not turn the icon on', () async {
    for (final value in <Object>['true', 1]) {
      save({'palette': 'sea', 'iconFollowsTheme': value});
      expect(await saved(), (
        mode: ThemeMode.system,
        palette: AppPalette.sea,
        isIconFollowing: false,
      ));
    }
  });
}

const AppLook _byDefault = (
  mode: ThemeMode.system,
  palette: AppPalette.warmRoad,
  isIconFollowing: false,
);

base class _NoFile extends InMemorySharedPreferencesAsync {
  _NoFile() : super.empty();

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) =>
      throw const FormatException('Unexpected end of input');

  @override
  Future<bool> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) => throw const FormatException('Unexpected end of input');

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
