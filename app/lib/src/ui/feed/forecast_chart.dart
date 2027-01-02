import 'dart:math';

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../money_text.dart';
import '../payout/corridor_line.dart';
import '../payout/payout_text.dart';
import '../scenarios/layers_legend.dart';
import '../scenarios/layer_shortfall.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';

/// The free money after each payout with usual and with cautious income, and
/// where it falls short first (UC-7).
class ForecastChart extends StatelessWidget {
  const ForecastChart({
    required this.payouts,
    required this.today,
    required this.isProvisional,
    required this.onSetLine,
    this.layers = const [],
    this.legend,
    super.key,
  });

  /// At least one.
  final List<PayoutView> payouts;

  /// Of the user.
  final LocalDate today;

  /// Some records are only on this device, the forecast does not have them.
  final bool isProvisional;

  /// Opens the form of the "people and the unexpected" line. Null when it is
  /// set: without it the forecast is too good.
  final VoidCallback? onSetLine;

  /// Of the scenarios that are on, over the forecast.
  final List<ScenarioLayer> layers;

  /// Names them.
  final Widget? legend;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(texts.roadTitle, style: textTheme.titleLarge),
              ),
              Text(
                texts.roadText(payouts.length),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          ?legend,
          // One point is no line.
          if (payouts.length > 1)
            _Chart(payouts: payouts, layers: layers, today: today),
          ?_shortfall(context),
          for (final layer in layers)
            ?layerShortfall(context, layer, payouts: payouts, today: today),
          if (isProvisional)
            WarningBlock(tone: Tone.info, title: texts.roadUnsent),
          if (onSetLine != null)
            WarningBlock(
              tone: Tone.warn,
              title: texts.roadOverstated,
              text: texts.lineOverstatedText,
              actions: [
                TextButton(
                  onPressed: onSetLine,
                  child: Text(texts.lineSetAmount),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// The money of the usual income is missing later than that of the cautious
  /// one, or together with it.
  Widget? _shortfall(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final first = payouts
        .where((payout) => payout.freeBalance.cautious.isNegative)
        .firstOrNull;
    if (first == null) return null;

    final usual = payouts
        .where((payout) => payout.freeBalance.usual.isNegative)
        .firstOrNull;
    String day(PayoutView payout) =>
        payoutDayText(context, payout.expectedDate, today: today);
    final Corridor(usual: usualLeft, :cautious) = first.freeBalance;

    if (usual == null || usual == first) {
      return WarningBlock(
        tone: Tone.bad,
        title: usual == null
            ? texts.roadShort(missingText(context, cautious), day(first))
            : texts.roadShortUsual(missingText(context, usualLeft), day(first)),
      );
    }

    final withIncome = payouts.lastIndexWhere(
      (payout) => payout.income.usual.minor > 0,
    );
    final zeroFrom = payouts.elementAtOrNull(withIncome + 1);

    return WarningBlock(
      tone: Tone.bad,
      title: texts.roadRunsOut(day(usual)),
      text: [
        if (zeroFrom != null) texts.roadIncomeZeroFrom(day(zeroFrom)),
        texts.roadFirstShort(day(first)),
      ].join(' '),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({
    required this.payouts,
    required this.layers,
    required this.today,
  });

  static const _height = 140.0;

  final List<PayoutView> payouts;
  final List<ScenarioLayer> layers;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final month = DateFormat.MMM(locale);
    final PayoutView(freeBalance: from, expectedDate: first) = payouts.first;
    final PayoutView(freeBalance: to, expectedDate: last) = payouts.last;
    String amount(Money money) => moneyText(context, money);
    String day(LocalDate date) => payoutDayText(context, date, today: today);

    var labelStyle = textTheme.labelSmall!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    // A setting of the system, [Text] does the same.
    if (MediaQuery.boldTextOf(context)) {
      labelStyle = labelStyle.copyWith(fontWeight: FontWeight.bold);
    }
    final textScaler = MediaQuery.textScalerOf(context);

    return Semantics(
      container: true,
      image: true,
      label: [
        texts.roadChart(
          amount(from.usual),
          day(first),
          amount(to.usual),
          day(last),
          amount(from.cautious),
          amount(to.cautious),
        ),
        for (final ScenarioLayer(:name, :payouts) in layers)
          if (payouts.lastOrNull?.freeBalance case Corridor(
            :final usual,
            :final cautious,
          ))
            texts.scenarioChart(
              name,
              amount(usual),
              amount(cautious),
              day(last),
            ),
      ].join(' '),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          _EndLabel(
            name: texts.roadUsual,
            amount: amount(to.usual),
            isDashed: false,
          ),
          CustomPaint(
            size: Size(
              double.infinity,
              _height + textScaler.scale(labelStyle.fontSize!) * 2,
            ),
            painter: _ChartPainter(
              points: [for (final payout in payouts) payout.freeBalance],
              layers: [
                for (final layer in layers)
                  [for (final payout in layer.payouts) payout.freeBalance],
              ],
              layerColor: AppColors.of(context).warn,
              numberStyle: LayerNumber.numberStyle(context),
              months: [
                for (final PayoutView(:expectedDate) in payouts)
                  month.format(
                    DateTime.utc(expectedDate.year, expectedDate.month),
                  ),
              ],
              colorScheme: colorScheme,
              labelStyle: labelStyle,
              textScaler: textScaler,
              textDirection: Directionality.of(context),
            ),
          ),
          _EndLabel(
            name: texts.roadCautious,
            amount: amount(to.cautious),
            isDashed: true,
          ),
        ],
      ),
    );
  }
}

/// Which line it is and where it ends.
class _EndLabel extends StatelessWidget {
  const _EndLabel({
    required this.name,
    required this.amount,
    required this.isDashed,
  });

  final String name;
  final String amount;
  final bool isDashed;

  @override
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: AppSpace.inline,
      children: [
        CustomPaint(
          size: const Size(24, 4),
          painter: _SamplePainter(colorScheme.primary, isDashed: isDashed),
        ),
        Flexible(
          child: NamedAmount(
            name: name,
            amount: amount,
            // The chart says it.
            semanticsLabel: amount,
            style: textTheme.labelSmall!.copyWith(fontWeight: FontWeight.w700),
            alignment: WrapAlignment.end,
          ),
        ),
      ],
    );
  }
}

