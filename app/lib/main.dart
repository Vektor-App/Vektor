import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'l10n/app_localizations.dart';
import 'src/local/local_db.dart';
import 'src/local/session_prefs.dart';
import 'src/ui/app_scope.dart';
import 'src/ui/theme.dart';

// The web build is served by the server itself.
const _serverUrl = kIsWeb
    ? ''
    : String.fromEnvironment(
        'VEKTOR_SERVER_URL',
        defaultValue: 'http://localhost:8080',
      );

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SessionPrefs.open(SecureRandomSource());
  final db = switch ((prefs.token, prefs.serverUrl, prefs.login)) {
    (_?, final serverUrl?, final login?) => await LocalDb.open(
      serverUrl,
      login,
      const SystemClock(),
    ),
    _ => null,
  };

  runApp(
    AppScope(
      prefs: prefs,
      db: db,
      lifecycle: AppLifecycleListener(),
      child: VektorApp(isServerUp: _checkHealth()),
    ),
  );
}

Future<bool> _checkHealth() async {
  final response = await http.get(Uri.parse('$_serverUrl/health'));

  return response.statusCode == 200;
}

class VektorApp extends StatelessWidget {
  const VektorApp({required this.isServerUp, super.key});

  final Future<bool> isServerUp;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    theme: lightTheme,
    darkTheme: darkTheme,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: Scaffold(
      body: Center(
        child: FutureBuilder(
          future: isServerUp,
          builder: (context, snapshot) => Text(switch (snapshot) {
            AsyncSnapshot(connectionState: ConnectionState.waiting) =>
              'connecting',
            AsyncSnapshot(data: true) => 'server is up',
            _ => 'server is down',
          }),
        ),
      ),
    ),
  );
}
