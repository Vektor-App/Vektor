import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_core/testing.dart';

/// An error at the start is shown, and nothing of the user is deleted.
void main() {
  late Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('main_test');
    PathProviderPlatform.instance = _SupportDirectory(directory.path);
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform(
      {},
    );
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  tearDown(() => directory.deleteSync(recursive: true));

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(app.main);
    await tester.pump();
  }

  testWidgets('a database that cannot be opened', (tester) async {
    final file = await tester.runAsync(() async {
      final prefs = await SessionPrefs.open(SeededRandomSource(1));
      await prefs.saveSession(
        serverUrl: ServerUrl.parse('https://vektor.example.org'),
        login: 'anna',
        token: 'token',
      );
      // Finds out the name of the file.
      await app.main();
      final file = directory.listSync().single as File;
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

    expect(log, ['The start has failed: FormatException']);
  });

  testWidgets('preferences that cannot be read, in Russian', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    SharedPreferencesAsyncPlatform.instance = _BrokenPreferences();

    await start(tester);

    expect(find.text('Vektor не запускается'), findsOneWidget);
  });
}

class _SupportDirectory extends PathProviderPlatform {
  _SupportDirectory(this._path);

  final String _path;

  @override
  Future<String?> getApplicationSupportPath() async => _path;
}

base class _BrokenPreferences extends InMemorySharedPreferencesAsync {
  _BrokenPreferences() : super.empty();

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      throw const FormatException('Unexpected end of input');
}
