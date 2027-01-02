import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/account.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/app_card.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/empty_state.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/pill.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_app/src/ui/step_bar.dart';
import 'package:vektor_app/src/ui/sun_block.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_app/src/ui/tone.dart';
import 'package:vektor_app/src/ui/warning_block.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/palettes.dart';

/// The page of the design system, `docs/ui/components/`: the real controls in
/// every state of `docs/ui.md`, "States", made by a real mouse and keyboard, and
/// the components without states. The colours are read from the picture. To save
/// the page again:
/// `VEKTOR_SHOWCASE=../docs/ui/components flutter test test/ui/states_test.dart`
void main() {
  setUpAll(_loadFonts);

  for (final (:name, :palette, :mode, :theme) in paletteVariants) {
    testWidgets('the states of the controls, $name', (tester) async {
      tester.view
        ..physicalSize = const Size(1888, 1200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final rows = <Widget>[];

      for (final control in _controls(theme)) {
        final shots = <Widget>[];

        for (final act in _Act.values) {
          final build = switch (act) {
            _Act.disabled => control.disabled,
            _Act.error || _Act.errorFocus => control.error,
            _ => control.build,
          };
          if (build == null || act == _Act.press && control.isTyped) continue;

          final shot = await _shoot(tester, theme, control, build, act);
          _check(theme, control, act, shot);
          shots.add(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(act.label, style: theme.textTheme.bodySmall),
                RawImage(image: shot.image),
              ],
            ),
          );
        }

        rows
          ..add(Text(control.name, style: theme.textTheme.titleMedium))
          ..add(Wrap(spacing: 8, runSpacing: 8, children: shots));
      }

      if (Platform.environment['VEKTOR_SHOWCASE'] case final directory?
          when palette == AppPalette.warmRoad) {
        await _show(
          tester,
          theme,
          Container(
            width: 1888,
            padding: const EdgeInsets.all(24),
            color: theme.scaffoldBackgroundColor,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                ...rows,
                Text('Without states', style: theme.textTheme.titleMedium),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final (name, child) in _still)
                      SizedBox(
                        width: 344,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Text(name, style: theme.textTheme.bodySmall),
                            child,
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
        await tester.runAsync(() async {
          final image = await _page(tester).toImage();
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$directory/$mode.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(data!.buffer.asUint8List());
        });
      }
    });
  }

  testWidgets('a control answers up to the edge of its highlight', (
    tester,
  ) async {
    // On the smallest phone in a large font.
    tester.view
      ..physicalSize = const Size(320, 1200)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final control in _controls(AppPalette.warmRoad.light)) {
      if (control.isTyped) continue;

      await _show(tester, AppPalette.warmRoad.light, control.build());
      final area = tester.getRect(_inkOf(control));
      expect(area.height, greaterThanOrEqualTo(AppSize.touchTarget));
      expect(area.width, greaterThanOrEqualTo(AppSize.touchTarget));

      for (final (edge, point) in [
        ('left', area.centerLeft + const Offset(1, 0)),
        ('right', area.centerRight - const Offset(1, 0)),
        ('top', area.topCenter + const Offset(0, 1)),
        ('bottom', area.bottomCenter - const Offset(0, 1)),
      ]) {
        _taps = 0;
        await tester.tapAt(point);
        await tester.pump();
        expect(_taps, 1, reason: '${control.name}, $edge');
      }
    }
  });

  for (final (width, textScale) in [(360.0, 1.0), (320.0, 2.0)]) {
    testWidgets('the texts of cards are in line, $width wide, letters × '
        '$textScale', (tester) async {
      tester.view
        ..physicalSize = Size(width, 1200)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      for (final (type, block) in [
        (AppCard, const AppCard(child: Text('Счета'))),
        (SunBlock, const SunBlock(child: Text('Счета'))),
      ]) {
        await _show(tester, AppPalette.warmRoad.light, block);
        final card = tester.getRect(find.byType(type));
        final text = tester.getRect(find.text('Счета'));
        expect(text.topLeft - card.topLeft, const Offset(16, 16));
        expect(card.bottom - text.bottom, 16, reason: '$type');
      }

      final button = TextButton(onPressed: _tap, child: const Text('Язык'));
      for (final (type, block) in [
        (
          AppCard,
          AppCard(
            hasRows: true,
            child: Entry(title: 'Язык', value: 'Русский', onTap: _tap),
          ),
        ),
        (AppCard, AppCard(hasRows: true, child: _atStart(button))),
        (SunBlock, SunBlock(hasRows: true, child: _atStart(button))),
      ]) {
        await _show(tester, AppPalette.warmRoad.light, block);
        final card = tester.getRect(find.byType(type));
        final highlight = tester.getRect(find.byType(InkWell));
        final text = tester.getRect(find.text('Язык'));
        expect(highlight.left - card.left, 4, reason: '$type');
        expect(text.left - card.left, 16, reason: '$type');
        expect(highlight.height, greaterThanOrEqualTo(44), reason: '$type');
      }
    });
  }

  testWidgets('a selected tab has its own fill on a phone', (tester) async {
    for (final (name: _, palette: _, mode: _, :theme) in paletteVariants) {
      await _show(tester, theme, _bottomBar(0));
      final pixels = await _pixels(tester);
      final tabs = find.byType(InkWell);
      Color fillOf(int index) =>
          pixels(tester.getRect(tabs.at(index)).centerLeft + _inside);

      expect(fillOf(0), _is(theme.colorScheme.primaryContainer));
      expect(fillOf(1), _is(theme.colorScheme.surface));
    }
  });
}

