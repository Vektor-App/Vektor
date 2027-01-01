import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/day_grid.dart';
import 'package:vektor_app/src/ui/plan/schedule_screen.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'plan_support.dart';

const _short = 'In a shorter month, its last day.';

/// The payouts are on the 15th.
void main() {
  final grid = find.byType(DayGrid);

  /// The form of the payout day.
  Future<void> openSchedule(
    AppHarness app, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Locale locale = const Locale('en'),
  }) async {
    await openPlan(app, size: size, textScale: textScale, locale: locale);
    await app.tap(find.text(lookupAppLocalizations(locale).payoutDay));
    await app.waitFor(find.byType(ScheduleScreen));
  }

  Future<void> openPayment(
    AppHarness app, {
    Size size = const Size(390, 844),
  }) async {
    await openPlan(app, size: size);
    await app.tap(find.text('Add a payment'));
    await app.waitFor(find.text('New payment'));
  }

  Future<void> openGrid(AppHarness app, String label) async {
    await app.tap(choiceOf(label));
    await app.tester.pumpAndSettle();
  }

  /// The numbers of the open grid, row by row.
  List<List<int>> rows(WidgetTester tester) {
    final numbers = find.descendant(of: grid, matching: find.byType(Text));
    final byTop = <double, List<int>>{};
    for (final element in numbers.evaluate()) {
      final number = find.byWidget(element.widget);
      byTop
          .putIfAbsent(tester.getCenter(number).dy, () => [])
          .add(int.parse((element.widget as Text).data!));
    }

    return byTop.values.toList();
  }

  List<List<int>> month(int days) => [
    for (var first = 1; first <= days; first += 7)
      [for (var day = first; day < first + 7 && day <= days; day++) day],
  ];

  Future<void> close(WidgetTester tester) async {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(grid, findsNothing);
  }

  testApp('S-4i: the payout day is chosen with one tap', (tester, app) async {
    await openSchedule(app);
    await openGrid(app, 'Payout day');
    expect(rows(tester), month(31));

    await close(tester);
    expect(find.text('the 15th'), findsOneWidget);
    await openGrid(app, 'Payout day');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(grid, findsNothing);
    expect(find.byType(ScheduleScreen), findsOneWidget);
    expect(find.text('the 15th'), findsOneWidget);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);

    await openGrid(app, 'Payout day');
    await app.tap(dayOf(20));
    await tester.pumpAndSettle();
    expect(grid, findsNothing);
    expect(find.text('the 20th'), findsOneWidget);
    expect(find.text(_short), findsNothing);

    await chooseDay(app, 'Payout day', 31);
    expect(find.text('the 31st'), findsOneWidget);
    expect(find.text(_short), findsOneWidget);
  });

  for (final (width, textScale, isAtField) in [
    (799.0, 1.0, false),
    (800.0, 1.0, true),
    // The width grows with the letters.
    (1599.0, 2.0, false),
    (1600.0, 2.0, true),
  ]) {
    testApp('S-4i: the place of the grid, $width wide, letters × $textScale', (
      tester,
      app,
    ) async {
      await openSchedule(app, size: Size(width, 900), textScale: textScale);
      await app.tap(choiceOf('Payout day'));
      await tester.pumpAndSettle();
      final field = tester.getRect(choiceOf('Payout day'));
      final panel = tester.getRect(grid);

      if (isAtField) {
        expect(panel.left, field.left);
        expect(panel.top, inInclusiveRange(field.bottom, field.bottom + 12));
        expect(panel.bottom, lessThan(900));
      } else {
        expect(panel.bottom, 900);
        expect(panel.center.dx, width / 2);
      }
    });
  }

  testApp('S-4i: above the field when there is no room under it', (
    tester,
    app,
  ) async {
    await openPayment(app, size: const Size(800, 844));
    final bottom = tester.getRect(choiceOf('Day')).bottom;
    tester.view.physicalSize = Size(800, bottom + 100);
    await tester.pumpAndSettle();
    // Not [openGrid]: it would scroll the field to the top.
    await tester.tap(choiceOf('Day'));
    await tester.pumpAndSettle();

    final field = tester.getRect(choiceOf('Day'));
    final panel = tester.getRect(grid);
    expect(panel.top, greaterThanOrEqualTo(0));
    expect(panel.bottom, lessThanOrEqualTo(tester.view.physicalSize.height));
    expect(panel.bottom, lessThanOrEqualTo(field.top));
  });

  testApp('S-4i: the panel closes when the window changes its size', (
    tester,
    app,
  ) async {
    await openSchedule(app, size: const Size(1440, 900));

    for (final width in [900.0, 1440.0, 390.0]) {
      await openGrid(app, 'Payout day');
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      expect(grid, findsNothing);
      expect(find.byType(ScheduleScreen), findsOneWidget);
      expect(find.text('the 15th'), findsOneWidget);
    }
  });

  testApp('S-4i: a low screen shows that there are more days', (
    tester,
    app,
  ) async {
    await openSchedule(app, size: const Size(640, 360), textScale: 2);
    await openGrid(app, 'Payout day');

    expect(tester.getRect(grid).top, greaterThanOrEqualTo(44));
    bool isCut(int day) {
      final Rect(:top, :bottom) = tester.getRect(dayOf(day));
      return top < 360 && bottom > 360;
    }

    expect([for (var day = 1; day <= 31; day++) day].where(isCut), [
      for (var day = 15; day <= 21; day++) day,
    ]);

    await tester.tapAt(const Offset(320, 40));
    await tester.pumpAndSettle();
    expect(grid, findsNothing);
    expect(find.text('the 15th'), findsOneWidget);

    await chooseDay(app, 'Payout day', 31);
    expect(find.text('the 31st'), findsOneWidget);
  });

  testApp('S-4i: a yearly payment has the days of its month', (
    tester,
    app,
  ) async {
    await openPayment(app);
    await app.tap(find.text('Once a year'));
    await openGrid(app, 'Day');
    expect(rows(tester), month(31));
    await app.tap(dayOf(31));
    await tester.pumpAndSettle();
    expect(find.text('the 31st'), findsOneWidget);

    await choose(app, 'Month', 'April');
    expect(find.text('the 30th'), findsOneWidget);
    await openGrid(app, 'Day');
    expect(rows(tester), month(30));
    await close(tester);

    await choose(app, 'Month', 'February');
    expect(find.text('the 29th'), findsOneWidget);
    // One month has it, so there is no shorter one.
    expect(find.text(_short), findsNothing);
    await openGrid(app, 'Day');
    expect(rows(tester), month(29));
    await app.tap(dayOf(10));
    await tester.pumpAndSettle();

    await choose(app, 'Month', 'March');
    expect(find.text('the 10th'), findsOneWidget);
  });

  testApp('S-4i: once a year again, the day is one of its month', (
    tester,
    app,
  ) async {
    await openPayment(app);
    await app.tap(find.text('Once a year'));
    await choose(app, 'Month', 'April');
    await app.tap(find.text('Every period'));
    await chooseDay(app, 'Day', 31);
    await app.tap(find.text('Once a year'));
    expect(find.text('April'), findsOneWidget);
    expect(find.text('the 30th'), findsOneWidget);
  });

  testApp('S-4i: a payment of every period has the same grid', (
    tester,
    app,
  ) async {
    await openPayment(app);
    await openGrid(app, 'Day');
    expect(rows(tester), month(31));
    await app.tap(dayOf(31));
    await tester.pumpAndSettle();
    expect(find.textContaining(_short), findsOneWidget);
  });

  testApp('S-4i: a certain date is chosen in the calendar', (
    tester,
    app,
  ) async {
    await openPayment(app);
    await app.tap(find.text('On certain dates'));
    await tester.pump();
    await app.tap(find.text('Add a date'));
    await tester.pumpAndSettle();

    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(grid, findsNothing);
  });

  testApp('S-4i: the arrows move in the grid and Enter chooses', (
    tester,
    app,
  ) async {
    await openSchedule(app);
    Focus.of(tester.element(find.text('the 15th'))).requestFocus();
    await tester.pump();
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    await press(LogicalKeyboardKey.enter);
    expect(grid, findsOneWidget);

    // From the chosen 15th to the 23rd, and back to the 22nd.
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.arrowLeft);
    await press(LogicalKeyboardKey.arrowUp);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.enter);

    expect(grid, findsNothing);
    expect(find.text('the 22nd'), findsOneWidget);
  });

  testApp('S-4i: the focus stays at the edges of the grid', (
    tester,
    app,
  ) async {
    await openSchedule(app);
    await openGrid(app, 'Payout day');

    for (final (day, key) in [
      (31, LogicalKeyboardKey.arrowRight),
      (31, LogicalKeyboardKey.arrowDown),
      (28, LogicalKeyboardKey.arrowDown),
      (14, LogicalKeyboardKey.arrowRight),
      (15, LogicalKeyboardKey.arrowLeft),
      (3, LogicalKeyboardKey.arrowUp),
    ]) {
      final node = Focus.of(tester.element(dayOf(day)))..requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue, reason: '$day, ${key.keyLabel}');
    }
  });

  for (final width in [390.0, 1440.0]) {
    testApp('S-4i: a screen reader says that the grid opens, $width wide', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      await openSchedule(app, size: Size(width, 900));
      await openGrid(app, 'Payout day');

      expect(
        find.semantics.byPredicate(
          (node) =>
              node.label == 'Dialog' &&
              node.flagsCollection.scopesRoute &&
              node.flagsCollection.namesRoute,
        ),
        findsOne,
      );
      semantics.dispose();
    });
  }

  for (final (language, label) in [
    ('en', '20th'),
    ('ru', '20 число'),
    ('uk', '20 число'),
  ]) {
    testApp('S-4i: a screen reader says the day, $language', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      final locale = Locale(language);
      await openSchedule(app, locale: locale);
      await openGrid(app, lookupAppLocalizations(locale).payoutDay);

      expect(
        tester.getSemantics(dayOf(20)),
        isSemantics(
          label: label,
          isButton: true,
          isSelected: false,
          hasTapAction: true,
        ),
      );
      expect(tester.getSemantics(dayOf(15)), isSemantics(isSelected: true));
      semantics.dispose();
    });
  }

  for (final (width, textScale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 2.0)]) {
    testApp('S-4i: a number is 44 × 44, $width wide, letters × $textScale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openSchedule(app, size: Size(width, 640), textScale: textScale);
      await openGrid(app, 'Payout day');

      expect(rows(tester), month(31));
      for (var day = 1; day <= 31; day++) {
        final size = tester.getSize(
          find.ancestor(of: dayOf(day), matching: find.byType(TextButton)),
        );
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
        final number = tester.getRect(dayOf(day));
        // Apart from the next one and from the edge of the fill.
        expect(number.width, lessThanOrEqualTo(size.width - 16));
        // One size for all of them.
        expect(number.height, closeTo(tester.getRect(dayOf(1)).height, 1));
      }
    });
  }

  for (final brightness in Brightness.values) {
    testApp('S-4i: the chosen day has the accent, ${brightness.name}', (
      tester,
      app,
    ) async {
      await openPlan(app, brightness: brightness);
      await app.tap(find.text('Payout day'));
      await app.waitFor(find.byType(ScheduleScreen));
      await openGrid(app, 'Payout day');

      Color? fill(int day) => tester
          .widget<Material>(
            find
                .ancestor(of: dayOf(day), matching: find.byType(Material))
                .first,
          )
          .color;
      final ColorScheme(:primary) = Theme.of(tester.element(grid)).colorScheme;
      expect(fill(15), primary);
      expect(fill(16), isNot(primary));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
