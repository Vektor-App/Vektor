import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/src/ui/chip.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'templates_support.dart';

/// The screens of the templates on every size.
void main() {
  Future<void> walk(
    AppHarness app,
    Future<void> Function(String screen) check, {
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    Future<void> open(Finder finder) async {
      await app.tap(finder);
      await app.settle();
      await app.tester.pumpAndSettle();
    }

    app.server.addAccount('Повседневная карта с длинным названием');
    await openTemplates(
      app,
      locale: const Locale('ru'),
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await check('no templates');
    await open(find.text('Новый шаблон'));
    await check('kind');
    await open(find.byType(FilledButton));
    await check('sample');
    await typeIn(app, 'Текст уведомления', 'Bizum 40,00 EUR\ngrocery store');
    await open(find.text('Взять этот текст'));
    await app.waitFor(find.widgetWithText(Chip, 'Bizum'));
    await check('not recognized');
    await open(find.widgetWithText(Chip, 'Bizum'));
    await check('word');
    await open(find.text('Деньги потрачены'));
    final mark = find.text('«grocery store» — название магазина');
    await app.waitFor(mark);
    await open(mark);
    await app.waitFor(find.text('Читать как магазин'));
    await check('shop');
    await open(find.text('Читать как магазин'));
    await app.waitFor(find.text('grocery store'));
    await typeIn(app, 'Приложение', 'com.example.bank');
    await check('recognized');
    await open(find.widgetWithText(Chip, 'Текст'));
    await check('text');
    await open(find.text('Сохранить в файл'));
    app.files.error = const FormatException();
    await open(find.text('Сохранить файл'));
    await app.waitFor(find.text('Файл не сохранён'));
    await check('export');
    app.files.error = null;
    await open(find.byTooltip('Назад'));
    await open(find.text('Сохранить шаблон'));
    await app.waitFor(find.text('Шаблон сохранён'));
    // The message is over the last button for a while.
    await app.tester.pump(const Duration(seconds: 5));
    await app.tester.pumpAndSettle();
    await check('list');

    final portable = app.files.next = (
      name: 'bank.json',
      bytes: portableOf(purchase),
    );
    await open(find.text('Загрузить из файла'));
    await app.waitFor(find.text('Добавить шаблон'));
    await check('import');
    await open(find.byTooltip('Назад'));
    app.files.next = (name: portable.name, bytes: const [1]);
    await open(find.text('Загрузить из файла'));
    await app.waitFor(find.text('Выбрать другой файл'));
    await check('not read');
    await open(find.byTooltip('Назад'));
    await open(find.text('com.example.bank'));
    await open(find.text('Удалить шаблон'));
    await app.waitFor(find.text('Удалить шаблон?'));
    await check('delete');
    await open(find.byTooltip('Назад'));
    await open(find.byTooltip('Назад'));

    await newTemplate(app);
    await typeIn(
      app,
      'Текст уведомления',
      'Списание 23,60 EUR Карта *1234 Пятёрочка Баланс 100,00 EUR',
    );
    await open(find.text('Взять этот текст'));
    await app.waitFor(find.widgetWithText(Chip, 'Пятёрочка'));
    await open(find.widgetWithText(Chip, 'Пятёрочка'));
    await open(find.text('Название магазина или имя'));
    await check('name');
    await open(find.byTooltip('Назад'));
    await open(find.text('Деньги пришли'));
    await app.waitFor(find.textContaining('вы отметили как поступление'));
    await check('contradiction');
    await typeIn(app, 'Приложение', 'bank');
    await check('wrong app');
    await typeIn(app, 'Приложение', 'com.example.bank');
    await open(find.text('Сохранить шаблон'));
    await app.waitFor(find.text('Этот пример не распознаётся'));
    await check('question');
    await open(find.text('Исправить шаблон'));
    await open(find.byTooltip('Назад'));
    await app.waitFor(find.text('Шаблон не сохранён'));
    await check('leave');
  }

  for (final (name, size, textScale, brightness) in [
    ('a small phone', const Size(320, 568), 1.0, Brightness.light),
    ('a large font', const Size(320, 568), 2.0, Brightness.light),
    ('a wide window', const Size(1440, 900), 1.0, Brightness.light),
    ('the dark theme', const Size(390, 844), 1.0, Brightness.dark),
  ]) {
    testApp('the texts fit and can be read: $name', (tester, app) async {
      // An overflow fails the test by itself.
      await walk(
        app,
        (screen) => expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: screen,
        ),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
    });
  }

  testApp('no word is broken on a small phone with a large font', (
    tester,
    app,
  ) async {
    await loadNunito(tester);
    final broken = <String>{};

    await walk(
      app,
      (screen) async {
        // A rule has no words, and nobody can shorten the name of a package.
        for (final word in brokenWords(tester)) {
          if (word.contains(RegExp('[А-я]')) &&
              !word.contains(RegExp(r'[|\\]'))) {
            broken.add('$screen: $word');
          }
        }
      },
      size: const Size(320, 568),
      textScale: 2,
    );

    expect(broken, isEmpty);
  });

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();

    await walk(app, (screen) async {
      for (final guideline in [
        labeledTapTargetGuideline,
        iOSTapTargetGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline), reason: screen);
      }
    });
    semantics.dispose();
  });
}
