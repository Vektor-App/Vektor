import 'package:flutter/widgets.dart';

import '../local/auth.dart';
import '../local/theme_setting.dart';

/// The services of the app, created in `main()` (D-16). Another theme rebuilds
/// who uses it.
class AppScope extends InheritedNotifier<ThemeSetting> {
  const AppScope({
    required this.auth,
    required this.lifecycle,
    required this.deviceTimeZone,
    required ThemeSetting theme,
    required super.child,
    super.key,
  }) : super(notifier: theme);

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  final Auth auth;
  final AppLifecycleListener lifecycle;

  /// At the start of the app. Null when it is not known.
  final String? deviceTimeZone;

  ThemeSetting get theme => notifier!;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      super.updateShouldNotify(oldWidget) ||
      auth != oldWidget.auth ||
      lifecycle != oldWidget.lifecycle ||
      deviceTimeZone != oldWidget.deviceTimeZone;
}
