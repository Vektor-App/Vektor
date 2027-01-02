import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/empty_state.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/pill.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_app/src/ui/whole_words.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/palettes.dart';
import '../support/broken_words.dart';

final _eur = currencies['EUR']!;

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    ThemeData? theme,
    Locale locale = const Locale('en'),
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppPalette.warmRoad.light,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ru')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: Center(child: SizedBox(width: 362, child: child)),
      ),
    ),
  );

  Color? colorOf(WidgetTester tester, String text) =>
      tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;

  testWidgets('an action of a WarningBlock has room, in line with the title', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.warmRoad.light,
        home: Scaffold(
          body: WarningBlock(
            tone: Tone.warn,
            title: 'Title',
            text: 'Text',
            actions: [
              TextButton(onPressed: () {}, child: const Text('Action')),
            ],
          ),
        ),
      ),
    );

    final action = tester.getRect(find.text('Action'));
    final button = tester.getRect(find.byType(InkWell));
    expect(action.left - button.left, 12);
    expect(button.right - action.right, 12);
    expect(action.left, tester.getTopLeft(find.text('Title')).dx);
    expect(action.left, tester.getTopLeft(find.text('Text')).dx);
  });

  testWidgets('a long value of an Entry goes under its name', (tester) async {
    Future<(Rect, Rect)> show(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppPalette.warmRoad.light,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: Entry(
                  title: 'Часовой пояс',
                  text: 'даты закрытых периодов не меняются',
                  value: 'Europe/Berlin',
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );

      return (
        tester.getRect(find.text('Часовой пояс')),
        tester.getRect(find.text('Europe/Berlin')),
      );
    }

    final (name, value) = await show(600);
    expect(value.left, greaterThan(name.right));
    expect(value.top, lessThan(name.bottom));

    final (large, under) = await show(300);
    expect(under.top, greaterThanOrEqualTo(large.bottom));
    expect(under.left, large.left);
    expect(large.height, name.height);
  });

  testWidgets('the values of Entries end in one column', (tester) async {
    await show(
      tester,
      Column(
        children: [
          Entry(title: 'A', value: 'one', onTap: () {}),
          const Entry(title: 'B', value: 'two', onTap: null),
        ],
      ),
    );

    expect(
      tester.getTopRight(find.text('two')).dx,
      tester.getTopRight(find.text('one')).dx,
    );
  });

  group('AmountField', () {
    test('reads an amount in minor units', () {
      for (final (text, code, minor) in [
        ('24', 'EUR', 2400),
        ('24.', 'EUR', 2400),
        ('24.5', 'EUR', 2450),
        ('24,05', 'EUR', 2405),
        ('0', 'EUR', 0),
        ('999999999999.99', 'EUR', 99999999999999),
        ('500', 'JPY', 500),
        ('1.234', 'KWD', 1234),
        ('', 'EUR', null),
        ('.', 'EUR', null),
        ('.5', 'EUR', 50),
        (',05', 'EUR', 5),
        ('1 234,50', 'EUR', 123450),
        ('1\u00A0234,50', 'EUR', 123450),
        ('1\u202F234\u202F567.8', 'EUR', 123456780),
        ('-5', 'EUR', null),
        ('1.234', 'EUR', null),
        ('1.2.3', 'EUR', null),
        ('1,234.50', 'EUR', null),
        ('5.0', 'JPY', null),
        ('1000000000000', 'EUR', null),
      ]) {
        final currency = currencies[code]!;

        expect(
          AmountField.parse(text, currency),
          minor == null ? null : Money(minor, currency),
          reason: '$text $code',
        );
      }
    });

    test('reads a negative amount only where it is allowed', () {
      for (final (text, code, minor) in [
        ('-24,5', 'EUR', -2450),
        ('\u221224.5', 'EUR', -2450),
        ('- 1 234.50', 'EUR', -123450),
        ('-.05', 'EUR', -5),
        ('-0', 'EUR', 0),
        ('-500', 'JPY', -500),
        ('-1.234', 'KWD', -1234),
        ('-999999999999.999', 'KWD', -999999999999999),
        ('-', 'EUR', null),
        ('-.', 'EUR', null),
        ('--5', 'EUR', null),
        ('5-', 'EUR', null),
        ('24.5', 'EUR', 2450),
      ]) {
        final currency = currencies[code]!;

        expect(
          AmountField.parse(text, currency, allowsNegative: true),
          minor == null ? null : Money(minor, currency),
          reason: '$text $code',
        );
        if (text != '24.5') expect(AmountField.parse(text, currency), isNull);
      }
    });

    testWidgets('a minus can be typed only where it is allowed', (
      tester,
    ) async {
      for (final allowsNegative in [true, false]) {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        await show(
          tester,
          AmountField(
            label: 'Amount',
            controller: controller,
            currency: _eur,
            allowsNegative: allowsNegative,
          ),
        );

        await tester.enterText(find.byType(TextField), '\u22121 200');

        expect(controller.text, allowsNegative ? '-1200' : '');
      }
    });

    for (final isLarge in [false, true]) {
      testWidgets('takes only an amount, large: $isLarge', (tester) async {
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        final amounts = <Money?>[];
        await show(
          tester,
          AmountField(
            label: 'Amount',
            controller: controller,
            currency: _eur,
            isLarge: isLarge,
            onChanged: amounts.add,
          ),
        );
        expect(find.text('0.00'), findsOneWidget);

        for (final text in ['12,3', '12,3a', '12,345', '']) {
          await tester.enterText(find.byType(TextField), text);
          if (text.isNotEmpty) expect(controller.text, '12,3');
        }

        expect(amounts.first, Money(1230, _eur));
        expect(amounts.last, isNull);
      });
    }

    testWidgets('takes a pasted amount with spaces', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final amounts = <Money?>[];
      await show(
        tester,
        AmountField(
          label: 'Amount',
          controller: controller,
          currency: _eur,
          onChanged: amounts.add,
        ),
      );

      for (final space in [' ', '\u00A0', '\u202F']) {
        await tester.enterText(find.byType(TextField), '1${space}234,50');

        expect(controller.text, '1234,50');
        expect(controller.selection, const TextSelection.collapsed(offset: 7));
        expect(amounts.removeLast(), Money(123450, _eur));
        await tester.enterText(find.byType(TextField), '');
      }
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('the longest amount is seen whole, font x $scale', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(320, 640)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final controller = TextEditingController();
        addTearDown(controller.dispose);
        // The real letters: those of the test font are wider.
        await tester.runAsync<void>(
          () => (FontLoader(
            'Nunito',
          )..addFont(rootBundle.load('assets/fonts/Nunito.ttf'))).load(),
        );
        await show(
          tester,
          SingleChildScrollView(
            child: SunBlock(
              child: AmountField(
                label: 'Amount',
                controller: controller,
                currency: _eur,
                isLarge: true,
                allowsNegative: true,
              ),
            ),
          ),
        );
        final height = tester.getSize(find.byType(SunBlock)).height;
        final field = find.byType(TextField);
        await tester.showKeyboard(field);
        final editable = tester.state<EditableTextState>(
          find.byType(EditableText),
        );
        void expectWhole(String text) {
          final render = editable.renderEditable;
          final area = tester.getRect(find.byType(EditableText));
          final right = render
              .localToGlobal(
                render
                    .getLocalRectForCaret(TextPosition(offset: text.length))
                    .topRight,
              )
              .dx;
          expect(render.offset.pixels, 0, reason: text);
          expect(render.maxScrollExtent, 0, reason: text);
          expect(right, lessThanOrEqualTo(area.right), reason: text);
          expect(tester.getSize(find.byType(SunBlock)).height, height);
        }

        expectWhole('');
        const longest = '-999999999999,99';
        var last = 0.0;

        for (var i = 1; i <= longest.length; i++) {
          final text = longest.substring(0, i);
          tester.testTextInput.updateEditingValue(
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: i),
            ),
          );
          // One frame is enough: nothing slides into its place.
          await tester.pump();
          expect(controller.text, text);
          expectWhole(text);
          final caret = editable.renderEditable
              .getLocalRectForCaret(TextPosition(offset: i))
              .right;
          expect(caret, greaterThan(last - 5), reason: 'back at $text');
          last = caret;
        }

        await tester.pumpAndSettle();
        expectWhole(longest);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('the large field has no frame, fill or padding', (
      tester,
    ) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await show(
        tester,
        AmountField(
          label: 'Amount',
          controller: controller,
          currency: _eur,
          isLarge: true,
        ),
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();

      final decoration = tester
          .widget<InputDecorator>(find.byType(InputDecorator))
          .decoration;
      expect(decoration.filled, isFalse);
      expect(decoration.enabledBorder, InputBorder.none);
      expect(decoration.focusedBorder, InputBorder.none);
      expect(
        tester.getTopLeft(find.byType(EditableText)).dx,
        tester.getTopLeft(find.text('Amount')).dx,
      );
    });

    testWidgets('the empty field shows zero of the language', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      await show(
        tester,
        AmountField(label: 'Сумма', controller: controller, currency: _eur),
        locale: const Locale('ru'),
      );
      await tester.pump();

      expect(find.text('0,00'), findsOneWidget);
    });
  });

  testWidgets('SunBlock has dark text also in the dark theme', (tester) async {
    await show(
      tester,
      SunBlock(
        child: Builder(
          builder: (context) => Column(
            children: [
              const Text('plain'),
              Text('number', style: Theme.of(context).textTheme.displayLarge),
            ],
          ),
        ),
      ),
      theme: AppPalette.warmRoad.dark,
    );

    final onSun = AppPalette.warmRoad.dark.extension<AppColors>()!.onSun;
    expect(colorOf(tester, 'plain'), onSun);
    expect(colorOf(tester, 'number'), onSun);
  });

  for (final (:name, palette: _, mode: _, :theme) in paletteVariants) {
    testWidgets('all on a SunBlock can be read, $name', (tester) async {
      final controller = TextEditingController(text: '24');
      final empty = TextEditingController();
      addTearDown(controller.dispose);
      addTearDown(empty.dispose);
      await show(
        tester,
        SingleChildScrollView(
          child: SunBlock(
            child: Column(
              children: [
                for (final error in [null, 'Error'])
                  for (final field in [controller, empty]) ...[
                    LabeledField(
                      label: 'Label',
                      controller: field,
                      placeholder: 'Placeholder',
                      hint: 'Hint',
                      error: error,
                    ),
                    AmountField(
                      label: 'Label',
                      controller: field,
                      currency: _eur,
                      isLarge: true,
                      hint: 'Hint',
                      error: error,
                    ),
                  ],
                LabeledField.choice(label: 'Label', value: 'V', onTap: () {}),
                for (final tone in Tone.values)
                  WarningBlock(
                    tone: tone,
                    title: 'Title',
                    text: 'Text',
                    actions: [
                      TextButton(onPressed: () {}, child: const Text('Action')),
                    ],
                  ),
              ],
            ),
          ),
        ),
        theme: theme,
      );
      await tester.pumpAndSettle();

      final texts = [
        for (final element in find.byType(RichText).evaluate())
          (element, (element.widget as RichText).text),
        for (final element in find.byType(EditableText).evaluate())
          (
            element,
            TextSpan(
              text: 'typed',
              style: (element.widget as EditableText).style,
            ),
          ),
      ];
      expect(texts.length, greaterThan(30));

      for (final (element, text) in texts) {
        final style = text.style!;
        final background = _backgroundOf(element);

        expect(
          _contrast(Color.alphaBlend(style.color!, background), background),
          greaterThanOrEqualTo(4.5),
          reason: '${text.toPlainText()}: ${style.color} on $background',
        );
      }
    });

    testWidgets('buttons are large enough, $name', (tester) async {
      await show(
        tester,
        Column(
          children: [
            FilledButton(onPressed: () {}, child: const Text('A')),
            TextButton(onPressed: () {}, child: const Text('B')),
          ],
        ),
        theme: theme,
      );

      Size sizeOf(Type button) => tester.getSize(
        find.descendant(
          of: find.byType(button),
          matching: find.byType(Material),
        ),
      );
      expect(sizeOf(FilledButton).height, AppSize.mainButton);
      expect(sizeOf(TextButton), const Size.square(AppSize.touchTarget));
    });
  }

  group('LabeledField', () {
    testWidgets('shows the error in place of the hint', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      Widget field({String? error}) => LabeledField(
        label: 'Login',
        controller: controller,
        hint: 'As given to you',
        error: error,
      );

      await show(tester, field());
      expect(find.text('As given to you'), findsOneWidget);

      await show(tester, field(error: 'Enter the login'));
      expect(find.text('As given to you'), findsNothing);
      expect(
        colorOf(tester, 'Enter the login'),
        AppPalette.warmRoad.light.colorScheme.error,
      );
    });

    testWidgets('a screen reader names the field', (tester) async {
      final controller = TextEditingController(text: 'anna');
      addTearDown(controller.dispose);
      await show(tester, LabeledField(label: 'Login', controller: controller));

      expect(
        tester.getSemantics(find.byType(TextField)),
        isSemantics(label: 'Login', value: 'anna', isTextField: true),
      );
    });

    testWidgets('a choice opens its list', (tester) async {
      var taps = 0;
      await show(
        tester,
        AppCard(
          child: LabeledField.choice(
            label: 'Account',
            value: 'Cash',
            onTap: () => taps++,
          ),
        ),
      );

      await tester.tap(find.text('Cash'));

      expect(taps, 1);
      expect(find.byType(TextField), findsNothing);
    });
  });

  testWidgets('Chip is large enough to tap and tells its state', (
    tester,
  ) async {
    var taps = 0;
    await show(
      tester,
      Align(
        child: Chip(label: 'A', isSelected: true, onTap: () => taps++),
      ),
    );

    final size = tester.getSize(find.byType(Chip));
    expect(size.height, AppSize.touchTarget);
    expect(size.width, AppSize.touchTarget);
    expect(
      tester.getSemantics(find.byType(Chip)),
      isSemantics(label: 'A', isButton: true, isSelected: true),
    );

    await tester.tap(find.byType(Chip));
    expect(taps, 1);
  });

  testWidgets('Pill never wraps', (tester) async {
    Future<double> height(String label) async {
      await show(
        tester,
        Align(
          child: Pill(label: label, tone: Tone.warn),
        ),
      );

      return tester.getSize(find.byType(Pill)).height;
    }

    expect(await height('not on track ' * 10), await height('late'));
  });

  testWidgets('WarningBlock has an icon and words in every tone', (
    tester,
  ) async {
    for (final tone in Tone.values) {
      var taps = 0;
      await show(
        tester,
        WarningBlock(
          tone: tone,
          title: 'Title',
          text: 'Text',
          actions: [
            TextButton(onPressed: () => taps++, child: const Text('Restore')),
          ],
        ),
      );
      // The colour of a button changes over time.
      await tester.pumpAndSettle();

      expect(find.byType(Icon), findsOneWidget);
      expect(find.text('Text'), findsOneWidget);
      final foreground = tone
          .colors(tester.element(find.byType(WarningBlock)))
          .foreground;
      expect(colorOf(tester, 'Title'), foreground);
      expect(colorOf(tester, 'Restore'), foreground);

      await tester.tap(find.text('Restore'));
      expect(taps, 1);
    }
  });

  testWidgets('EmptyState has a title, a line and one action', (tester) async {
    var taps = 0;
    await show(
      tester,
      EmptyState(
        title: 'No savings pots yet',
        text: 'Save for something.',
        action: (label: 'Add', onPressed: () => taps++),
      ),
    );

    expect(find.text('No savings pots yet'), findsOneWidget);
    expect(find.text('Save for something.'), findsOneWidget);
    expect(
      tester.getRect(find.widgetWithText(FilledButton, 'Add')).top -
          tester.getRect(find.text('Save for something.')).bottom,
      12,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    expect(taps, 1);
  });

  testWidgets('the main action is at the bottom, or after a long content', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    for (final (height, top) in [(100.0, 728.0), (1000.0, 1032.0)]) {
      await tester.pumpWidget(
        MaterialApp(
          home: ScreenLayout(
            actions: const [SizedBox(key: Key('action'), height: 56)],
            children: [SizedBox(height: height)],
          ),
        ),
      );

      expect(tester.getTopLeft(find.byKey(const Key('action'))).dy, top);
    }
  });

  testWidgets('no word is broken with the bold text of the system', (
    tester,
  ) async {
    await loadNunito(tester);
    tester.platformDispatcher
      ..textScaleFactorTestValue = 2
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
        boldText: true,
      );
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    for (var width = 150.0; width < 260; width += 10) {
      await show(
        tester,
        Center(
          child: SizedBox(
            width: width,
            child: WholeWords(
              'Неоплаченные платежи',
              style: AppPalette.warmRoad.light.textTheme.bodyMedium!,
            ),
          ),
        ),
      );

      expect(brokenWords(tester), isEmpty, reason: '$width');
    }
  });

  testWidgets('the letters of a title get smaller only for its longest word', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const style = TextStyle(fontSize: 20);
    // A letter of the test font is as wide as it is high: 40 at first.
    for (final (text, size) in [
      ('one two three four', 40.0),
      ('one twelveletter', 361 / 12),
      ('a' * 30, 20.0),
    ]) {
      await show(tester, WholeWords(text, style: style));

      expect(
        tester.widget<Text>(find.text(text)).style!.fontSize,
        moreOrLessEquals(size, epsilon: 0.01),
      );
    }
  });
}

/// The nearest colour painted under [element].
Color _backgroundOf(Element element) {
  Color? color;
  element.visitAncestorElements((ancestor) {
    color = switch (ancestor.widget) {
      Material(:final color?) when color.a > 0 => color,
      DecoratedBox(decoration: BoxDecoration(:final color?)) => color,
      InputDecorator(:final decoration) => _fillOf(
        decoration.applyDefaults(Theme.of(ancestor).inputDecorationTheme),
      ),
      _ => null,
    };

    return color == null;
  });

  return color!;
}

Color? _fillOf(InputDecoration decoration) =>
    decoration.filled! ? decoration.fillColor : null;

/// WCAG 2.
double _contrast(Color a, Color b) {
  final (lighter, darker) = switch ((
    a.computeLuminance(),
    b.computeLuminance(),
  )) {
    (final a, final b) => a > b ? (a, b) : (b, a),
  };

  return (lighter + 0.05) / (darker + 0.05);
}
