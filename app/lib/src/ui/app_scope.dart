import 'package:flutter/widgets.dart';

import '../local/auth.dart';

/// The services of the app, created in `main()` (D-16).
class AppScope extends InheritedWidget {
  const AppScope({
    required this.auth,
    required this.lifecycle,
    required this.deviceTimeZone,
    required super.child,
    super.key,
  });

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  final Auth auth;
  final AppLifecycleListener lifecycle;

  /// At the start of the app. Null when it is not known.
  final String? deviceTimeZone;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      auth != oldWidget.auth ||
      lifecycle != oldWidget.lifecycle ||
      deviceTimeZone != oldWidget.deviceTimeZone;
}
