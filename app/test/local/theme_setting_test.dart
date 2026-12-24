import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:vektor_app/src/local/theme_setting.dart';

void main() {
  void save(Map<String, Object> file) =>
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData(file);

  test('the theme of the system until another one is chosen', () async {
    save({});
    expect((await ThemeSetting.read()).value, ThemeMode.system);

    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await (await ThemeSetting.read()).choose(mode);
      expect((await ThemeSetting.read()).value, mode);
    }
  });

  test('a value that cannot be read is the theme of the system', () async {
    for (final value in <Object>['sepia', '', 'Dark', 1]) {
      save({'theme': value});

      expect((await ThemeSetting.read()).value, ThemeMode.system);
    }
  });

  test('without a file a theme is chosen for this run only', () async {
    SharedPreferencesAsyncPlatform.instance = _NoFile();
    final theme = await ThemeSetting.read();
    expect(theme.value, ThemeMode.system);

    await theme.choose(ThemeMode.dark);

    expect(theme.value, ThemeMode.dark);
  });
}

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
