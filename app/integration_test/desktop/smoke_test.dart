import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Only the server can tell that the login is wrong.
  testWidgets('app starts and asks the server', (tester) async {
    // Not the settings of whoever runs the test. In CI they are the real ones.
    if (Platform.isMacOS) {
      final storage = TestStorage();
      addTearDown(storage.delete);
    }
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await app.main();
    await tester.pump();

    for (final (i, text) in [
      const String.fromEnvironment('VEKTOR_SERVER_URL'),
      'nobody-${SecureRandomSource().uuid()}',
      'wrong password',
    ].indexed) {
      await tester.enterText(find.byType(TextField).at(i), text);
    }
    await tester.pump();
    await tester.tap(find.text('Sign in'));

    // Real network: the answer comes in real time, not in pumped time.
    while (find.text('Wrong login or password').evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }, timeout: const Timeout(Duration(seconds: 30)));

  // CI has no keyring. The real plugin reports it with a C++ exception, and
  // that must not end the process (linux/runner/CMakeLists.txt). Not on macOS,
  // where the test would write to the Keychain of the user.
  testWidgets('without a keyring the token is in memory only', (_) async {
    final prefs = await SessionPrefs.open(SecureRandomSource());
    addTearDown(prefs.clearToken);

    await prefs.saveSession(
      serverUrl: ServerUrl.parse('https://vektor.example.org'),
      userId: '3f2504e0-4f89-41d3-9a0c-0305e82c3301',
      login: 'anna',
      token: 'token',
    );

    expect(prefs.token, 'token');
    expect((await SessionPrefs.open(SecureRandomSource())).token, isNull);
  }, skip: !Platform.isLinux);
}
