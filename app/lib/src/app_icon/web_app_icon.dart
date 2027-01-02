import 'dart:js_interop';

import '../ui/palettes.dart';
import 'app_icon.dart';

/// The one of this platform.
AppIcon? openAppIcon() => const WebAppIcon();

/// The icon of an installed web app comes from `manifest.json` and stays.
class WebAppIcon implements AppIcon {
  const WebAppIcon();

  @override
  Future<void> show(AppPalette palette) async =>
      _document.querySelector('link[rel=icon]').href = palette.tabIcon;
}

@JS('document')
external _Document get _document;

extension type _Document._(JSObject _) implements JSObject {
  external _Link querySelector(String selectors);
}

extension type _Link._(JSObject _) implements JSObject {
  external set href(String value);
}