Widget _atStart(Widget child) =>
    Align(alignment: Alignment.centerLeft, child: child);

enum _Act {
  rest('At rest'),
  hover('Hover'),
  press('Press'),
  focus('Focus'),
  disabled('Disabled'),
  error('Error'),
  errorFocus('Error, focus');

  const _Act(this.label);

  final String label;
}

typedef _Control = ({
  String name,
  Widget Function() build,

  /// Without them the control has no such state.
  Widget Function()? disabled,
  Widget Function()? error,

  /// Which of the places to press.
  int index,

  /// Of the control at rest.
  Color fill,

  /// Of the layer over it.
  Color content,

  /// The ring is outside, at a distance: on the fill it would not be seen.
  bool isRingOutside,
  bool isField,
  bool isTyped,
});

var _taps = 0;

void _tap() => _taps++;

const _sections = <SectionItem>[
  (icon: Icons.notes_rounded, label: 'Лента', count: 0, waiting: null),
  (icon: Icons.inbox_outlined, label: 'Разбор', count: 0, waiting: null),
  (icon: Icons.article_outlined, label: 'План', count: 0, waiting: null),
  (icon: Icons.shield_outlined, label: 'Копилки', count: 0, waiting: null),
  (icon: Icons.more_horiz_rounded, label: 'Ещё', count: 0, waiting: null),
];

Widget _bottomBar(int selected) =>
    BottomBar(items: _sections, selected: selected, onSelect: (_) => _tap());

