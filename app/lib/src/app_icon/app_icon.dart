import '../ui/palettes.dart';

/// The icon of this app, where it can change (D-22).
abstract interface class AppIcon {
  Future<void> show(AppPalette palette);
}
