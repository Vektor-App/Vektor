import 'dart:ui';

/// Of WCAG 2: at least 4.5 for a text.
double contrastOf(Color color, Color background) {
  final [darker, lighter] = [
    color.computeLuminance(),
    background.computeLuminance(),
  ]..sort();

  return (lighter + 0.05) / (darker + 0.05);
}
