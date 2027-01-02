import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../../support/forecast.dart';
import '../../support/scenarios.dart';

/// Walks through every screen of the scenarios and calls [check] on each.
Future<void> _walk(
  AppHarness app, {
  required String language,
  required Size size,
  required double textScale,
  required Future<void> Function(String screen) check,
}) async {
  final tester = app.tester;
  final locale = Locale(language);
  final texts = lookupAppLocalizations(locale);
  final server = app.server;
  final ids = addPlan(app);

  Future<void> isShown(String name, Finder screen) async {
    await app.waitFor(screen);
    await app.settle();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: name);
    await check(name);
  }

  Future<void> back() async {
    await app.tap(find.byTooltip(texts.back));
    await tester.pumpAndSettle();
  }

  await app.show(locale: locale, size: size, textScale: textScale);
  await app.signIn();
  await app.tap(find.text(texts.more));
  await app.tap(find.text(texts.scenarios));
  await isShown('empty', find.text(texts.scenarioTry));

  final day = LocalDate(2027, 2, 15);
  final id = server.addScenario('Move', [
    lessIncome(),
    PlanAmountChange(day, itemId: ids.gym, amount: euros(0)),
    ContributionChange(
      day,
      target: SavingsTarget.cushion,
      amount: euros(12345678.9),
    ),
  ], isOn: true);
  server
    ..editFeed = withScenarios(
      app,
      notApplicable: {
        id: [1],
      },
    )
    ..change();
  await isShown('list', find.text(texts.scenarioShowFeed));
  await app.tap(find.text(texts.transferOpen));
  await isShown('form', find.text(texts.scenarioNotApplicable));
  await app.tap(find.text(texts.scenarioApply));
  await isShown('apply', find.text(texts.scenarioKeep));
  await back();
  await app.tap(find.text(texts.scenarioDelete));
  await isShown('delete', find.text(texts.scenarioDeleteText));
  await back();
  await app.tap(find.text(texts.scenarioAdd));
  await isShown('kind', find.text(texts.continueAction));

  for (final kind in [
    texts.incomeExpected,
    texts.scenarioExpense,
    texts.scenarioContribution,
    texts.scenarioItem,
  ]) {
    await app.tap(find.text(kind));
    await app.tap(find.text(texts.continueAction));
    await isShown(kind, find.text(texts.scenarioAddIt));
    await back();
  }

  server
    ..settings['modules'] = <String>[]
    ..change();
  await back();
  await isShown('off', find.text(texts.moduleOff(texts.scenarios)));
}

void main() {
  for (final language in ['en', 'ru', 'uk']) {
    testApp('the scenarios in $language with a large font on a narrow phone', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final broken = <String, Set<String>>{};
      await _walk(
        app,
        language: language,
        size: const Size(320, 640),
        textScale: 2,
        check: (screen) async {
          if (brokenWords(tester) case final words when words.isNotEmpty) {
            broken[screen] = words;
          }
        },
      );

      expect(broken, isEmpty);
    });
  }

  // [AppHarness.waitFor] checks what is wide there.
  for (final width in [390.0, 800.0, 1920.0]) {
    testApp('the texts of the scenarios are readable, ${width.round()} wide', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await _walk(
        app,
        language: 'ru',
        size: Size(width, 900),
        textScale: 1,
        check: (screen) => expectTextsReadable(tester, reason: screen),
      );
    });
  }
}
