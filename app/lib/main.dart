import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'l10n/app_localizations.dart';
import 'src/local/local_db.dart';
import 'src/local/session_prefs.dart';
import 'src/ui/app_scope.dart';
import 'src/ui/start_error_screen.dart';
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
  runApp(await _start());
}

Future<Widget> _start() async {
  final SessionPrefs prefs;
  final LocalDb? db;

  try {
    (prefs, db) = await _openData();
  } on Object catch (error) {
    // Only the type: the text of a database error can hold data of the user.
    debugPrint('The start has failed: ${error.runtimeType}');

    return VektorApp(home: StartErrorScreen(error: error));
  }

  return AppScope(
    prefs: prefs,
    db: db,
    lifecycle: AppLifecycleListener(),
    child: VektorApp(home: _HealthCheck(isServerUp: _checkHealth())),
  );
}

Future<(SessionPrefs, LocalDb?)> _openData() async {
  final prefs = await SessionPrefs.open(SecureRandomSource());
  final db = switch ((prefs.token, prefs.serverUrl, prefs.login)) {
    (_?, final serverUrl?, final login?) => await LocalDb.open(
      serverUrl,
      login,
      const SystemClock(),
    ),
    _ => null,
  };

  return (prefs, db);
}

Future<bool> _checkHealth() async {
  final response = await http.get(Uri.parse('$_serverUrl/health'));

  return response.statusCode == 200;
}

class VektorApp extends StatelessWidget {
  const VektorApp({required this.home, super.key});

  final Widget home;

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
    home: home,
  );
}

class _HealthCheck extends StatelessWidget {
  const _HealthCheck({required this.isServerUp});

  final Future<bool> isServerUp;

  @override
  Widget build(BuildContext context) => Scaffold(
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
  );
}
