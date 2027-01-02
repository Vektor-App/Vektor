import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/card_columns.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_app/src/ui/templates/statement_template_screen.dart';
import 'package:vektor_app/src/ui/templates/statement_trial_card.dart';

import '../support/app_harness.dart';
import '../support/wide.dart';
import 'entry/entry_support.dart' show openFeed;
import 'import/statement_support.dart';
import 'templates/templates_support.dart';

Matcher near(num value) => closeTo(value, 0.01);

/// S-34f, AC-207. What a form does is in `screen_layout_test.dart`; `waitFor`
/// looks at every screen of every test on a wide window.
void main() {
  /// Shows the window again, [width] wide.
  Future<void> resize(WidgetTester tester, double width, [double? height]) {
    tester.view.physicalSize = Size(width, height ?? 1080);

    return tester.pumpAndSettle();
  }

  /// How many [lines] stand in each block, by the place of the block.
  Map<double, int> blocksIn(WidgetTester tester, Finder lines) => {
    for (final element in find.byType(CardColumns).evaluate())
      tester
          .getTopLeft(find.byElementPredicate((other) => other == element))
          .dy: find
          .descendant(
            of: find.byElementPredicate((other) => other == element),
            matching: lines,
          )
          .evaluate()
          .length,
  };

  Set<double> leftsOf(WidgetTester tester, Finder finder) => {
    for (final element in finder.evaluate())
      (element.renderObject! as RenderBox)
          .localToGlobal(Offset.zero)
          .dx
          .roundToDouble(),
  };

  /// What a screen reader says, in its order.
  List<String> readOut(WidgetTester tester) => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.getSemanticsData().label case final label when label.isNotEmpty)
        label,
  ];

  /// What the Tab key goes through.
  Future<List<String>> tabThrough(WidgetTester tester, int count) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();

    final reached = <String>[];
    for (var i = 0; i < count; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus!.context! as Element;
      reached.add(
        find
            .descendant(
              of: find.byElementPredicate((element) => element == focused),
              matching: find.byType(RichText),
            )
            .evaluate()
            .map((text) => (text.widget as RichText).text.toPlainText())
            .join(' '),
      );
    }

    return reached;
  }

  /// The history of an account that has so many transactions a day.
  Future<void> openHistory(AppHarness app, List<int> days) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    var minor = 0;
    for (final (index, count) in days.indexed) {
      final day = DateTime.utc(
        2026,
        12,
        23 - index,
      ).toIso8601String().substring(0, 10);
      for (var i = 0; i < count; i++) {
        app.server.addTransaction(
          card,
          -100 - ++minor,
          at: '${day}T09:00:00Z',
          on: day,
        );
      }
    }
    app.server.change();
    await app.tap(find.text('Card').last);
    await app.waitFor(find.byType(TransactionLine));
    await app.waitUntil(() => find.text('Dec 23').evaluate().isNotEmpty);
  }

  final lines = find.byType(TransactionLine);

  testApp('S-34f: a history of 250 lines has whole days in a block', (
    tester,
    app,
  ) async {
    await openHistory(app, [60, 60, for (var i = 0; i < 26; i++) 5]);

    // On a phone the second block is far below the edge: it is not built.
    expect(blocksIn(tester, lines).values, [120]);

    await resize(tester, 1920);
    // The second day is longer than a block, and is not divided.
    final seen = <int>[];
    for (var i = 0; i < 20 && seen.length < 3; i++) {
      final blocks = blocksIn(tester, lines);
      for (final count in blocks.values) {
        if (!seen.contains(count)) seen.add(count);
      }
      final tops = blocks.keys.toList();
      if (tops case [final first, final second, ...]) {
        final block = find.byType(CardColumns).first;
        expect(second, near(first + tester.getSize(block).height + 8));
      }

      await tester.drag(find.byType(Scrollable), const Offset(0, -600));
      await tester.pump();
    }
    expect(seen, [120, 100, 30]);
    expect(wideProblems(tester), isEmpty);
  });

  testApp('S-34f: the next block begins in the first column', (
    tester,
    app,
  ) async {
    await openHistory(app, [for (var i = 0; i < 50; i++) 5]);
    await resize(tester, 1920, 6000);

    // The first one begins with the balance.
    final blocks = find.byType(CardColumns).evaluate().skip(1);
    expect(blocks, hasLength(2));
    for (final element in blocks) {
      final block = find.byElementPredicate((other) => other == element);
      final inBlock = find.descendant(of: block, matching: lines);
      final first = tester.getRect(inBlock.first);

      expect(first.left, near(12 + 16 - AppCard.rowPadding));
      expect(first.top - tester.getTopLeft(block).dy, lessThan(60));
      expect(leftsOf(tester, inBlock), hasLength(4));
    }
  });

  testApp('S-34f: the widths of the window', (tester, app) async {
    await openHistory(app, [for (var i = 0; i < 20; i++) 2]);

    for (final (width, columns) in const [
      (799.0, 1),
      (800.0, 2),
      (1199.0, 2),
      (1200.0, 3),
      (1599.0, 3),
      (1600.0, 4),
      (1920.0, 4),
    ]) {
      await resize(tester, width);

      final days = find.byType(AppCard);
      final reason = '$width wide';
      expect(leftsOf(tester, days), hasLength(columns), reason: reason);
      expect(
        tester.getSize(days.first).width,
        greaterThanOrEqualTo(366),
        reason: reason,
      );
      expect(wideProblems(tester), isEmpty, reason: reason);
      // It scrolls as a whole, from edge to edge.
      expect(
        tester.getSize(find.byType(Scrollable)),
        Size(width, 1080),
        reason: reason,
      );
    }
  });

  testApp('S-34f: a history is read and gone through like on a phone', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    // In the second block the days of two columns stand in rows.
    await openHistory(app, [100, 2, 2, 2, 2, 2, 2, 2, 2]);
    await resize(tester, 390, 20000);
    final said = readOut(tester);
    final reached = await tabThrough(tester, 118);
    expect(said, hasLength(greaterThan(118)));

    await resize(tester, 1920, 20000);

    expect(leftsOf(tester, find.byType(AppCard)), hasLength(4));
    expect(readOut(tester), said);
    expect(await tabThrough(tester, 118), reached);
    semantics.dispose();
  });

  testApp('S-34f: the lines of an import have 100 in a block', (
    tester,
    app,
  ) async {
    app.server
      ..addAccount('Card')
      ..addTemplate(table);
    await openStatement(app, size: const Size(1920, 6000));
    await choose(
      app,
      csv([for (var i = 1; i <= 250; i++) '2026-12-01;Shop $i;-$i.00']),
      find.text('Check the statement'),
    );
    for (final more in [100, 100, 42]) {
      await app.tap(find.text('Show $more more'));
    }

    final shops = find.textContaining(RegExp(r'^Shop \d+$'));
    expect(blocksIn(tester, shops).values.where((count) => count > 0), [
      100,
      100,
      50,
    ]);
    expect(leftsOf(tester, shops), hasLength(4));
    // The next one, and the first ones of the next blocks.
    final first = tester.getTopLeft(find.text('Shop 1')).dx;
    for (final shop in ['Shop 2', 'Shop 101', 'Shop 201']) {
      expect(tester.getTopLeft(find.text(shop)).dx, near(first), reason: shop);
    }
    expect(wideProblems(tester), isEmpty);

    // One after another, and the button after all of them.
    await resize(tester, 800, 1080);
    expect(leftsOf(tester, shops), hasLength(2));
    await resize(tester, 799, 1080);
    expect(leftsOf(tester, shops), hasLength(1));
    await tester.scrollUntilVisible(find.text('Import'), 2000);
    await tester.pumpAndSettle();
    expect(find.text('Import').hitTestable(), findsOneWidget);
  });

  testApp('S-34f: the currencies go down a column, then to the next one', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    await app.show();
    await app.signIn();
    await app.tap(find.text('More'));
    await app.tap(find.text('Settings'));
    await app.tap(find.text('Main currency'));
    await app.waitFor(find.text('Save'));
    await app.tap(find.textContaining('EUR').last);
    await app.waitFor(find.byType(ChoiceScreen));

    final options = find.byType(ChoiceOption);
    final line = find.byType(Divider);
    await resize(tester, 390, 20000);
    expect(line, findsNothing);
    expect(
      tester.getTopLeft(options.at(100)).dy,
      near(tester.getBottomLeft(options.at(99)).dy),
    );
    final blocks = blocksIn(tester, options).values.toList();
    expect(blocks.first, 100);
    expect(blocks, hasLength(2));
    final said = readOut(tester);
    final reached = await tabThrough(tester, 40);

    for (final width in const [800.0, 1920.0]) {
      await resize(tester, width, 20000);

      final [first, second] = find
          .byType(CardColumns)
          .evaluate()
          .map((block) => tester.getRect(find.byWidget(block.widget)))
          .toList();
      final between = tester.getRect(line);
      expect(between.width, near(width - 24), reason: '$width wide');
      expect(between.top, near(first.bottom), reason: '$width wide');
      expect(second.top, near(first.bottom + 24), reason: '$width wide');
    }

    expect(blocksIn(tester, options).values, blocks);
    expect(leftsOf(tester, options), hasLength(4));
    expect(wideProblems(tester), isEmpty);
    expect(readOut(tester), said);
    expect(await tabThrough(tester, 40), reached);
    semantics.dispose();
  });

  testApp('S-34f: only the editor of a statement template keeps a side', (
    tester,
    app,
  ) async {
    final semantics = tester.ensureSemantics();
    app.parser = const PatientRunner();
    await openTemplates(app);
    await newTemplate(app, forStatements: true);
    app.files.next = fixture('plain.pdf');
    await app.tap(find.text('Choose a file'));
    await app.waitFor(find.byType(StatementTemplateScreen));

    final read = find.byType(StatementTrialCard);
    final name = find.text('Name in the list');

    await resize(tester, 799);
    expect(tester.getTopLeft(read).dx, near(12));
    expect(tester.getTopLeft(read).dy, greaterThan(tester.getRect(name).top));

    for (final width in const [800.0, 1200.0, 1920.0]) {
      await resize(tester, width);
      final reason = '$width wide';
      expect(
        tester.getRect(read),
        rectMoreOrLessEquals(
          Rect.fromLTWH(
            width / 2 + 12,
            16,
            width / 2 - 24,
            tester.getSize(read).height,
          ),
          epsilon: 0.01,
        ),
        reason: reason,
      );
      expect(wideProblems(tester), isEmpty, reason: reason);
    }

    await resize(tester, 1000, 600);
    final said = readOut(tester);
    expect(
      said.indexWhere((label) => label.contains('What is recognized')),
      greaterThan(
        said.indexWhere((label) => label.contains('Save the template')),
      ),
    );

    // It stays in sight while the fields scroll.
    final before = tester.getTopLeft(read);
    await tester.drag(name, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(read), offsetMoreOrLessEquals(before));
    semantics.dispose();
  });
}