List<_Control> _controls(ThemeData theme) {
  final scheme = theme.colorScheme;
  final background = theme.scaffoldBackgroundColor;
  _Control control(
    String name,
    Widget Function() build, {
    required Color fill,
    required Color content,
    Widget Function()? disabled,
    Widget Function()? error,
    int index = 0,
    bool isRingOutside = false,
    bool isField = false,
    bool isTyped = false,
  }) => (
    name: name,
    build: build,
    disabled: disabled,
    error: error,
    index: index,
    fill: fill,
    content: content,
    isRingOutside: isRingOutside,
    isField: isField,
    isTyped: isTyped,
  );
  Widget card(Widget child, {bool hasRows = false}) => AppCard(
    hasRows: hasRows,
    child: Align(alignment: Alignment.centerLeft, child: child),
  );
  Widget text(VoidCallback? onPressed) => card(
    TextButton(onPressed: onPressed, child: const Text('Добавить счёт')),
    hasRows: true,
  );
  Widget icon(VoidCallback? onPressed) => Align(
    alignment: Alignment.centerLeft,
    child: BackArrow(onPressed: onPressed),
  );
  Widget choice({VoidCallback? onTap, String? error}) => card(
    LabeledField.choice(
      label: 'Часовой пояс',
      value: 'Берлин',
      onTap: onTap,
      error: error,
    ),
  );
  Widget typed([String? error]) => card(
    LabeledField(
      label: 'Название',
      controller: TextEditingController(text: 'Карта'),
      error: error,
    ),
  );

  return [
    for (final (name, isDestructive, fill, content) in [
      ('Main button', false, scheme.primary, scheme.onPrimary),
      ('Destructive button', true, scheme.error, scheme.onError),
    ])
      control(
        name,
        () => MainButton(
          label: 'Сохранить',
          onPressed: _tap,
          isDestructive: isDestructive,
        ),
        disabled: () => MainButton(
          label: 'Сохраняем',
          onPressed: null,
          isDestructive: isDestructive,
        ),
        fill: fill,
        content: content,
        isRingOutside: true,
      ),
    control(
      'Secondary button',
      () => card(SecondaryButton(label: 'Завершить', onPressed: _tap)),
      disabled: () =>
          card(const SecondaryButton(label: 'Завершить', onPressed: null)),
      fill: scheme.primaryContainer,
      content: scheme.onPrimaryContainer,
      isRingOutside: true,
    ),
    control(
      'Text button',
      () => text(_tap),
      disabled: () => text(null),
      fill: scheme.surface,
      content: scheme.primary,
    ),
    control(
      'Icon button',
      () => icon(_tap),
      disabled: () => icon(null),
      fill: background,
      content: scheme.primary,
    ),
    for (final isSelected in [false, true])
      control(
        isSelected ? 'Chip, selected' : 'Chip',
        () => card(
          Chip(label: 'Повседневный', isSelected: isSelected, onTap: _tap),
        ),
        disabled: () => card(
          Chip(label: 'Повседневный', isSelected: isSelected, onTap: null),
        ),
        fill: isSelected ? scheme.primary : scheme.primaryContainer,
        content: isSelected ? scheme.onPrimary : scheme.onPrimaryContainer,
        isRingOutside: true,
      ),
    control(
      'Field',
      typed,
      error: () => typed('Введите название'),
      fill: background,
      content: scheme.primary,
      isField: true,
      isTyped: true,
    ),
    control(
      'Field with a list',
      () => choice(onTap: _tap),
      disabled: choice,
      error: () => choice(onTap: _tap, error: 'Выберите пояс'),
      fill: background,
      content: scheme.primary,
      isField: true,
    ),
    control(
      'Line of a card',
      () => AppCard(
        hasRows: true,
        child: Entry(
          title: 'Язык',
          text: 'и формат чисел',
          value: 'Русский',
          onTap: _tap,
        ),
      ),
      fill: scheme.surface,
      content: scheme.primary,
    ),
    control(
      'Line of a list',
      () => ChoiceOption(
        label: 'EUR €',
        note: 'Евро',
        isSelected: true,
        onTap: _tap,
      ),
      fill: background,
      content: scheme.primary,
    ),
    for (final tone in Tone.values)
      control(
        'Action of a block, ${tone.name}',
        () => WarningBlock(
          tone: tone,
          title: 'Сервер недоступен',
          text: 'Проверьте соединение.',
          actions: [
            TextButton(onPressed: _tap, child: const Text('Повторить')),
          ],
        ),
        fill: _toneOf(theme, tone).background,
        content: _toneOf(theme, tone).foreground,
      ),
    for (final isSelected in [false, true]) ...[
      control(
        isSelected ? 'Bottom bar, selected' : 'Bottom bar',
        () => _bottomBar(isSelected ? 1 : 0),
        index: 1,
        fill: isSelected ? scheme.primaryContainer : scheme.surface,
        content: scheme.primary,
      ),
      control(
        isSelected ? 'Side bar, selected' : 'Side bar',
        () => SideBar(
          items: _sections,
          selected: isSelected ? 1 : 0,
          onSelect: (_) => _tap(),
        ),
        index: 1,
        fill: isSelected ? scheme.surface : background,
        content: scheme.primary,
      ),
    ],
  ];
}

