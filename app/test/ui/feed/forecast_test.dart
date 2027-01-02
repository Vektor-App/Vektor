import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_app/src/ui/feed/forecast_chart.dart';
import 'package:vektor_app/src/ui/feed/feed_section.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/payout/payout_screen.dart';
import 'package:vektor_app/src/ui/pill.dart';
import 'package:vektor_app/src/ui/plan/payout_setup_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/scenarios/layers_legend.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';

final _showAll = find.text('Show all\u00A012');

/// On the screen.
Rect _rectOf(SemanticsNode node) {
  var rect = node.rect;

  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }

  return rect;
}

/// A text as it is broken into lines.
List<String> linesOf(WidgetTester tester, Finder text) {
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: text, matching: find.byType(RichText)),
  );
  final plain = paragraph.text.toPlainText();
  final lines = <double, String>{};

  for (var i = 0; i < plain.length; i++) {
    final box = paragraph
        .getBoxesForSelection(TextSelection(baseOffset: i, extentOffset: i + 1))
        .firstOrNull;
    if (box == null) continue;

    lines.update(box.top, (line) => line + plain[i], ifAbsent: () => plain[i]);
  }

  return [...lines.values];
}

void main() {
  // The letters of the tests are too wide for the columns.
  setUpAll(
    () => (FontLoader(
      'Nunito',
    )..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load(),
  );

  Future<void> openFeed(
    AppHarness app, {
    FeedView Function(FeedView feed) edit = withForecast,
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    Locale locale = const Locale('en'),
  }) async {
    app.server
      ..addAccount('Card', minor: 98020)
      ..editFeed = edit;
    await app.show(
      size: size,
      textScale: textScale,
      brightness: brightness,
      locale: locale,
    );
    await app.signIn();
    await app.waitFor(find.byType(PayoutRoad));
  }

  /// The words of a screen reader at a line of the road.
  SemanticsData line(WidgetTester tester, String day) =>
      tester.getSemantics(find.text(day)).getSemanticsData();

  testApp('S-8 12 payouts with both numbers, the first one is open', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await app.tap(_showAll);

    final road = find.byType(PayoutRoad);
    for (final day in [
      'Jan 15', 'Feb 15', 'Mar 15', 'Apr 15', 'May 15', 'Jun 15', //
      'Jul 15', 'Aug 15', 'Sep 15', 'Oct 15', 'Nov 15', 'Dec 15',
    ]) {
      expect(
        find.descendant(of: road, matching: find.text(day)),
        findsOneWidget,
        reason: day,
      );
    }
    expect(find.text('Free money after each of 12 payouts'), findsOneWidget);

    // 490.20 before it, then 2,800 or 2,400 come and 2,380 go.
    expect(find.text('910.20'), findsOneWidget);
    expect(find.text('510.20'), findsOneWidget);
    expect(find.text('2,400.00 to 2,800.00'), findsOneWidget);
    expect(find.text('-880.00'), findsOneWidget);
    expect(find.text('-1,500.00'), findsOneWidget);
    expect(
      line(tester, 'Jan 15').label,
      'Jan 15, free after the payout\ncautious 510.20\nusual 910.20',
    );
    expect(find.text('Free after the payout'), findsOneWidget);
    expect(find.text('Payouts'), findsNothing);

    // On a tap the next one opens, and the first one closes.
    expect(line(tester, 'Feb 15').flagsCollection.isExpanded, Tristate.isFalse);
    await app.tap(find.text('Feb 15'));
    expect(line(tester, 'Feb 15').flagsCollection.isExpanded, Tristate.isTrue);
    expect(find.text('Mandatory payments'), findsNWidgets(2));
    await app.tap(find.text('Jan 15'));
    expect(find.text('Mandatory payments'), findsOneWidget);
  });

  group('S-8e the list is folded', () {
    /// The days of the lines, from the top.
    List<String> daysOf(WidgetTester tester) => [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byType(PayoutRoad),
          matching: find.textContaining(RegExp(r'^[A-Z][a-z]{2} 15$')),
        ),
      ))
        text.data!,
    ];

    /// Whether one line goes from the node of a payout to that of another one.
    bool isJoined(WidgetTester tester, String from, String to) {
      final road = find.byType(PayoutRoad);
      final rail = AppColors.of(tester.element(road)).rail;
      final top = tester.getCenter(find.text(from)).dy;
      final bottom = tester.getCenter(find.text(to)).dy;

      return find
          .descendant(
            of: road,
            matching: find.byWidgetPredicate(
              (widget) => widget is ColoredBox && widget.color == rail,
            ),
          )
          .evaluate()
          .map((part) => tester.getRect(find.byWidget(part.widget)))
          .any((part) => part.top <= top + 1 && part.bottom >= bottom - 1);
    }

    void expectChartOf12(WidgetTester tester) => expect(
      tester.widget<ForecastChart>(find.byType(ForecastChart)).payouts,
      hasLength(12),
    );

    const inOrder = [
      'Jan 15', 'Feb 15', 'Mar 15', 'Apr 15', 'May 15', 'Jun 15', //
      'Jul 15', 'Aug 15', 'Sep 15', 'Oct 15', 'Nov 15', 'Dec 15',
    ];

    for (final size in [const Size(390, 844), const Size(1440, 900)]) {
      testApp('a shortfall on payout 6, ${size.width.round()} wide', (
        tester,
        app,
      ) async {
        // 490.20 − 90 × 6.
        await openFeed(
          app,
          edit: (feed) => withForecast(feed, cautious: 2290),
          size: size,
        );

        expect(daysOf(tester), ['Jan 15', 'Feb 15', 'Mar 15', 'Jun 15']);
        expect(line(tester, 'Jun 15').label, contains('Short by 49.80'));
        expect(isJoined(tester, 'Feb 15', 'Mar 15'), isTrue);
        expect(isJoined(tester, 'Mar 15', 'Jun 15'), isFalse);
        expectChartOf12(tester);

        await app.tap(_showAll);
        expect(daysOf(tester), inOrder);
        expect(isJoined(tester, 'Mar 15', 'Apr 15'), isTrue);
        expect(isJoined(tester, 'May 15', 'Jun 15'), isTrue);
        expect(_showAll, findsNothing);
        expectChartOf12(tester);

        await app.tap(find.text('Show fewer'));
        expect(daysOf(tester), ['Jan 15', 'Feb 15', 'Mar 15', 'Jun 15']);
        expect(_showAll, findsOneWidget);
      });
    }

    testApp('every mark is at once at its own payout', (tester, app) async {
      await openFeed(app, edit: (feed) => withForecast(feed, cautious: 2290));

      List<double> nodes() => [
        for (final node
            in find
                .descendant(
                  of: find.byType(PayoutRoad),
                  matching: find.byType(CircleAvatar),
                )
                .evaluate())
          node.size!.width,
      ];

      Future<void> tapForOneFrame(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pump();
        await tester.tap(button);
        await tester.pump();
      }

      expect(nodes(), [12, 12, 12, 28]);
      await tapForOneFrame(_showAll);
      expect(nodes(), [12, 12, 12, 12, 12, 28, 12, 12, 12, 12, 12, 12]);
      await app.waitFor(find.text('Show fewer'));
      await tapForOneFrame(find.text('Show fewer'));
      expect(nodes(), [12, 12, 12, 28]);
    });

    testApp('a shortfall on payout 4: the line is whole', (tester, app) async {
      // 490.20 − 140 × 4.
      await openFeed(app, edit: (feed) => withForecast(feed, cautious: 2240));

      expect(daysOf(tester), inOrder.take(4));
      expect(isJoined(tester, 'Mar 15', 'Apr 15'), isTrue);
    });

    for (final (name, cautious) in [('on payout 2', 2100), ('none', 2400)]) {
      testApp('a shortfall: $name', (tester, app) async {
        await openFeed(
          app,
          edit: (feed) => withForecast(feed, cautious: cautious),
        );

        expect(daysOf(tester), inOrder.take(3));
        expect(_showAll, findsOneWidget);
        expectChartOf12(tester);
      });
    }

    testApp('a delayed payout is the first one', (tester, app) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(feed, cautious: 2290, delayed: true),
      );

      expect(daysOf(tester), ['Dec 15', 'Jan 15', 'Feb 15', 'May 15']);
      expect(line(tester, 'Dec 15').label, contains('delayed'));
      expectChartOf12(tester);

      await app.tap(_showAll);
      expect(daysOf(tester), ['Dec 15', ...inOrder.take(11)]);
    });

    for (final (count, cautious) in [(3, 2400), (4, 2240)]) {
      testApp('nothing is left out of $count: no button', (tester, app) async {
        await openFeed(
          app,
          edit: (feed) => withForecast(feed, count: count, cautious: cautious),
        );

        expect(daysOf(tester), inOrder.take(count));
        expect(find.textContaining('Show'), findsNothing);
      });
    }
  });

  testApp('AC-6 every payout shows the corridor of the income', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => withForecast(feed, usual: 2400, cautious: 1800),
    );

    expect(find.text('1,800.00 to 2,400.00'), findsOneWidget);
    await app.tap(_showAll);
    await app.tap(find.text('Dec 15'));
    expect(find.text('1,800.00 to 2,400.00'), findsNWidgets(2));
  });

  testApp('an income that is the same in both variants is one number', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => withForecast(feed, usual: 2400, cautious: 2400),
    );

    expect(find.text('2,400.00'), findsOneWidget);
    expect(find.textContaining(' to '), findsNothing);
  });

  group('a shortfall', () {
    /// 490.20, then 20 less with cautious income and 380 more with usual.
    FeedView short(FeedView feed) =>
        withForecast(feed, cautious: 2100, everyday: 1500);

    testApp('is said in words at the chart, only the first is marked', (
      tester,
      app,
    ) async {
      await openFeed(app, edit: short);

      // 490.20 − 280 × 2.
      expect(
        find.text('Short by 69.80 on Feb 15 if income is cautious'),
        findsOneWidget,
      );
      expect(find.text('Short by 69.80'), findsOneWidget);
      expect(find.textContaining('Short by'), findsNWidgets(2));
      expect(line(tester, 'Feb 15').label, contains('Short by 69.80'));

      final red = AppPalette.warmRoad.light.colorScheme.error;
      Color? colorOf(String text) =>
          tester.widget<Text>(find.text(text)).style?.color;
      expect(colorOf('-69.80'), red);
      expect(colorOf('-349.80'), isNot(red));
    });

    testApp('also with usual income', (tester, app) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(feed, usual: 1800, cautious: 1500),
      );

      expect(
        find.text('Short by 89.80 on Jan 15 even with usual income'),
        findsOneWidget,
      );
    });

    testApp('AC-7 income 0 from a date: when the money runs out', (
      tester,
      app,
    ) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(feed, cautious: 2100, zeroFrom: 9),
      );

      // 490.20 + 420 × 9 − 2,380 × 2.
      expect(find.text('The money runs out on Nov 15'), findsOneWidget);
      expect(
        find.text(
          'Income is 0 from Oct 15. '
          'If income is cautious, the first shortfall is on Feb 15.',
        ),
        findsOneWidget,
      );
      await app.tap(_showAll);
      expect(find.text('Income 0'), findsNWidgets(3));
      expect(line(tester, 'Dec 15').label, contains('Income 0'));
    });

    testApp('there is none: no red', (tester, app) async {
      await openFeed(app);

      expect(find.textContaining('Short by'), findsNothing);
      expect(find.textContaining('runs out'), findsNothing);
    });
  });

  testApp(
    'S-8e a scenario with a later shortfall does not change which payouts are '
    'shown',
    (tester, app) async {
      const id = '00000000-0000-4000-b006-000000000000';
      await openFeed(app);
      final road = find.byType(PayoutRoad);
      List<String> days() => [
        for (final text in tester.widgetList<Text>(
          find.descendant(of: road, matching: find.byType(Text)),
        ))
          if (RegExp(r'^[A-Z][a-z]{2} 15$').hasMatch(text.data ?? ''))
            text.data!,
      ];
      expect(days(), ['Jan 15', 'Feb 15', 'Mar 15']);

      app.server
        ..editFeed = ((feed) => withLayers(withForecast(feed), {
          id: (name: 'Less work', takes: 530),
        }))
        ..change();
      await app.waitFor(find.text('Less work'));

      // The payout 5 is the first short one, with usual income.
      expect(find.text('Less work: short by 59.80 on May 15'), findsOneWidget);
      expect(days(), ['Jan 15', 'Feb 15', 'Mar 15']);
      expect(_showAll, findsOneWidget);
      // What is counted from the plan is still there, in its own colours.
      expect(find.text('1,330.20'), findsOneWidget);
      expect(find.text('270.20'), findsOneWidget);
      expect(find.text('with the scenario'), findsNWidgets(3));
      expect(find.textContaining('630.20'), findsNothing);
      expect(
        find.bySemanticsLabel(
          RegExp(r'to 730\.20\. .*Less work.* -829\.80.* -5,629\.80.* Dec 15'),
        ),
        findsOneWidget,
      );

      await app.tap(_showAll);
      expect(days(), hasLength(12));
      expect(find.text('with the scenario'), findsNWidgets(12));
    },
  );

  testApp('each of two scenarios has a number, a name in the road and a '
      'switch', (tester, app) async {
    final server = app.server;
    final ids = [
      for (final name in ['Less work', 'New flat'])
        server.addScenario(name, [lessIncome()], isOn: true),
    ];
    await openFeed(app, edit: withScenarios(app));

    // In the legend and at each shown payout.
    for (final name in ['Less work', 'New flat']) {
      expect(find.text(name), findsNWidgets(1 + 3));
    }
    expect(find.text('with the scenario'), findsNothing);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    server.commandRefusal = ('busy', const {});
    await app.tap(find.bySemanticsLabel('Turn off “New flat”'));
    await app.waitFor(find.byType(RefusalBlock));
    expect(find.text('New flat'), findsNWidgets(4));

    server.commandRefusal = null;
    await app.tap(find.bySemanticsLabel('Turn off “New flat”'));
    await app.waitUntil(() => find.text('New flat').evaluate().isEmpty);
    expect(server.applied.single['payload'], {'id': ids[1], 'enabled': false});
    expect(find.byType(RefusalBlock), findsNothing);
    expect(find.text('with the scenario'), findsNWidgets(3));
  });

  testApp('"Turn off" stands with the name of its scenario', (
    tester,
    app,
  ) async {
    const long = 'Move to another city with a long name';
    for (final name in ['Less work', long]) {
      app.server.addScenario(name, [lessIncome()], isOn: true);
    }
    await openFeed(app, edit: withScenarios(app));
    Rect name(String name) => tester.getRect(
      find.descendant(of: find.byType(LayersLegend), matching: find.text(name)),
    );
    Rect turnOff(String name) =>
        tester.getRect(find.bySemanticsLabel('Turn off “$name”'));

    // By name: "Less work" is the first one.
    expect(
      turnOff('Less work').center.dy,
      moreOrLessEquals(name('Less work').center.dy, epsilon: 2),
    );
    // There is no room next to it.
    expect(turnOff(long).top, greaterThanOrEqualTo(name(long).bottom));
    expect(name(long).top, greaterThan(turnOff('Less work').bottom));
    expect(
      tester
          .getRect(
            find.descendant(
              of: find.byType(LayersLegend),
              matching: find.byType(Divider),
            ),
          )
          .center
          .dy,
      inInclusiveRange(turnOff('Less work').bottom, name(long).top),
    );
  });

  testApp('a scenario whose sums are out of range says so', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: withForecast(feed).current,
        canSpend: withForecast(feed).canSpend,
        payouts: withForecast(feed).payouts,
        layers: const [
          ScenarioLayer(
            scenarioId: '00000000-0000-4000-b006-000000000000',
            name: 'Lottery',
            payouts: [],
          ),
        ],
      ),
    );

    expect(find.textContaining('Lottery'), findsNWidgets(2));
    expect(find.text('with the scenario'), findsNothing);
    expect(find.text('Turn off'), findsOneWidget);
  });

  testApp('the chart says its numbers to a screen reader', (tester, app) async {
    await openFeed(app);

    expect(
      find.bySemanticsLabel(
        'Chart. With usual income from 910.20 on Jan 15 to 5,530.20 on Dec 15. '
        'With cautious income from 510.20 to 730.20.',
      ),
      findsOneWidget,
    );
    // They are at the ends of the lines too.
    for (final amount in ['5,530.20', '730.20']) {
      expect(
        find.descendant(
          of: find.byType(ForecastChart),
          matching: find.text(amount),
        ),
        findsOneWidget,
      );
    }
  });

  testWidgets('says that it does not have the records that are not sent', (
    tester,
  ) async {
    final payouts = withForecast(emptyFeed).payouts;

    for (final isProvisional in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.warmRoad.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: ForecastChart(
              payouts: payouts,
              today: LocalDate(2026, 12, 24),
              isProvisional: isProvisional,
              onSetLine: null,
            ),
          ),
        ),
      );

      expect(
        find.text(
          'The forecast does not have the records that are not sent yet.',
        ),
        isProvisional ? findsOneWidget : findsNothing,
      );
    }
  });

  testApp('with an unsent record the forecast stays and still adds up', (
    tester,
    app,
  ) async {
    const note =
        'The forecast does not have the records that are not sent yet.';
    await openFeed(app);
    expect(find.text(note), findsNothing);

    await app.goOffline();
    await app.act(() async {
      final data = app.session.data;
      await data.record(
        RecordTransaction(
          data.newCommandId(),
          accountId: app.server.accounts.keys.first,
          amount: euros(-30),
          occurredAt: app.clock.now(),
          intent: EntryIntent.everyday,
        ),
      );
    });

    await app.waitFor(find.text('950.20 until payout'));
    expect(find.text(note), findsOneWidget);
    expect(find.text('910.20'), findsOneWidget);
    await app.tap(find.text('What it is made of').last);
    await app.waitFor(find.byType(PayoutScreen));
    // 490.20 + 2,800 − 2,380.
    expect(find.text(note), findsOneWidget);
    expect(find.text('Free before'), findsOneWidget);
    expect(find.text('490.20'), findsNWidgets(2));
    expect(find.text('You can spend before it'), findsNothing);
    expect(find.text('910.20'), findsOneWidget);
  });

  testApp('a delayed payout is marked', (tester, app) async {
    await openFeed(app, edit: (feed) => withForecast(feed, delayed: true));

    expect(find.text('delayed'), findsOneWidget);
    expect(line(tester, 'Dec 15').label, contains('delayed'));

    // Its page says it, that of the next one does not.
    for (final (index, isDelayed) in [(0, true), (1, false)]) {
      if (index > 0) await app.tap(find.text('Jan 15'));
      await app.tap(
        find
            .descendant(
              of: find.byType(PayoutRoad),
              matching: find.text('What it is made of'),
            )
            .at(index),
      );
      await app.waitFor(find.byType(PayoutScreen));
      expect(find.text('Delayed'), isDelayed ? findsOneWidget : findsNothing);
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
    }
  });

  testApp('few payouts: a line needs two of them', (tester, app) async {
    await openFeed(app, edit: (feed) => withForecast(feed, count: 1));

    expect(find.text('Free money after the next payout'), findsOneWidget);
    expect(find.text('usual'), findsOneWidget);
    expect(find.text('Jan 15'), findsOneWidget);
  });

  testApp('without a forecast the feed leads to the payouts', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 98020);
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Set up payouts to see the forecast'));
    expect(find.byType(PayoutRoad), findsNothing);
    expect(find.byType(ForecastChart), findsNothing);

    await app.tap(find.text('Set up payouts'));

    await app.waitFor(find.byType(PayoutSetupScreen));
    await app.waitFor(find.text('Payout day'));
  });

  testApp('a wide window has several columns, a narrow one has one', (
    tester,
    app,
  ) async {
    await openFeed(app, size: const Size(1440, 900));
    double left(Type type) => tester.getTopLeft(find.byType(type)).dx;

    expect(left(ForecastChart), greaterThan(left(CanSpendBlock) + 366));
    expect(left(PayoutRoad), greaterThan(left(ForecastChart)));

    tester.view.physicalSize = const Size(900, 700);
    await tester.pump();
    expect(left(ForecastChart), left(CanSpendBlock));
  });

  testApp('in a wide window the columns are read one after another', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final name in ['Cash', 'Joint', 'Spare', 'Travel']) {
      app.server.addAccount(name, minor: 100);
    }
    // Each old balance has a button.
    await openFeed(
      app,
      size: const Size(1440, 1600),
      edit: (feed) {
        final FeedView(:rev, :computedFor, :current, :canSpend, :payouts) =
            withForecast(feed);

        return FeedView(
          rev: rev,
          computedFor: computedFor,
          current: CurrentPeriodView(
            kind: current.kind,
            start: current.start,
            balances: [
              for (final BalanceView(:accountId, :available, :source, :holds)
                  in current.balances)
                BalanceView(
                  accountId: accountId,
                  available: available,
                  source: source,
                  asOf: DateTime.utc(2026, 12, 10),
                  holds: holds,
                ),
            ],
          ),
          canSpend: canSpend,
          payouts: payouts,
        );
      },
    );
    await app.tap(_showAll);
    // In the second column.
    final left = tester.getTopLeft(find.byType(PayoutRoad)).dx;
    bool isRight(double x) => x > left - 0.01;
    final feed = tester.getRect(find.byType(FeedSection));

    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        if (find.semantics
                .byPredicate((other) => other.id == node.id)
                .evaluate()
                .isNotEmpty &&
            _rectOf(node).left > feed.left)
          isRight(_rectOf(node).left),
    ];
    expect(read, containsAll([true, false]));
    expect(read, [...read.where((it) => !it), ...read.where((it) => it)]);

    final reached = <bool>[];
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.rect;
      if (focused.left > feed.left) reached.add(isRight(focused.left));
    }
    // Round once, from the first one of the left column.
    final first = reached.indexOf(false);
    final right = reached.indexOf(true, first);
    final next = reached.indexOf(false, right);
    expect(right - first, greaterThan(5));
    expect(next < 0 ? reached.length - right : next - right, greaterThan(12));
    semantics.dispose();
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('"delayed" is whole on a small phone in a large font: $language', (
      tester,
      app,
    ) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(feed, delayed: true),
        size: const Size(320, 568),
        textScale: 2,
        locale: Locale(language),
      );

      final label = find.descendant(
        of: find.descendant(
          of: find.byType(PayoutRoad),
          matching: find.byType(Pill),
        ),
        matching: find.byType(RichText),
      );
      final text = tester.renderObject<RenderParagraph>(label);
      expect(text.didExceedMaxLines, isFalse);
      expect(
        tester.getRect(label).right,
        lessThanOrEqualTo(tester.getRect(find.byType(PayoutRoad)).right),
      );
    });
  }

  testApp('a payout opens its page', (tester, app) async {
    await openFeed(app);

    await app.tap(find.text('What it is made of').last);

    await app.waitFor(find.byType(PayoutScreen));
    expect(find.text('Payout on Jan 15'), findsOneWidget);
    expect(find.text('Until Feb 14'), findsOneWidget);
  });

  testApp('the cards of a payout stand side by side in a wide window', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      size: const Size(1920, 1080),
      edit: (feed) => withForecast(feed, delayed: true),
    );
    await app.tap(find.text('What it is made of').last);
    await app.waitFor(find.byType(PayoutScreen));

    Rect rectOf(String text) => tester.getRect(blockOf(find.text(text)));
    final cards = [
      for (final text in ['Expected income', 'Goes out', 'Free after'])
        rectOf(text),
    ];
    for (final (index, card) in cards.indexed) {
      expect(card.width, closeTo((1920 - 2 * 12 - 2 * 8) / 3, 0.01));
      if (index > 0) {
        expect(card.left, closeTo(cards[index - 1].right + 8, 0.01));
      }
    }

    // The warning is with its card, and the other ones begin at the top.
    final warning = rectOf('Delayed');
    expect(warning.left, closeTo(cards.first.left, 0.01));
    expect(warning.bottom, closeTo(cards.first.top - 8, 0.01));
    expect(cards[1].top, closeTo(warning.top, 0.01));
    expect(cards[2].top, closeTo(warning.top, 0.01));
  });

  for (final (name, language, size, textScale, brightness) in [
    ('a small phone', 'ru', const Size(320, 568), 1.0, Brightness.light),
    (
      'a small phone, a large font',
      'ru',
      const Size(320, 568),
      2.0,
      Brightness.dark,
    ),
    (
      'a small phone, a large font, Ukrainian',
      'uk',
      const Size(320, 568),
      2.0,
      Brightness.dark,
    ),
    (
      'a large font, English',
      'en',
      const Size(390, 844),
      2.0,
      Brightness.light,
    ),
    ('a wide window', 'ru', const Size(1440, 900), 1.0, Brightness.dark),
  ]) {
    testApp('the road and a payout fit: $name', (tester, app) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(feed, cautious: 2100, zeroFrom: 9),
        size: size,
        textScale: textScale,
        brightness: brightness,
        locale: Locale(language),
      );

      // An overflow fails the test by itself.
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        expect(brokenWords(tester), isEmpty);
      }

      final texts = lookupAppLocalizations(Locale(language));
      await check();
      await tester.ensureVisible(find.byType(PayoutRoad));
      await tester.pump();
      await check();
      final showAll = find.text(texts.payoutsShowAll(12));
      expect(
        linesOf(tester, showAll).last,
        matches(RegExp(r'\p{L}\s12$', unicode: true)),
      );
      await app.tap(showAll);
      await check();
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(PayoutRoad),
          matching: find.byType(RichText),
        ),
      )) {
        expect(text.didExceedMaxLines, isFalse);
      }

      await app.tap(find.text(texts.feedMadeOf).last);
      await app.waitFor(find.byType(PayoutScreen));
      await check();
    });
  }

  testApp('the longest amounts fit on the smallest phone', (tester, app) async {
    await openFeed(
      app,
      edit: (feed) => withForecast(
        feed,
        canSpend: 50000000000000,
        usual: 900000000000,
        cautious: 700000000000,
        rent: 600000000000,
      ),
      size: const Size(320, 568),
      textScale: 2,
      locale: const Locale('ru'),
    );

    expect(brokenWords(tester), isEmpty);

    await app.tap(find.text('Из чего складывается').last);
    await app.waitFor(find.byType(PayoutScreen));
    expect(brokenWords(tester), isEmpty);
  });

  for (final language in ['en', 'ru', 'uk']) {
    testApp('hundreds of millions stand in one line: $language', (
      tester,
      app,
    ) async {
      await openFeed(
        app,
        edit: (feed) => withForecast(
          feed,
          canSpend: 987654321.25,
          usual: 888888888.5,
          cautious: 1,
        ),
        size: const Size(320, 568),
        textScale: 2,
        locale: Locale(language),
      );

      expect(brokenWords(tester), isEmpty);
    });
  }
}
