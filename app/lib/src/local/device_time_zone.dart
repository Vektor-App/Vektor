import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'time_zones.dart';

/// The IANA name of the time zone of this device. Null when the device does not
/// tell it or the server would not know it: then the user chooses one.
Future<String?> readDeviceTimeZone({bool isWeb = kIsWeb}) async {
  try {
    final name = currentTimeZone(
      (await FlutterTimezone.getLocalTimezone()).identifier,
    );

    // The plugin says it on Linux also when it has not found the zone.
    return !isWeb &&
            defaultTargetPlatform == TargetPlatform.linux &&
            name == 'UTC'
        ? null
        : name;
  } on Object {
    // Each platform has its own errors, on the web not even an [Exception].
    return null;
  }
}

/// The name of today for a [name] that can be an old one, null if it is not
/// known.
String? currentTimeZone(String name) =>
    renamedTimeZones[name] ?? (timeZones.contains(name) ? name : null);
