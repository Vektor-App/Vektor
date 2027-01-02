import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/card_columns.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';

Matcher near(num value) => closeTo(value, 0.01);

void main() {
  group('columnsFor', () {
    for (final (width, scale, cards, columns) in const [
      (799.0, 1.0, 9, 1),
      (800.0, 1.0, 9, 2),
      (1200.0, 1.0, 9, 3),
      (1600.0, 1.0, 9, 4),
      (1920.0, 1.0, 3, 3),
      (1920.0, 1.0, 1, 1),
      (1599.0, 2.0, 9, 1),
      (1600.0, 2.0, 9, 2),
    ]) {
      test('$width wide, letters x$scale, $cards cards: $columns', () {
        expect(columnsFor(width, scale, cards), columns);
      });
    }
  });

  group('cutColumns', () {
    for (final (heights, columns, starts) in const [
      // The tallest is the first card alone.
      ([300.0, 100.0, 100.0], 2, [0, 1]),
      ([100.0, 100.0, 300.0], 2, [0, 2]),
      // The first ones are filled first.
      ([100.0, 100.0, 100.0], 2, [0, 2]),
      // No column is empty.
      ([300.0, 10.0, 10.0, 10.0], 4, [0, 1, 2, 3]),
      ([300.0, 10.0, 10.0, 10.0], 3, [0, 1, 3]),
      // The gaps count: five of 20 take 132, one of them with the last 128.
      ([20.0, 20.0, 20.0, 20.0, 20.0, 100.0], 2, [0, 4]),
    ]) {
      test('$heights in $columns', () {
        expect(cutColumns(heights, columns), starts);
      });
    }

    test('no other cut has a shorter tallest column', () {
      const heights = [120.0, 40.0, 310.0, 75.0, 75.0, 200.0, 15.0, 90.0];
      double tallest(List<int> starts) => [
        for (final (index, start) in starts.indexed)
          heights
              .sublist(start, starts.elementAtOrNull(index + 1))
              .reduce((a, b) => a + AppSpace.betweenCards + b),
      ].reduce((a, b) => a > b ? a : b);

      var best = double.infinity;
      for (var b = 1; b < heights.length; b++) {
        for (var c = b + 1; c < heights.length; c++) {
          final height = tallest([0, b, c]);
          if (height < best) best = height;
        }
      }

      expect(tallest(cutColumns(heights, 3)), best);
    });
  });

  group('blocksOf', () {
    for (final (name, items, blocks) in [
      ('nothing', <int>[], <List<int>>[]),
      (
        'a day closes a block with its hundredth line',
        [60, 40, 1],
        [
          [60, 40],
          [1],
        ],
      ),
      (
        'a day is not divided',
        [99, 300, 100, 5],
        [
          [99, 300],
          [100],
          [5],
        ],
      ),
    ]) {
      test(name, () => expect(blocksOf(items, (lines) => lines), blocks));
    }

    test('lines without days are 100 in a block', () {
      final blocks = blocksOf(List.generate(250, (index) => index));

      expect([for (final block in blocks) block.length], [100, 100, 50]);
      expect(blocks.expand((block) => block), List.generate(250, (i) => i));
    });
  });

  /// In the padding that a screen has at its edges.
  Future<void> show(
    WidgetTester tester,
    List<Widget> cards, {
    double width = 1920,
    double textScale = 1,
    Widget? end,
  }) async {
    tester.view
      ..physicalSize = Size(width, 1080)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.warmRoad.light,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.screenEdge),
            child: CardColumns(end: end, children: cards),
          ),
        ),
      ),
    );
  }

  Widget box(String name, double height) =>
      SizedBox(key: Key(name), height: height);

  /// Which column each of the [names] is in, by the left edge.
  List<int> columnsOf(WidgetTester tester, List<String> names) {
    final lefts = [
      for (final name in names) tester.getTopLeft(find.byKey(Key(name))).dx,
    ];
    final sorted = lefts.toSet().toList()..sort();

    return [for (final left in lefts) sorted.indexOf(left)];
  }

  testWidgets('the lines of one card have the columns of cards', (
    tester,
  ) async {
    for (final (width, columns) in const [
      (799.0, 1),
      (800.0, 2),
      (1920.0, 4),
    ]) {
      await show(tester, [
        AppCard(
          child: CardColumns(
            isInCard: true,
            children: [for (var i = 0; i < 4; i++) box('$i', 50)],
          ),
        ),
      ], width: width);

      expect(
        columnsOf(tester, ['0', '1', '2', '3']).toSet(),
        hasLength(columns),
      );
    }

    // As far from each other as from the edges of their own cards.
    expect(
      tester.getTopLeft(find.byKey(const Key('1'))).dx,
      near(tester.getTopRight(find.byKey(const Key('0'))).dx + 2 * 16),
    );
    expect(tester.getTopRight(find.byKey(const Key('3'))).dx, near(1920 - 28));
  });

  testWidgets('the columns take the whole width, none is under 366', (
    tester,
  ) async {
    const names = ['a', 'b', 'c', 'd', 'e'];

    for (final (width, columns) in const [
      (799.0, 1),
      (800.0, 2),
      (1200.0, 3),
      (1600.0, 4),
      (1920.0, 4),
    ]) {
      await show(tester, [
        for (final name in names) box(name, 100),
      ], width: width);

      final rects = [
        for (final name in names) tester.getRect(find.byKey(Key(name))),
      ];
      expect(rects.map((rect) => rect.left).toSet(), hasLength(columns));
      expect(rects.first.left, near(AppSpace.screenEdge));
      expect(rects.last.right, near(width - AppSpace.screenEdge));
      if (columns > 1) expect(rects.first.width, greaterThanOrEqualTo(366));
    }
  });

  testWidgets('a card that is empty takes neither a column nor a gap', (
    tester,
  ) async {
    final cards = [box('a', 100), const SizedBox.shrink(), box('b', 100)];
    Rect rectOf(String name) => tester.getRect(find.byKey(Key(name)));

    await show(tester, cards);
    expect(rectOf('a').width, near(944));
    expect(rectOf('b').left - rectOf('a').right, near(8));

    await show(tester, cards, width: 390);
    expect(rectOf('b').top - rectOf('a').bottom, near(8));
  });

  testWidgets('a card that opens moves no other one', (tester) async {
    const names = ['a', 'b', 'c', 'd'];
    final height = ValueNotifier(100.0);
    addTearDown(height.dispose);
    await show(tester, width: 800, [
      ValueListenableBuilder(
        valueListenable: height,
        builder: (_, height, _) => box('a', height),
      ),
      for (final name in names.skip(1)) box(name, 100),
    ]);
    expect(columnsOf(tester, names), [0, 0, 1, 1]);

    height.value = 900;
    await tester.pump();

    expect(columnsOf(tester, names), [0, 0, 1, 1]);
    expect(tester.getSize(find.byKey(const Key('a'))).height, 900);
  });

  testWidgets('while the user types a new card goes under the one before it', (
    tester,
  ) async {
    const names = ['a', 'b', 'c'];
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Future<void> build({required bool hasNew}) => show(tester, width: 1200, [
      box('a', 100),
      AppCard(
        key: const Key('b'),
        child: LabeledField(label: 'Name', controller: controller),
      ),
      if (hasNew) box('new', 300),
      box('c', 100),
    ]);

    await build(hasNew: false);
    expect(columnsOf(tester, names), [0, 1, 2]);

    final field = find.byType(TextField);
    await tester.enterText(field, 'Trip');
    final before = tester.getRect(field);
    await build(hasNew: true);

    expect(columnsOf(tester, [...names, 'new']), [0, 1, 2, 1]);
    expect(tester.getRect(field), rectMoreOrLessEquals(before));

    // Without the focus the cards are divided anew only for other cards.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    await build(hasNew: true);
    expect(columnsOf(tester, [...names, 'new']), [0, 1, 2, 1]);

    await build(hasNew: false);
    await build(hasNew: true);
    expect(columnsOf(tester, [...names, 'new']), [0, 0, 2, 1]);
  });

  testWidgets(
    'a field keeps its text and the focus with any width and a card before it',
    (tester) async {
      const cards = [AppCard(child: Text('Old')), AppCard(child: TextField())];
      await show(tester, cards);
      await tester.enterText(find.byType(TextField), 'Trip');
      final state = tester.state(find.byType(EditableText));

      for (final width in [390.0, 800.0, 1200.0, 1920.0]) {
        tester.view.physicalSize = Size(width, 1080);
        await tester.pump();

        expect(tester.state(find.byType(EditableText)), same(state));
        expect(find.text('Trip'), findsOneWidget);
        expect(
          tester.widget<EditableText>(find.byType(EditableText)).focusNode,
          FocusManager.instance.primaryFocus,
        );
      }

      await show(tester, [box('new', 100), ...cards]);
      expect(tester.state(find.byType(EditableText)), same(state));
    },
  );

  for (final width in [390.0, 800.0, 1920.0]) {
    testWidgets('Tab and a screen reader go card by card, $width wide', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      // The second column begins with a low card: by rows it would be read
      // before the end of the first one.
      await show(
        tester,
        width: width,
        end: TextButton(onPressed: () {}, child: const Text('End')),
        [
          for (final (card, buttons) in const [(1, 3), (2, 1), (3, 2), (4, 1)])
            Column(
              children: [
                for (var button = 1; button <= buttons; button++)
                  TextButton(onPressed: () {}, child: Text('$card.$button')),
              ],
            ),
        ],
      );
      const order = ['1.1', '1.2', '1.3', '2.1', '3.1', '3.2', '4.1', 'End'];

      final focused = <String>[];
      for (var step = 0; step < order.length; step++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final label = find.descendant(
          of: find.byWidget(
            FocusManager.instance.primaryFocus!.context!.widget,
          ),
          matching: find.byType(Text),
        );
        focused.add(tester.widget<Text>(label).data!);
      }
      expect(focused, order);

      final read = [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ];
      expect(read, order);
      semantics.dispose();
    });
  }

  testWidgets('the end stands under the last card, 480 wide at most', (
    tester,
  ) async {
    Rect rectOf(String name) => tester.getRect(find.byKey(Key(name)));
    final end = box('under', 50);

    // Lower than the other columns, and nothing is left under it.
    final cards = [box('a', 300), box('b', 100), const SizedBox.shrink()];
    await show(tester, cards, end: end);
    expect(rectOf('under').left, near(rectOf('b').left));
    expect(rectOf('under').top, near(rectOf('b').bottom + 16));
    expect(rectOf('under').width, near(480));

    // It is not a card: no column is for it alone.
    expect(rectOf('a').width, near(944));
    await show(tester, cards, width: 390, end: end);
    expect(rectOf('under').top, near(rectOf('b').bottom + 16));
    expect(rectOf('under').width, near(390 - 2 * 12));

    await show(tester, cards, width: 800, end: end);
    expect(rectOf('under').width, near(rectOf('b').width));
    // When it is the longest, all of it can be scrolled to.
    await show(tester, cards, width: 800, end: box('under', 2000));
    expect(
      tester.getSize(find.byType(CardColumns)).height,
      near(rectOf('under').bottom - rectOf('a').top),
    );
  });

  testWidgets('fields stand side by side only when each gets its whole 480', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final card = AppCard(
      child: CardFields(
        children: [
          for (final label in ['One', 'Two', 'Three', 'Four'])
            LabeledField(label: label, controller: controller),
          const Text('About the next one'),
          LabeledField(label: 'Five', controller: controller, error: 'Taller'),
          LabeledField(label: 'Six', controller: controller),
        ],
      ),
    );
    Rect rectOf(int index) =>
        tester.getRect(find.byType(LabeledField).at(index));

    for (final (width, scale, inRow) in const [
      (390.0, 1.0, 1),
      // 976 in the card: two of 480 and 16 between them.
      (1031.0, 1.0, 1),
      (1032.0, 1.0, 2),
      (1527.0, 1.0, 2),
      (1528.0, 1.0, 3),
      (1920.0, 1.0, 3),
      // Two would have 924 each and need 960.
      (1920.0, 2.0, 1),
      (1920.0, 1.9, 2),
    ]) {
      await show(tester, [card], width: width, textScale: scale);
      final reason = '$width wide, letters x$scale';
      final fields = [for (var i = 0; i < 6; i++) rectOf(i)];
      final text = tester.getRect(find.text('About the next one'));

      for (final field in fields) {
        expect(
          field.width,
          near(width == 390 ? 390 - 2 * 12 - 2 * 16 : 480),
          reason: reason,
        );
      }

      for (final (index, field) in fields.take(4).indexed) {
        final isFirst = index % inRow == 0;
        if (isFirst) {
          expect(field.left, near(fields.first.left), reason: reason);
        } else {
          expect(field.top, near(fields[index - 1].top), reason: reason);
          expect(field.left, greaterThan(fields[index - 1].right));
        }
        if (isFirst && index > 0) {
          expect(field.top, near(fields[index - 1].bottom + 12));
        }
      }

      expect(text.top, near(fields[3].bottom + 12), reason: reason);
      expect(fields[4].left, near(text.left), reason: reason);
      expect(
        fields[5].top,
        near(inRow == 1 ? fields[4].bottom + 12 : fields[4].top),
        reason: reason,
      );
    }
  });
}