/// The components without states, with their names.
final _still = <(String, Widget)>[
  (
    'SunBlock, AmountField',
    SunBlock(
      child: AmountField(
        label: 'Сейчас на счёте',
        controller: TextEditingController(text: '1250,50'),
        currency: currencies['EUR']!,
        isLarge: true,
        hint: 'Можно указать 0',
      ),
    ),
  ),
  (
    'StepBar',
    StepBar(
      step: 2,
      count: 4,
      title: 'Счета',
      subtitle: 'Добавьте те, которыми пользуетесь',
      leading: BackArrow(onPressed: _tap),
    ),
  ),
  (
    'BackHeader',
    BackHeader(title: 'Настройки', subtitle: 'Аккаунт', onBack: _tap),
  ),
  (
    'AppCard, AccountRow',
    AppCard(
      child: AccountRow(
        account: const Account(
          id: '1',
          name: 'Карта',
          type: AccountType.everyday,
          isPrimary: true,
          isArchived: false,
        ),
        balance: Money(125050, currencies['EUR']!),
        text: 'повседневный',
      ),
    ),
  ),
  (
    'EmptyState',
    const EmptyState(
      title: 'Разбирать нечего',
      text: 'Новые операции появятся здесь.',
      isDone: true,
    ),
  ),
  (
    'Pill',
    const Wrap(
      spacing: 8,
      children: [
        Pill(label: 'Это', tone: Tone.info),
        Pill(label: 'Скоро', tone: Tone.warn),
        Pill(label: 'Мало', tone: Tone.bad),
        Pill(label: 'Готово', tone: Tone.ok),
      ],
    ),
  ),
  ('ButtonNote', const ButtonNote('Введите название.')),
];

({Color background, Color foreground}) _toneOf(ThemeData theme, Tone tone) {
  final scheme = theme.colorScheme;
  final colors = theme.extension<AppColors>()!;

  return switch (tone) {
    Tone.info => (
      background: scheme.primaryContainer,
      foreground: scheme.primary,
    ),
    Tone.warn => (background: colors.sunSoft, foreground: colors.warn),
    Tone.bad => (background: scheme.errorContainer, foreground: scheme.error),
    Tone.ok => (background: colors.okSoft, foreground: colors.ok),
  };
}

typedef _Shot = ({
  ui.Image image,
  Color Function(Offset at) pixel,

  /// Of the highlight.
  Rect area,

  /// The colours of the texts and icons, and where to look for what is behind.
  List<({String text, Color color, Offset behind, bool isIcon})> texts,
});

/// From the left edge of a control: before its text, after the ring.
const _inside = Offset(6, 0);

void _check(ThemeData theme, _Control control, _Act act, _Shot shot) {
  final scheme = theme.colorScheme;
  final (:area, :pixel, :texts, image: _) = shot;
  final reason = '${control.name}, ${act.name}';
  final edge = area.centerLeft + const Offset(1, 0);
  final outside = area.centerLeft - const Offset(3, 0);
  Color layer(Color fill, double opacity) =>
      Color.alphaBlend(control.content.withValues(alpha: opacity), fill);
  final isFilled = control.isRingOutside || control.isField;

  final fill = switch (act) {
    _Act.hover when control.isField => scheme.primaryContainer,
    _Act.hover => layer(control.fill, AppState.hover),
    _Act.press when control.isField => layer(
      scheme.primaryContainer,
      AppState.press,
    ),
    _Act.press => layer(control.fill, AppState.press),
    // The chosen chip still differs from the others.
    _Act.disabled when control.name == 'Chip, selected' =>
      scheme.onSurfaceVariant,
    _Act.disabled when isFilled => scheme.outline,
    _ => control.fill,
  };
  expect(pixel(area.centerLeft + _inside), _is(fill), reason: reason);

  final ring = switch (act) {
    _Act.focus || _Act.errorFocus => scheme.primary,
    _Act.error => scheme.error,
    _ => null,
  };
  if (control.isRingOutside) {
    expect(
      pixel(outside),
      ring == null ? isNot(_is(scheme.primary)) : _is(ring),
      reason: '$reason, ring',
    );
  } else {
    expect(pixel(edge), _is(ring ?? fill), reason: '$reason, ring');
    if (ring != null) {
      expect(_contrast(ring, pixel(outside)), greaterThanOrEqualTo(3));
    }
  }

  // Its corners are round.
  if (act == _Act.hover || act == _Act.press) {
    expect(
      pixel(area.topLeft + const Offset(1, 1)),
      isNot(_is(fill)),
      reason: '$reason, corner',
    );
  }

  for (final (:text, :color, :behind, :isIcon) in texts) {
    expect(
      _contrast(color, pixel(behind)),
      greaterThanOrEqualTo(isIcon ? 3 : 4.5),
      reason: '$reason: $text $color on ${pixel(behind)}',
    );
    if (area.contains(behind) && !isIcon) {
      expect(
        behind.dx + 2 - area.left,
        greaterThanOrEqualTo(control.name.startsWith('Bottom') ? 3 : 12),
        reason: '$reason: room at the side of $text',
      );
    }
  }
}

