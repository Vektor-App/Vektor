import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import 'l10n/app_localizations.dart';
import 'src/app_icon/android_app_icon.dart'
    if (dart.library.js_interop) 'src/app_icon/web_app_icon.dart';
import 'src/capture/capture_port.dart'
    if (dart.library.js_interop) 'src/capture/no_capture.dart';
import 'src/capture/notification_channel.dart';
import 'src/capture/watched_apps.dart';
import 'src/import/file_access.dart';
import 'src/local/auth.dart';
import 'src/local/device_time_zone.dart';
import 'src/local/theme_setting.dart';
import 'src/local/time_zone.dart';
import 'src/parse/isolate_parse_runner.dart'
    if (dart.library.js_interop) 'src/parse/worker_parse_runner.dart';
import 'src/ui/app_scope.dart';
import 'src/ui/auth/auth_view.dart';
import 'src/ui/done_message.dart';
import 'src/ui/palettes.dart';

// The entrypoint is in the build only when something here leads to it.
export 'capture_main.dart'
    if (dart.library.js_interop) 'src/capture/no_capture.dart'
    show captureMain;

/// The annotation is for `LauncherIconTest`, which has another root library.
@pragma('vm:entry-point')
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  loadTimeZones();

  const files = PlatformFileAccess();
  final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  final notifications = isAndroid ? NotificationChannel() : null;
  final appIcon = openAppIcon();
  final capture = openCaptureControl();
  final apps = notifications == null
      ? null
      : WatchedApps(notifications, capture: capture);
  final auth = Auth(
    http.Client(),
    const SystemClock(),
    SecureRandomSource(),
    files.deleteCopies,
    capture: capture,
    clearCaught: apps?.forget,
  );
  await auth.open();
  if (apps != null) {
    apps.follow(auth.state);
    auth.states.listen(apps.follow);
  }
  final deviceTimeZone = await readDeviceTimeZone();
  final theme = await ThemeSetting.read();
  unawaited(appIcon?.show(theme.value.iconPalette));

  runApp(
    AppScope(
      auth: auth,
      lifecycle: AppLifecycleListener(onHide: auth.pause, onShow: auth.resume),
      deviceTimeZone: deviceTimeZone,
      theme: theme,
      parser: openParseRunner(),
      files: files,
      notifications: notifications,
      appIcon: appIcon,
      child: AuthView(
        app: (key, locale, home) => VektorApp(
          key: key,
          locale: locale,
          themeMode: theme.value.mode,
          palette: theme.value.palette,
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
    this.palette = AppPalette.warmRoad,
    super.key,
  });

  /// Of the account. Null: the one of the system.
  final Locale? locale;
  final ThemeMode themeMode;
  final AppPalette palette;
  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
    onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
    theme: palette.light,
    darkTheme: palette.dark,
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
