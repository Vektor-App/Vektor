import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/labeled_field.dart';
import 'package:vektor_app/src/ui/templates/statement_template_screen.dart';

import '../../support/app_harness.dart';
import '../import/statement_support.dart' show csv;
import 'templates_support.dart';

/// The box of a field with a choice.
Finder choiceOf(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(InkWell),
);

/// Opens what the form hides: how the file is read, and the text.
Future<void> openMore(AppHarness app) async {
  final texts = lookupAppLocalizations(
    Localizations.localeOf(app.tester.element(find.byType(Scaffold).last)),
  );
  await app.tap(find.text(texts.statementFormMore));
  await app.tester.pumpAndSettle();
}

/// Every state of the form of a template for statements, with long texts. Calls
/// [check] on each.
Future<void> walkStatementTemplate(
  AppHarness app,
  Future<void> Function(String screen) check, {
  required String language,
  required Size size,
  required double textScale,
  required Brightness brightness,
}) async {
  final texts = lookupAppLocalizations(Locale(language));
  final tester = app.tester;

  Future<void> tap(Finder finder) async {
    await app.tap(finder);
    await app.settle();
    await tester.pumpAndSettle();
  }

  Future<void> back() => tap(find.byTooltip(texts.back));

  Future<void> pick(({String name, List<int> bytes}) file) async {
    app.files.next = file;
    await tap(find.byType(FilledButton));
  }

  app.parser = const PatientRunner();
  await openTemplates(
    app,
    locale: Locale(language),
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  await newTemplate(app, forStatements: true);
  await check('file');
  await pick((name: 'scan.csv', bytes: const [10]));
  await app.waitFor(find.text(texts.statementSampleNoText));
  await check('no text');

  await pick(
    csv(
      [
        '01.02.2026;ООО «Объединённые электротехнические предприятия», счёт '
            '40702810000000000001;5,00;1 234 567,89',
        '03.04.2026;Cafe;6,00;1 234 561,89',
        '03.04.2026;Cafe;;1 234 561,89',
        '32.04.2026;Cafe;1,00;1 234 561,89',
      ],
      header:
          'Клиент;Иванов Иван Иванович;;\n'
          'Дата операции;Назначение платежа;Сумма;Остаток',
    ),
  );
  await app.waitFor(find.byType(StatementTemplateScreen));
  await tester.pumpAndSettle();
  await check('fields missing');

  await openMore(app);
  await check('more');
  await tap(choiceOf(texts.statementFieldAmount));
  await check('columns');
  final third = find.textContaining(texts.statementColumn(3));
  await tester.scrollUntilVisible(
    third,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tap(third);
  await tap(choiceOf(texts.statementFieldDescription));
  await check('description');
  await tap(find.byType(FilledButton));
  await tap(choiceOf(texts.statementFieldHeader));
  await check('headers');
  await back();
  await tap(choiceOf(texts.statementFieldHeader));
  await tap(find.text('Клиент;Иванов Иван Иванович;;'));
  await app.waitFor(find.text(texts.statementHeaderOwn));
  await tester.pumpAndSettle();
  await check('header of the user');
  await tap(choiceOf(texts.statementFieldHeader));
  await tap(find.text('Дата операции;Назначение платежа;Сумма;Остаток'));
  await tap(choiceOf(texts.statementFieldDates));
  await check('dates');
  await back();
  await tap(find.widgetWithText(Chip, texts.statementSignMinus));
  await app.waitFor(find.text(texts.statementAllIncome));
  await check('all income');
  await tap(find.widgetWithText(Chip, texts.statementBalanceColumn));
  await check('balance column');
  await tap(find.widgetWithText(Chip, texts.statementBalanceText));
  await check('balance text');
  await tap(find.widgetWithText(Chip, texts.statementAmountsTwo));
  await check('two columns');
  await tap(find.widgetWithText(Chip, texts.statementAmountsOne));
  await back();
  await app.waitFor(find.text(texts.accountLeave));
  await tap(find.text(texts.accountLeave));

  await newTemplate(app, forStatements: true);
  await pick(
    csv([
      '01.02.2026;Cafe;-5,00;PLN;-1,20;EUR',
    ], header: 'Дата;Описание;Сумма;Валюта;Списано;Валюта счёта'),
  );
  await app.waitFor(find.text(texts.statementCurrencies));
  await tester.pumpAndSettle();
  await check('currencies');
  await back();

  await newTemplate(app, forStatements: true);
  await pick((
    name: 'december.pdf',
    bytes: File('test/fixtures/statements/plain.pdf').readAsBytesSync(),
  ));
  await app.waitFor(find.text(texts.statementPageTitle));
  await tester.pumpAndSettle();
  await check('page');
  await typeIn(app, texts.statementFieldPage, 'Grocery store');
  await typeIn(app, texts.statementFieldName, 'Сберегательный банк, выписка');
  await app.waitFor(find.text(texts.statementTrialLines));
  await tester.pumpAndSettle();
  await check('page read');
  await openMore(app);
  await tap(find.widgetWithText(Chip, texts.templateText));
  await check('text');
  await tap(find.text(texts.templateExport));
  await check('export');
  await back();
  await tap(find.text(texts.templateSave));
  await app.waitFor(find.text(texts.templateSaved));
  // The message is over the last button for a while.
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
  await check('list');

  await tap(find.text('Сберегательный банк, выписка'));
  await check('no file');
  await tap(find.text(texts.templateDelete));
  await check('delete');
}
