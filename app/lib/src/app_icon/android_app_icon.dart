import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../ui/palettes.dart';
import 'app_icon.dart';

/// The one of this platform. Null: the icon cannot change.
AppIcon? openAppIcon() => defaultTargetPlatform == TargetPlatform.android
    ? const AndroidAppIcon()
    : null;

/// Only says which icon is wanted: `VektorActivity` changes it when the user
/// leaves the app, because Android closes the app then.
class AndroidAppIcon implements AppIcon {
  const AndroidAppIcon();

  static const _channel = MethodChannel('vektor/app_icon');

  @override
  Future<void> show(AppPalette palette) =>
      _channel.invokeMethod('show', palette.name);
}
