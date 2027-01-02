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
    this.color,
    this.semanticsLabel,
    super.key,
  });

  final String label;
  final Corridor corridor;

  /// From [corridorColumn].
  final double? column;
  final TextStyle style;

  /// The cautious number is a shortfall to look at.
  final bool isShort;

  /// Of the whole line, instead of the usual colours.
  final Color? color;

  /// Instead of the [label].
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final cautious = moneyText(context, corridor.cautious);
    final usual = moneyText(context, corridor.usual);
    final style = this.style.copyWith(color: color);
    final cautiousStyle = isShort
        ? _amount(style).copyWith(color: colorScheme.error)
        : _amount(style).copyWith(
            color: color ?? colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          );

    final name = Text(label, semanticsLabel: semanticsLabel, style: style);

    if (column case final column?) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: name),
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
        name,
        if (corridor.usual == corridor.cautious)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(usual, style: isShort ? cautiousStyle : _amount(style)),
          )
        else ...[
          NamedAmount(
            name: texts.roadCautious,
            amount: cautious,
            semanticsLabel: texts.roadCautiousOf(cautious),
            style: cautiousStyle,
          ),
          NamedAmount(
            name: texts.roadUsual,
            amount: usual,
            semanticsLabel: texts.roadUsualOf(usual),
            style: _amount(style),
          ),
        ],
      ],
    );
  }
}

/// `usual 910.20`. In a large font the amount goes to the next line and gets
/// smaller, so it is always seen whole.
class NamedAmount extends StatelessWidget {
  const NamedAmount({
    required this.name,
    required this.amount,
    required this.semanticsLabel,
    required this.style,
    this.alignment = WrapAlignment.start,
    super.key,
  });

  final String name;
  final String amount;
  final String semanticsLabel;
  final TextStyle style;
  final WrapAlignment alignment;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: alignment,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 4,
    children: [
      ExcludeSemantics(child: Text(name, style: style)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(amount, semanticsLabel: semanticsLabel, style: style),
      ),
    ],
  );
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
