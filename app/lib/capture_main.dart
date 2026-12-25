import 'package:flutter/widgets.dart';

/// Started by `CaptureEngine` on Android when a notification is caught, in an
/// engine of its own, so also with the UI closed. Nobody takes the notifications
/// yet: they wait in the inbox.
@pragma('vm:entry-point')
void captureMain() => WidgetsFlutterBinding.ensureInitialized();
