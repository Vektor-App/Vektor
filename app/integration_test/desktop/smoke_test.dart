import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/server_url.dart';
import 'package:vektor_app/src/local/session_prefs.dart';
import 'package:vektor_core/vektor_core.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('app starts and shows "server is up"', (tester) async {
    await app.main();
    await tester.pump();

    // Real network: the answer comes in real time, not in pumped time.
    while (find.text('connecting').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    expect(find.text('server is up'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 30)));

  // CI has no keyring. The real plugin reports it with a C++ exception, and
  // that must not end the process (linux/runner/CMakeLists.txt). Not on macOS,
  // where the test would write to the Keychain of the user.
  testWidgets('without a keyring the token is in memory only', (_) async {
    final prefs = await SessionPrefs.open(SecureRandomSource());
    addTearDown(prefs.clearToken);

    await prefs.saveSession(
      serverUrl: ServerUrl.parse('https://vektor.example.org'),
      login: 'anna',
      token: 'token',
    );

    expect(prefs.token, 'token');
    expect((await SessionPrefs.open(SecureRandomSource())).token, isNull);
  }, skip: !Platform.isLinux);
}
