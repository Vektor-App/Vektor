import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/parse/isolate_parse_runner.dart';
import 'package:vektor_app/src/parse/parse_runner.dart';
import 'package:vektor_app/src/parse/template_draft.dart';
import 'package:vektor_app/src/ui/templates/template_kind_screen.dart';
import 'package:vektor_app/src/ui/templates/template_screen.dart';
import 'package:vektor_app/src/ui/templates/templates_screen.dart';

import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';

const purchase = 'Purchase 23.60 EUR at Grocery Store. Available 1,684.20 EUR';

Map<String, Object?> templateOf(String text, {String package = 'com.bank'}) =>
    TemplateDraft.fromText(text, package: package).toJson();

/// The clock of a widget test does not wait for the isolate.
class PatientRunner implements ParseRunner {
  const PatientRunner();

  @override
  Future<T> run<T>(
    ParseTask<T> task,
    Duration timeout, {
    void Function()? onStart,
  }) => const IsolateParseRunner().run(
    task,
    const Duration(hours: 1),
    onStart: onStart,
  );
}

Future<void> openTemplates(
  AppHarness app, {
  Locale locale = const Locale('en'),
  Size size = const Size(390, 844),
  double textScale = 1,
  Brightness brightness = Brightness.light,
}) async {
  final isRu = locale.languageCode == 'ru';
  await app.show(
    locale: locale,
    size: size,
    textScale: textScale,
    brightness: brightness,
  );
  app.server.settings['language'] = locale.languageCode;
  await app.signIn();
  await app.waitFor(find.text(isRu ? 'Ещё' : 'More'));
  await app.tap(find.text(isRu ? 'Ещё' : 'More'));
  await app.tap(find.text(isRu ? 'Шаблоны' : 'Templates'));
  await app.waitFor(find.byType(FilledButton));
}

Future<void> typeIn(AppHarness app, String label, String text) async {
  await app.waitUntil(() => app.field(label).evaluate().isNotEmpty);
  await app.act(() => app.tester.enterText(app.field(label), text));
}

/// The main button, once the screen before has gone.
Future<void> submit(AppHarness app) async {
  await app.tester.pumpAndSettle();
  await app.submit();
}

/// Asks for a new one, for notifications or [forStatements].
Future<void> newTemplate(AppHarness app, {bool forStatements = false}) async {
  final texts = AppLocalizations.of(
    app.tester.element(find.byType(TemplatesScreen)),
  );
  await app.tap(find.text(texts.templateNew));
  await app.waitFor(find.byType(TemplateKindScreen));
  if (forStatements) await app.tap(find.text(texts.templateForStatements));
  await submit(app);
  await app.tester.pumpAndSettle();
}

/// A new template from this [text].
Future<void> startFrom(AppHarness app, String text) async {
  await newTemplate(app);
  await typeIn(app, 'Text of the notification', text);
  await submit(app);
  await app.waitFor(find.byType(TemplateScreen));
  await app.waitFor(find.text('Another sample'));
}

/// With the words and the numbers that are marked in it.
Finder sampleText(String text) => find.text(text, findRichText: true);

Map<String, Object?> payloadOf(AppHarness app, [String? type]) =>
    app.server.applied.lastWhere(
          (command) => type == null || command['type'] == type,
        )['payload']!
        as Map<String, Object?>;

/// The file of a template from this [text].
List<int> portableOf(String text) => utf8.encode(
  TemplateExport.toPortable(TemplateDraft.fromText(text, package: 'com.bank')),
);

const statementTemplate = StatementTemplate(
  fileType: StatementFileType.csv,
  header: 'Date;Text;Amount',
  encoding: TextEncoding.utf8,
  separator: ColumnSeparator.semicolon,
  decimal: DecimalSign.point,
  dateFormat: 'dd.MM.yyyy',
  date: 1,
  description: [2],
  amount: 3,
  sign: AmountSign.minusIsExpense,
);
