import 'package:flutter/widgets.dart';

import '../app_icon/app_icon.dart';
import '../capture/notification_channel.dart';
import '../import/file_access.dart';
import '../local/auth.dart';
import '../local/theme_setting.dart';
import '../parse/parse_runner.dart';

/// The services of the app, created in `main()` (D-16). Another theme rebuilds
/// who uses it.
class AppScope extends InheritedNotifier<ThemeSetting> {
  const AppScope({
    required this.auth,
    required this.lifecycle,
    required this.deviceTimeZone,
    required this.parser,
    required this.files,
    required this.notifications,
    required this.appIcon,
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

  final ParseRunner parser;
  final FileAccess files;

  /// Null where no notifications are read.
  final NotificationChannel? notifications;

  /// Null where it cannot change.
  final AppIcon? appIcon;

  ThemeSetting get theme => notifier!;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      super.updateShouldNotify(oldWidget) ||
      auth != oldWidget.auth ||
      lifecycle != oldWidget.lifecycle ||
      deviceTimeZone != oldWidget.deviceTimeZone ||
      parser != oldWidget.parser ||
      files != oldWidget.files ||
      notifications != oldWidget.notifications ||
      appIcon != oldWidget.appIcon;
}