class _SamplePainter extends CustomPainter {
  const _SamplePainter(this.color, {required this.isDashed});

  final Color color;
  final bool isDashed;

  @override
  void paint(Canvas canvas, Size size) => _drawLine(
    canvas,
    [Offset(0, size.height / 2), Offset(size.width, size.height / 2)],
    color,
    isDashed: isDashed,
  );

  @override
  bool shouldRepaint(_SamplePainter old) =>
      old.color != color || old.isDashed != isDashed;
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.points,
    required this.layers,
    required this.layerColor,
    required this.numberStyle,
    required this.months,
    required this.colorScheme,
    required this.labelStyle,
    required this.textScaler,
    required this.textDirection,
  });

  final List<Corridor> points;

  /// As many points in each, or none.
  final List<List<Corridor>> layers;
  final Color layerColor;
  final TextStyle numberStyle;
  final List<String> months;
  final ColorScheme colorScheme;
  final TextStyle labelStyle;
  final TextScaler textScaler;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final zero = _text('0', labelStyle);
    final left = zero.width + 6;
    // The marker of a shortfall at the edge is whole.
    const edge = 8.0;
    final bottom = size.height - zero.height - AppSpace.inline;

    final values = [
      0,
      for (final Corridor(:usual, :cautious) in [
        ...points,
        for (final layer in layers) ...layer,
      ]) ...[usual.minor, cautious.minor],
    ];
    final top = values.reduce(max);
    final low = values.reduce(min);
    final range = max(1, top - low);
    double x(int i) =>
        left + edge + (size.width - left - 2 * edge) * i / (points.length - 1);
    double y(int minor) => edge + (bottom - 2 * edge) * (top - minor) / range;

    List<Offset> line(List<Corridor> points, Money Function(Corridor) of) => [
      for (final (i, point) in points.indexed) Offset(x(i), y(of(point).minor)),
    ];
    final usual = line(points, (point) => point.usual);
    final cautious = line(points, (point) => point.cautious);

    canvas
      ..drawPath(
        Path()..addPolygon([...usual, ...cautious.reversed], true),
        Paint()..color = colorScheme.primaryContainer,
      )
      ..drawLine(
        Offset(left, y(0)),
        Offset(size.width, y(0)),
        Paint()..color = colorScheme.onSurfaceVariant,
      );
    zero.paint(canvas, Offset(0, y(0) - zero.height / 2));
    _drawLine(canvas, cautious, colorScheme.primary, isDashed: true);
    _drawLine(canvas, usual, colorScheme.primary);

    for (final layer in layers) {
      _drawLine(
        canvas,
        line(layer, (point) => point.cautious),
        layerColor,
        isDashed: true,
      );
      _drawLine(canvas, line(layer, (point) => point.usual), layerColor);
    }

    // Over every line, each at another payout: the lines often end at one
    // place.
    if (layers.length > 1) {
      for (final (index, layer) in layers.indexed) {
        if (layer.isEmpty) continue;

        final i = layer.length - 1 - index % layer.length;
        _drawNumber(
          canvas,
          Offset(x(i), y(layer[i].usual.minor)),
          '${index + 1}',
        );
      }
    }

    final short = points.indexWhere((point) => point.cautious.isNegative);
    if (short >= 0) {
      canvas
        ..drawCircle(cautious[short], 8, Paint()..color = colorScheme.surface)
        ..drawCircle(cautious[short], 6, Paint()..color = colorScheme.error);
    }

    _drawMonths(canvas, size, x, short);
    zero.dispose();
  }

  void _drawNumber(Canvas canvas, Offset center, String number) {
    final text = TextPainter(
      text: TextSpan(text: number, style: numberStyle),
      textDirection: textDirection,
    )..layout();
    canvas.drawCircle(
      center,
      LayerNumber.size / 2,
      Paint()..color = layerColor,
    );
    text
      ..paint(canvas, center - text.size.center(Offset.zero))
      ..dispose();
  }

  /// The most important first, as many as fit.
  void _drawMonths(
    Canvas canvas,
    Size size,
    double Function(int i) x,
    int short,
  ) {
    final last = points.length - 1;
    final taken = <Rect>[];

    for (final i in {
      if (short >= 0) short,
      0,
      last,
      last ~/ 2,
      last * 3 ~/ 4,
    }) {
      final label = _text(
        months[i],
        i == short
            ? labelStyle.copyWith(
                color: colorScheme.error,
                fontWeight: FontWeight.w700,
              )
            : labelStyle,
      );
      final start = max(
        0.0,
        min(size.width - label.width, x(i) - label.width / 2),
      );
      final place = Offset(start, size.height - label.height) & label.size;

      if (!taken.any(
        (other) => other.inflate(AppSpace.inline).overlaps(place),
      )) {
        label.paint(canvas, place.topLeft);
        taken.add(place);
      }

      label.dispose();
    }
  }

  TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: textDirection,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

void _drawLine(
  Canvas canvas,
  List<Offset> points,
  Color color, {
  bool isDashed = false,
}) {
  const dash = 5.0;
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = isDashed ? 2 : 3;
  final line = Path()..addPolygon(points, false);

  if (!isDashed) {
    canvas.drawPath(line, paint);
    return;
  }

  for (final metric in line.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += 2 * dash) {
      canvas.drawPath(metric.extractPath(at, at + dash - 1), paint);
    }
  }
}
