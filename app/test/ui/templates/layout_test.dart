import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/chip.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'templates_support.dart';

/// The screens of the templates on every size.
void main() {
  Future<void> walk(
    AppHarness app,
    Future<void> Function(String screen) check, {
    String language = 'ru',
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    Future<void> open(Finder finder) async {
      await app.tap(finder);
      await app.settle();
      await app.tester.pumpAndSettle();
    }

    final texts = lookupAppLocalizations(Locale(language));
    app.server.addAccount('Повседневная карта с длинным названием');
    await openTemplates(
      app,
      locale: Locale(language),
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await check('no templates');
    await open(find.text(texts.templateNew));
    await check('kind');
    await open(find.byType(FilledButton));
    await check('sample');
    await typeIn(app, texts.sampleField, 'Bizum 40,00 EUR\ngrocery store');
    await open(find.text(texts.sampleUse));
    await app.waitFor(find.widgetWithText(Chip, 'Bizum'));
    await check('not recognized');
    await open(find.widgetWithText(Chip, 'Bizum'));
    await check('word');
    await open(find.text(texts.wordExpense));
    final mark = find.text(texts.unreadShop('grocery store'));
    await app.waitFor(mark);
    await open(mark);
    await app.waitFor(find.text(texts.shopMarkUse));
    await check('shop');
    await open(find.text(texts.shopMarkUse));
    await app.waitFor(find.text('grocery store'));
    await typeIn(app, texts.templateApp, 'com.example.bank');
    await check('recognized');
    await open(find.widgetWithText(Chip, texts.templateText));
    await check('text');
    await open(find.text(texts.templateExport));
    app.files.error = const FormatException();
    await open(find.text(texts.templateExportSave));
    await app.waitFor(find.text(texts.templateNotExported));
    await check('export');
    app.files.error = null;
    await open(find.byTooltip(texts.back));
    await open(find.text(texts.templateSave));
    await app.waitFor(find.text(texts.templateSaved));
    // The message is over the last button for a while.
    await app.tester.pump(const Duration(seconds: 5));
    await app.tester.pumpAndSettle();
    await check('list');

    final portable = app.files.next = (
      name: 'bank.json',
      bytes: portableOf(purchase),
    );
    await open(find.text(texts.templateImport));
    await app.waitFor(find.text(texts.templateImportAdd));
    await check('import');
    await open(find.byTooltip(texts.back));
    app.files.next = (name: portable.name, bytes: const [1]);
    await open(find.text(texts.templateImport));
    await app.waitFor(find.text(texts.templateImportAgain));
    await check('not read');
    await open(find.byTooltip(texts.back));
    await open(find.text('com.example.bank'));
    await open(find.text(texts.templateDelete));
    await app.waitFor(find.text(texts.templateDeleteTitle));
    await check('delete');
    await open(find.byTooltip(texts.back));
    await open(find.byTooltip(texts.back));

    await newTemplate(app);
    await typeIn(
      app,
      texts.sampleField,
      'Списание 23,60 EUR Карта *1234 Пятёрочка Баланс 100,00 EUR',
    );
    await open(find.text(texts.sampleUse));
    await app.waitFor(find.widgetWithText(Chip, 'Пятёрочка'));
    await open(find.widgetWithText(Chip, 'Пятёрочка'));
    await open(find.text(texts.wordName));
    await check('name');
    await open(find.byTooltip(texts.back));
    await open(find.text(texts.wordIncome));
    await app.waitFor(
      find.text(texts.unreadConflictIncome('Списание', 'Пятёрочка')),
    );
    await check('contradiction');
    await typeIn(app, texts.templateApp, 'bank');
    await check('wrong app');
    await typeIn(app, texts.templateApp, 'com.example.bank');
    // While the screen scrolls to the field, the button takes no touch.
    await app.tester.pumpAndSettle();
    await open(find.text(texts.templateSave));
    await app.waitFor(find.text(texts.templateUnread(1)));
    await check('question');
    await open(find.text(texts.templateCorrect));
    await open(find.byTooltip(texts.back));
    await app.waitFor(find.text(texts.templateNotSaved));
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

  for (final language in ['ru', 'uk']) {
    testApp('no word is broken on a small phone with a large font, $language', (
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
            if (word.contains(RegExp('[\u0400-\u04FF]')) &&
                !word.contains(RegExp(r'[|\\]'))) {
              broken.add('$screen: $word');
            }
          }
        },
        language: language,
        size: const Size(320, 568),
        textScale: 2,
      );

      expect(broken, isEmpty);
    });
  }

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

  test('samples are counted by the rules of the language', () {
    final [ru, uk] = [
      for (final language in ['ru', 'uk'])
        lookupAppLocalizations(Locale(language)).templateUnread,
    ];

    expect([1, 21].map(ru), [
      '1 пример не распознаётся',
      '21 пример не распознаётся',
    ]);
    expect([1, 2, 5, 11, 21, 22, 25].map(uk), [
      '1 приклад не розпізнається',
      '2 приклади не розпізнаються',
      '5 прикладів не розпізнаються',
      '11 прикладів не розпізнаються',
      '21 приклад не розпізнається',
      '22 приклади не розпізнаються',
      '25 прикладів не розпізнаються',
    ]);
  });
}
