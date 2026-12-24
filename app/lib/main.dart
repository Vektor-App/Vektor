import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'l10n/app_localizations.dart';
import 'src/local/auth.dart';
import 'src/ui/app_scope.dart';
import 'src/ui/auth/auth_view.dart';
import 'src/ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final auth = Auth(http.Client(), const SystemClock(), SecureRandomSource());
  await auth.open();

  runApp(
    AppScope(
      auth: auth,
      lifecycle: AppLifecycleListener(onHide: auth.pause, onShow: auth.resume),
      child: AuthView(
        app: (key, home) => VektorApp(key: key, home: home),
      ),
    ),
  );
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
