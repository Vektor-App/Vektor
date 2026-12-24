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
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';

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

  testApp('AC-6 every payout shows the corridor of the income', (
    tester,
    app,
  ) async {
    await openFeed(
      app,
      edit: (feed) => withForecast(feed, usual: 2400, cautious: 1800),
    );

    expect(find.text('1,800.00 to 2,400.00'), findsOneWidget);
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

      final red = lightTheme.colorScheme.error;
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
      expect(find.text('Income 0'), findsNWidgets(3));
      expect(line(tester, 'Dec 15').label, contains('Income 0'));
    });

    testApp('there is none: no red', (tester, app) async {
      await openFeed(app);

      expect(find.textContaining('Short by'), findsNothing);
      expect(find.textContaining('runs out'), findsNothing);
    });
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

  testApp('the forecast says that it is most likely overstated', (
    tester,
    app,
  ) async {
    await openFeed(app);

    expect(
      find.text(
        'Forecast without a contingency reserve, most likely overstated',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Yearly events, savings and debts are not subtracted yet.'),
      findsOneWidget,
    );
  });

  testWidgets('says that it does not have the records that are not sent', (
    tester,
  ) async {
    final payouts = withForecast(emptyFeed).payouts;

    for (final isProvisional in [false, true]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: ForecastChart(
              payouts: payouts,
              today: LocalDate(2026, 12, 24),
              isProvisional: isProvisional,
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

  testApp('a wide window has two columns, a narrow one has one', (
    tester,
    app,
  ) async {
    await openFeed(app, size: const Size(1440, 900));
    double left(Type type) => tester.getTopLeft(find.byType(type)).dx;

    expect(left(ForecastChart), greaterThan(left(CanSpendBlock) + 390));
    expect(left(PayoutRoad), left(ForecastChart));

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
    bool isRight(double x) =>
        x >= tester.getTopLeft(find.byType(ForecastChart)).dx;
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

  for (final language in ['ru', 'en']) {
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

      await check();
      await tester.ensureVisible(find.byType(PayoutRoad));
      await tester.pump();
      await check();
      for (final text in tester.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(PayoutRoad),
          matching: find.byType(RichText),
        ),
      )) {
        expect(text.didExceedMaxLines, isFalse);
      }

      final details = language == 'ru'
          ? 'Из чего складывается'
          : 'What it is made of';
      await app.tap(find.text(details).last);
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

  for (final language in ['ru', 'en']) {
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
