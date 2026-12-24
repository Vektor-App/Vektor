import 'package:flutter/widgets.dart';

import '../local/local_db.dart';
import '../local/session_prefs.dart';

/// The services of the app, created in `main()` (D-16).
class AppScope extends InheritedWidget {
  const AppScope({
    required this.prefs,
    required this.db,
    required this.lifecycle,
    required super.child,
    super.key,
  });

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  final SessionPrefs prefs;

  /// Of the signed-in user. Null when nobody is signed in.
  final LocalDb? db;

  final AppLifecycleListener lifecycle;

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      prefs != oldWidget.prefs ||
      db != oldWidget.db ||
      lifecycle != oldWidget.lifecycle;
}
