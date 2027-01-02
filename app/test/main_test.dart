import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/local_db.dart';
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import 'support/test_storage.dart';

/// An error at the start is shown, and nothing of the user is deleted.
void main() {
  late TestStorage storage;

  final icons = <MethodCall>[];

  setUp(() {
    storage = TestStorage();
    icons.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('vektor/app_icon'), (
          call,
        ) async {
          icons.add(call);

          return null;
        });
  });
  tearDown(() => storage.delete());

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(app.main);
    await tester.pump();
  }

  testWidgets('a database that cannot be opened', (tester) async {
    final file = await tester.runAsync(() async {
      final serverUrl = ServerUrl.parse('https://vektor.example.org');
      final prefs = await SessionPrefs.open(SeededRandomSource(1));
      await prefs.saveSession(
        serverUrl: serverUrl,
        userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
        login: 'anna',
        token: 'token',
      );
      final db = await LocalDb.open(serverUrl, 'anna', const SystemClock());
      await db.close();
      final file = storage.databases.single;
      file.writeAsStringSync('not a database at all ' * 100);

      return file;
    });

    await start(tester);

    expect(find.text('Vektor cannot start'), findsOneWidget);
    expect(
      utf8.decode(file!.readAsBytesSync()),
      startsWith('not a database at all'),
    );
  });

  testWidgets('S-34a: the first frame has the saved theme and palette', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.runAsync(() async {
      await SharedPreferencesAsync().setString('theme', 'dark');
      await SharedPreferencesAsync().setString('palette', 'sea');
    });

    await tester.runAsync(app.main);
    await tester.pump(Duration.zero);

    final screen = tester.element(find.byType(Scaffold));
    expect(
      Theme.of(screen).scaffoldBackgroundColor,
      AppPalette.sea.dark.scaffoldBackgroundColor,
    );
  });

  // AC-210.
  for (final (isFollowing, icon) in [(true, 'forest'), (false, 'warmRoad')]) {
    testWidgets('the start asks for the icon $icon', (tester) async {
      await tester.runAsync(() async {
        await SharedPreferencesAsync().setString('palette', 'forest');
        await SharedPreferencesAsync().setBool('iconFollowsTheme', isFollowing);
      });

      await start(tester);

      expect(icons, [isMethodCall('show', arguments: icon)]);
    });
  }

  testWidgets('no icon is asked for where it cannot change', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;

    try {
      await start(tester);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }

    expect(icons, isEmpty);
  });

  // The text of a database error can hold data of the user.
  testWidgets('the log has only the type of the error', (tester) async {
    SharedPreferencesAsyncPlatform.instance = _BrokenPreferences();
    final log = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => log.add(message);

    try {
      await start(tester);
    } finally {
      debugPrint = print;
    }

    expect(log, ['Error: FormatException']);
  });

  testWidgets('preferences that cannot be read, in Russian', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferencesAsyncPlatform.instance = _BrokenPreferences();

    await start(tester);

    expect(find.text('Vektor не запускается'), findsOneWidget);
  });
}

base class _BrokenPreferences extends InMemorySharedPreferencesAsync {
  _BrokenPreferences() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      throw const FormatException('Unexpected end of input');
}
