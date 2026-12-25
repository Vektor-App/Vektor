import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'l10n/app_localizations.dart';
import 'src/local/auth.dart';
import 'src/local/device_time_zone.dart';
import 'src/local/theme_setting.dart';
import 'src/local/time_zone.dart';
import 'src/ui/app_scope.dart';
import 'src/ui/auth/auth_view.dart';
import 'src/ui/done_message.dart';
import 'src/ui/theme.dart';

// The entrypoint is in the build only when something here leads to it.
export 'capture_main.dart' show captureMain;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  loadTimeZones();

  final auth = Auth(http.Client(), const SystemClock(), SecureRandomSource());
  await auth.open();
  final deviceTimeZone = await readDeviceTimeZone();
  final theme = await ThemeSetting.read();

  runApp(
    AppScope(
      auth: auth,
      lifecycle: AppLifecycleListener(onHide: auth.pause, onShow: auth.resume),
      deviceTimeZone: deviceTimeZone,
      theme: theme,
      child: AuthView(
        app: (key, locale, home) => VektorApp(
          key: key,
          locale: locale,
          themeMode: theme.value,
          home: home,
        ),
      ),
    ),
  );
}

class VektorApp extends StatelessWidget {
  const VektorApp({
    required this.home,
    this.locale,
    this.themeMode = ThemeMode.system,
    super.key,
  });

  /// Of the account. Null: the one of the system.
  final Locale? locale;
  final ThemeMode themeMode;
  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    theme: lightTheme,
    darkTheme: darkTheme,
    themeMode: themeMode,
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    home: home,
    navigatorObservers: [DoneMessageObserver()],
    builder: (context, child) => CallbackShortcuts(
      bindings: const {
        SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
      },
      child: child!,
    ),
  );
}

/// The same as the back button of the system.
void _handleEscape() {
  final context = FocusManager.instance.primaryFocus?.context;

  if (context != null) Navigator.maybeOf(context)?.maybePop();
}
