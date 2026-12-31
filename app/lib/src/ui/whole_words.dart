import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// A title whose words are never broken: with a large font of the system its
/// letters get smaller until the longest word fits, but not smaller than those
/// of [style], or than [smallest].
class WholeWords extends StatelessWidget {
  const WholeWords(
    this.text, {
    required this.style,
    this.semanticsLabel,
    this.smallest,
    super.key,
  });

  final String text;

  /// For a screen reader instead of the [text].
  final String? semanticsLabel;
  final TextStyle style;

  /// For a name of a single long word.
  final double? smallest;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize!;
    final scaled = MediaQuery.textScalerOf(context).scale(size);
    final textDirection = Directionality.of(context);
    // As [Text] draws it.
    final weight = MediaQuery.boldTextOf(context) ? FontWeight.bold : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(
            text: text,
            style: style.copyWith(fontSize: scaled, fontWeight: weight),
          ),
          textDirection: textDirection,
        )..layout();
        // Of the longest word. The renderer rounds, so a pixel is left.
        final ratio = (constraints.maxWidth - 1) / painter.minIntrinsicWidth;
        painter.dispose();

        return Text(
          text,
          semanticsLabel: semanticsLabel,
          style: style.copyWith(
            fontSize: min(scaled, max(smallest ?? size, scaled * ratio)),
          ),
          // The scale of the system is in the size already.
          textScaler: TextScaler.noScaling,
        );
      },
    );
  }
}
