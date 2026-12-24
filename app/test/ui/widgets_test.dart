import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/empty_state.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/pill.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

final _eur = currencies['EUR']!;

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    ThemeData? theme,
    Locale locale = const Locale('en'),
  }) => tester.pumpWidget(
    MaterialApp(
      theme: theme ?? lightTheme,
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
        ('.5', 'EUR', null),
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
      theme: darkTheme,
    );

    final onSun = darkTheme.extension<AppColors>()!.onSun;
    expect(colorOf(tester, 'plain'), onSun);
    expect(colorOf(tester, 'number'), onSun);
  });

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
      expect(colorOf(tester, 'Enter the login'), lightTheme.colorScheme.error);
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
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    expect(taps, 1);
  });
}
