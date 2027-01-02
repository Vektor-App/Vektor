import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/feed/forecast_chart.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/payout/corridor_line.dart';
import 'package:vektor_app/src/ui/payout/payout_screen.dart';

import '../../support/app_harness.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';

/// A file of its own, without the real letters: the guideline takes the most
/// frequent dark colour for that of the text, and in thin letters that can be
/// the shade of an edge, which depends on the system. It looks only at texts
/// that a screen reader gets under the words that are drawn, so the labels of
/// the chart and the amounts of the road have a test of their own.
void main() {
  /// The colour in which the text is drawn.
  Color colorOf(WidgetTester tester, Finder text) {
    final paragraph = tester.renderObject<RenderParagraph>(
      find.descendant(of: text, matching: find.byType(RichText)),
    );

    return paragraph.text.style!.color!;
  }

  for (final brightness in Brightness.values) {
    testApp('chart labels and amounts of the road: ${brightness.name}', (
      tester,
      app,
    ) async {
      app.server
        ..addAccount('Card', minor: 98020)
        ..editFeed = (feed) => withForecast(feed, cautious: 2100);
      await app.show(brightness: brightness);
      await app.signIn();
      await app.waitFor(find.byType(PayoutRoad));
      await app.tap(find.text('Show all\u00A012'));
      final theme = Theme.of(tester.element(find.byType(PayoutRoad)));
      final background = theme.scaffoldBackgroundColor;
      final surface = theme.colorScheme.surface;

      final chart = find.byType(ForecastChart);
      final road = find.byType(PayoutRoad);
      final amounts = find.descendant(
        of: road,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              RegExp(r'^-?[\d,]+\.\d\d$').hasMatch(widget.data ?? ''),
        ),
      );
      // Two for each of 12 payouts, and what goes out of the open one.
      expect(amounts, findsNWidgets(12 * 2 + 2));
      final labels = find.descendant(
        of: find.descendant(of: chart, matching: find.byType(NamedAmount)),
        matching: find.byType(Text),
      );
      // The name and the amount of each line.
      expect(labels, findsNWidgets(4));
      // The axes are not widgets.
      final dynamic axes = tester
          .widgetList<CustomPaint>(
            find.descendant(of: chart, matching: find.byType(CustomPaint)),
          )
          .map((paint) => paint.painter)
          .singleWhere((painter) => '$painter'.contains('_ChartPainter'));

      final colors = [
        for (final (texts, behind) in [
          (amounts, surface),
          (amounts, background),
          (labels, surface),
        ])
          for (var i = 0; i < texts.evaluate().length; i++)
            (colorOf(tester, texts.at(i)), behind),
        // ignore: avoid_dynamic_calls
        ((axes.labelStyle as TextStyle).color!, surface),
        // The month of the shortfall.
        // ignore: avoid_dynamic_calls
        ((axes.colorScheme as ColorScheme).error, surface),
      ];
      for (final (color, behind) in colors) {
        expect(
          contrastOf(color, behind),
          greaterThanOrEqualTo(4.5),
          reason: '$color on $behind',
        );
      }
    });
  }

  for (final (language, size, textScale, brightness) in [
    ('ru', const Size(320, 568), 1.0, Brightness.light),
    ('ru', const Size(320, 568), 2.0, Brightness.dark),
    ('en', const Size(390, 844), 2.0, Brightness.light),
    ('ru', const Size(1440, 900), 1.0, Brightness.dark),
  ]) {
    testApp('the forecast can be read: $language, '
        '${size.width.round()}, x$textScale, ${brightness.name}', (
      tester,
      app,
    ) async {
      app.server
        ..addAccount('Card', minor: 98020)
        ..editFeed = (feed) => withLayers(
          withForecast(feed, cautious: 2100, zeroFrom: 9),
          {'00000000-0000-4000-b006-000000000000': (name: 'Flat', takes: 500)},
        );
      await app.show(
        size: size,
        textScale: textScale,
        brightness: brightness,
        locale: Locale(language),
      );
      await app.signIn();
      await app.waitFor(find.byType(PayoutRoad));
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await tester.ensureVisible(find.byType(PayoutRoad));
      await tester.pump();
      await expectLater(tester, meetsGuideline(textContrastGuideline));

      await app.tap(
        find
            .text(
              language == 'ru' ? 'Из чего складывается' : 'What it is made of',
            )
            .last,
      );
      await app.waitFor(find.byType(PayoutScreen));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