Future<_Shot> _shoot(
  WidgetTester tester,
  ThemeData theme,
  _Control control,
  Widget Function() build,
  _Act act,
) async {
  await _show(tester, theme, build());
  final ink = _inkOf(control);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(1400, 1100));

  switch (act) {
    case _Act.hover || _Act.press:
      await mouse.moveTo(tester.getCenter(ink));
      if (act == _Act.press) await mouse.down(tester.getCenter(ink));
    case _Act.focus || _Act.errorFocus:
      for (var i = 0; i <= control.index; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
    case _Act.rest || _Act.disabled || _Act.error:
      break;
  }
  await _settle(tester);

  final page = _page(tester);
  final image = (await tester.runAsync(page.toImage))!;
  final shot = (
    image: image,
    pixel: await _pixels(tester),
    area: tester.getRect(ink),
    texts: [
      for (final element in find.byType(RichText).evaluate())
        if (element.renderObject case final RenderParagraph paragraph
            // Not the tooltip, which is under the page.
            when page.size.contains(
              paragraph.localToGlobal(paragraph.size.bottomLeft(Offset.zero)),
            ))
          (
            text: paragraph.text.toPlainText(),
            color: paragraph.text.style!.color!,
            behind:
                paragraph.localToGlobal(Offset(0, paragraph.size.height / 2)) -
                const Offset(2, 0),
            isIcon: paragraph.text.style!.fontFamily == 'MaterialIcons',
          ),
    ],
  );

  if (act == _Act.press) await mouse.cancel();
  await mouse.removePointer();
  FocusManager.instance.primaryFocus?.unfocus();
  await _settle(tester);

  return shot;
}

Finder _inkOf(_Control control) => control.isTyped
    ? find.byType(TextField)
    : find.byType(InkWell).at(control.index);

/// An animation starts in the frame after its event. The caret blinks, so there
/// is no end to wait for.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _show(WidgetTester tester, ThemeData theme, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: theme,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ru'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: RepaintBoundary(
                key: const Key('page'),
                child: child is Container
                    ? child
                    : Container(
                        width: double.infinity,
                        constraints: const BoxConstraints(maxWidth: 360),
                        padding: const EdgeInsets.all(8),
                        color: theme.scaffoldBackgroundColor,
                        child: child,
                      ),
              ),
            ),
          ),
        ),
      ),
    );

RenderRepaintBoundary _page(WidgetTester tester) =>
    tester.renderObject(find.byKey(const Key('page')));

/// The picture is at the origin of the screen.
Future<Color Function(Offset at)> _pixels(WidgetTester tester) async {
  final page = _page(tester);
  final (width, data) = (await tester.runAsync(() async {
    final image = await page.toImage();

    return (image.width, (await image.toByteData())!);
  }))!;

  return (Offset at) {
    final offset = (at.dy.floor() * width + at.dx.floor()) * 4;

    return Color.fromARGB(
      255,
      data.getUint8(offset),
      data.getUint8(offset + 1),
      data.getUint8(offset + 2),
    );
  };
}

/// Up to the rounding of the renderer.
Matcher _is(Color color) => predicate<Color>(
  (actual) =>
      (actual.r - color.r).abs() < 0.01 &&
      (actual.g - color.g).abs() < 0.01 &&
      (actual.b - color.b).abs() < 0.01,
  '$color',
);

double _contrast(Color a, Color b) {
  final (first, second) = (a.computeLuminance(), b.computeLuminance());

  return first > second
      ? (first + 0.05) / (second + 0.05)
      : (second + 0.05) / (first + 0.05);
}

/// Real letters and icons instead of the squares of the test font.
Future<void> _loadFonts() async {
  for (final (family, asset) in [
    ('Nunito', 'assets/fonts/Nunito.ttf'),
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(asset))).load();
  }
}
