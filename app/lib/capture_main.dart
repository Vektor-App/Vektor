import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:vektor_core/vektor_core.dart';

import 'src/capture/capture.dart';
import 'src/capture/notification_channel.dart';
import 'src/import/file_access.dart';
import 'src/local/auth.dart';
import 'src/local/time_zone.dart';
import 'src/parse/isolate_parse_runner.dart';

/// Started by `CaptureEngine` on Android when a notification is caught, in an
/// engine of its own, so also with the UI closed.
@pragma('vm:entry-point')
Future<void> captureMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  loadTimeZones();

  final client = http.Client();
  final random = SecureRandomSource();
  final channel = NotificationChannel();

  await Capture(
    openAuth: () => Auth(
      client,
      const SystemClock(),
      random,
      _deleteCopies,
      clearCaught: channel.clear,
    ),
    channel: channel,
    parser: openParseRunner(),
  ).run();
}

/// The data goes also when the picker of files does not work without a screen.
Future<void> _deleteCopies() async {
  try {
    await const PlatformFileAccess().deleteCopies();
  } on Exception catch (error) {
    debugPrint('Error: ${error.runtimeType}');
  }
}
