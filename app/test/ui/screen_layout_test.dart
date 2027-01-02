import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/card_columns.dart';
import 'package:vektor_app/src/ui/chip_field.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';

import '../support/app_harness.dart';
import '../support/columns.dart';
import '../support/field_gaps.dart';
import 'plan/plan_support.dart';

Matcher near(num value) => closeTo(value, 0.01);

void main() {
  Widget box(String name, double height) =>
      SizedBox(key: Key(name), height: height);

  group('ScreenLayout', () {
    Future<void> showScreen(
      WidgetTester tester, {
      Size size = const Size(1920, 1080),
      int cards = 1,
      double height = 100,
      Widget? notice,
      bool isForm = false,
      bool isAlone = false,
      bool isHeld = false,
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final button = MainButton(label: 'Save', onPressed: () {});

      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.warmRoad.light,
          home: ScreenLayout(
            isForm: isForm,
            isAlone: isAlone,
            isHeld: isHeld,
            keyboardAction: button,
            notice: notice,
            actions: [button],
            children: [
              for (var card = 0; card < cards; card++) box('$card', height),
            ],
          ),
        ),
      );
    }

    testWidgets('a wide window has the button after the cards, 480 wide', (
      tester,
    ) async {
      await showScreen(tester, cards: 2);

      final button = tester.getRect(find.byType(FilledButton));
      final card = tester.getRect(find.byKey(const Key('0')));
      expect(button.width, near(480));
      expect(button.top, near(card.bottom + 2 * 8));
      expect(button.left, near(card.left));
    });

    testWidgets('a form has it under its last card, on a phone at the bottom', (
      tester,
    ) async {
      await showScreen(tester, cards: 3, isForm: true);

      Rect button() => tester.getRect(find.byType(FilledButton));
      Rect card(String name) => tester.getRect(find.byKey(Key(name)));
      expect(button().left, near(card('2').left));
      expect(button().top, near(card('2').bottom + 2 * 8));
      expect(button().width, near(480));

      await showScreen(
        tester,
        size: const Size(390, 844),
        cards: 3,
        isForm: true,
      );
      expect(button().left, near(card('2').left));
      expect(button().bottom, near(844 - 16));
    });

    testWidgets('a long screen scrolls as a whole, to the edge of the window', (
      tester,
    ) async {
      await showScreen(tester, height: 3000);

      expect(
        tester.getSize(find.byType(SingleChildScrollView)),
        const Size(1920, 1080),
      );
    });

    testWidgets('a button that is always seen on a phone is seen here too', (
      tester,
    ) async {
      for (final size in const [Size(390, 844), Size(1920, 1080)]) {
        for (final isForm in const [false, true]) {
          await showScreen(
            tester,
            size: size,
            height: 3000,
            isForm: isForm,
            isHeld: true,
          );

          final button = tester.getRect(find.byType(FilledButton));
          expect(button.bottom, lessThanOrEqualTo(size.height));
          expect(button.width, lessThan(480.01));
        }
      }
    });

    testWidgets('the result of an action moves no card to another column', (
      tester,
    ) async {
      await showScreen(tester);
      final width = tester.getSize(find.byKey(const Key('0'))).width;

      await showScreen(tester, notice: const Text('Not saved'));

      expect(tester.getSize(find.byKey(const Key('0'))).width, near(width));
      expect(
        tester.getTopLeft(find.byKey(const Key('0'))).dy,
        greaterThan(tester.getBottomLeft(find.text('Not saved')).dy),
      );
    });

    testWidgets('before the first screen it is one card in the centre', (
      tester,
    ) async {
      await showScreen(tester, cards: 2, isAlone: true);

      final first = tester.getRect(find.byKey(const Key('0')));
      final second = tester.getRect(find.byKey(const Key('1')));
      final button = tester.getRect(find.byType(FilledButton));
      expect(first.center.dx, near(960));
      expect(first.width, near(480 - 2 * 12));
      expect(second.left, near(first.left));
      expect((first.top + button.bottom) / 2, closeTo(540, 10));
    });
  });

  testApp('a form on a wide window: the amount stays under the hands', (
    tester,
    app,
  ) async {
    await openPlan(app, size: const Size(1920, 1080));
    await app.tap(find.text('Add a payment'));
    await app.waitFor(find.text('New payment'));

    for (final element in find.byType(TextField).evaluate()) {
      expect(element.size!.width, lessThan(480.01));
    }

    final amount = find.byType(TextField).first;
    final before = tester.getRect(amount);
    await tester.enterText(amount, '700');
    await tester.pump();

    expect(tester.getRect(amount), rectMoreOrLessEquals(before));
    expect(find.text('700'), findsOneWidget);
  });

  for (final width in const [1440.0, 1920.0]) {
    testApp(
      'the form of a payment has one column of fields and the button under '
      'them, $width wide',
      (tester, app) async {
        await openPlan(app, size: Size(width, 1080));
        await app.tap(find.text('Add a payment'));
        await app.waitFor(find.text('New payment'));

        final fields = find.descendant(
          of: find.byType(CardFields),
          matching: find.byWidgetPredicate(
            (widget) => widget is LabeledField || widget is ChipField,
          ),
        );
        final left = tester.getTopLeft(fields.first).dx;
        expect(fields, findsAtLeast(5));
        for (final element in fields.evaluate()) {
          final box = element.renderObject! as RenderBox;
          expect(box.localToGlobal(Offset.zero).dx, near(left));
        }
        for (final (:label, :gap) in fieldGaps(tester)) {
          expect(gap, near(12), reason: 'above "$label"');
        }
        expectButtonUnder(tester, blockOf(find.text('Name')));
      },
    );
  }

  testApp('the button of an expense stands under its fields', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await app.show(size: const Size(1920, 1080));
    await app.signIn();
    await app.tap(find.byTooltip('Add an expense or income'));
    await app.waitFor(find.text('Add'));

    expectButtonUnder(tester, blockOf(find.text('Account')));
  });
}
