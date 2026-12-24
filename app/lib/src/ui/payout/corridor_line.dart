import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../money_text.dart';
import '../theme.dart';

/// A number with cautious and with usual income: in two columns, or under each
/// other when they do not fit.
class CorridorLine extends StatelessWidget {
  const CorridorLine({
    required this.label,
    required this.corridor,
    required this.column,
    required this.style,
    this.isShort = false,
    super.key,
  });

  final String label;
  final Corridor corridor;

  /// From [corridorColumn].
  final double? column;
  final TextStyle style;

  /// The cautious number is a shortfall to look at.
  final bool isShort;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final cautious = moneyText(context, corridor.cautious);
    final usual = moneyText(context, corridor.usual);
    final cautiousStyle = isShort
        ? _amount(style).copyWith(color: colorScheme.error)
        : _amount(style).copyWith(
            color: colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          );

    if (column case final column?) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          for (final (amount, spoken, style) in [
            (cautious, texts.roadCautiousOf(cautious), cautiousStyle),
            (usual, texts.roadUsualOf(usual), _amount(style)),
          ])
            SizedBox(
              width: column,
              child: Text(
                amount,
                semanticsLabel: spoken,
                textAlign: TextAlign.end,
                style: style,
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: style),
        if (corridor.usual == corridor.cautious)
          Text(usual, style: isShort ? cautiousStyle : _amount(style))
        else ...[
          Text(texts.roadCautiousOf(cautious), style: cautiousStyle),
          Text(texts.roadUsualOf(usual), style: _amount(style)),
        ],
      ],
    );
  }
}

/// The names of the columns, at the end of the line.
class CorridorHeader extends StatelessWidget {
  const CorridorHeader({required this.column, super.key});

  final double column;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final style = _headerStyle(Theme.of(context));

    // Every amount says it itself.
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          for (final text in [texts.roadCautious, texts.roadUsual])
            SizedBox(
              width: column,
              child: Text(text, textAlign: TextAlign.end, style: style),
            ),
        ],
      ),
    );
  }
}

/// The width of a column of [CorridorLine]s that all fit into [width]. Null when
/// they do not.
double? corridorColumn(
  BuildContext context, {
  required double width,
  required Iterable<String> labels,
  required Iterable<Corridor> corridors,
  required TextStyle style,
}) {
  final texts = AppLocalizations.of(context);
  final headerStyle = _headerStyle(Theme.of(context));
  final amounts = [
    for (final Corridor(:usual, :cautious) in corridors) ...[usual, cautious],
  ];
  final widest = [
    for (final text in [texts.roadCautious, texts.roadUsual])
      _widthOf(context, text, headerStyle),
    for (final amount in amounts)
      _widthOf(context, moneyText(context, amount), _amount(style)),
  ].reduce(max);
  final label = [for (final label in labels) _widthOf(context, label, style)]
      .reduce(max);
  final column = widest.ceilToDouble() + AppSpace.betweenCards;

  // A long label may take two lines.
  return min(label, width / 3) + 2 * column <= width ? column : null;
}

TextStyle _amount(TextStyle style) =>
    style.copyWith(fontWeight: FontWeight.w700);

TextStyle _headerStyle(ThemeData theme) => theme.textTheme.bodySmall!.copyWith(
  color: theme.colorScheme.onSurfaceVariant,
);

double _widthOf(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      // A setting of the system, [Text] does the same.
      style: MediaQuery.boldTextOf(context)
          ? style.copyWith(fontWeight: FontWeight.bold)
          : style,
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();

  return width;
}
