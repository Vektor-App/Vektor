import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/debts/archive_person_screen.dart';
import 'package:vektor_app/src/ui/debts/counterparty_screen.dart';
import 'package:vektor_app/src/ui/debts/debt_form_screen.dart';
import 'package:vektor_app/src/ui/debts/debts_screen.dart';
import 'package:vektor_app/src/ui/debts/delete_debt_screen.dart';
import 'package:vektor_app/src/ui/debts/people_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import 'debts_support.dart';

/// Walks through every screen of the debts and calls [check] on each.
Future<void> _walk(
  AppHarness app, {
  required String language,
  required double textScale,
  required Future<void> Function(String screen) check,
}) async {
  final tester = app.tester;
  final locale = Locale(language);
  final texts = lookupAppLocalizations(locale);
  final server = app.server;
  final card = server.addAccount('Card', minor: 80000);
  final robin = server.addPerson('Robin');
  final kim = server.addPerson('Kim');
  server
    ..addDebt(robin, DebtKind.lent, 12345678, expected: '2027-01-20')
    ..addDebt(robin, DebtKind.lent, 10000, expected: '2026-12-01')
    ..addDebt(
      robin,
      DebtKind.lent,
      24000,
      transactionId: server.addTransaction(card, -24000),
    )
    ..addDebt(kim, DebtKind.borrowed, 12000, expected: '2027-02-05')
    ..addDebt(server.addPerson('Noa'), DebtKind.lent, 5000)
    ..addDebt(server.counterparties.keys.last, DebtKind.returnedToMe, 5000)
    ..addDebt(
      server.addPerson('Ash', isArchived: true),
      DebtKind.borrowed,
      5000,
    );

  Future<void> isShown(Type screen, [String? state]) async {
    await app.waitFor(find.byType(screen));
    await app.settle();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$screen $state');
    await check('$screen ${state ?? ''}');
  }

  Future<void> back() async {
    await app.tap(find.byTooltip(texts.back));
    await tester.pumpAndSettle();
  }

  await app.openDebts(
    locale: locale,
    size: const Size(320, 640),
    textScale: textScale,
  );
  await isShown(DebtsScreen);
  await app.tap(find.text(texts.debtsClosed));
  await isShown(PeopleScreen, 'closed');
  await back();
  await app.tap(find.text(texts.archive));
  await isShown(PeopleScreen, 'archived');
  await back();
  await app.tap(find.text('Robin'));
  await isShown(CounterpartyScreen);
  await app.tap(find.text(texts.debtRecordRepayment));
  await app.waitFor(find.byType(DebtFormScreen));
  await tester.enterText(find.byType(TextField), '999999');
  await isShown(DebtFormScreen, 'turns');
  await back();
  await app.tap(find.text(texts.debtRecordMore));
  await app.waitFor(find.byType(DebtFormScreen));
  await tester.enterText(find.byType(TextField), '10');
  await isShown(DebtFormScreen, 'new');
  await back();
  await app.tap(find.text(texts.transactionEdit).first);
  await isShown(DebtFormScreen, 'edit');
  await app.tap(find.text(texts.debtDelete));
  await isShown(DeleteDebtScreen);
  await back();
  await back();
  await app.tap(find.text(texts.archiveAction));
  await isShown(ArchivePersonScreen);
  await back();
  app.turnOffDebts();
  await app.waitFor(find.text(texts.moduleOff(texts.debts)));
  await isShown(CounterpartyScreen, 'module off');
}

void main() {
  for (final language in ['en', 'ru', 'uk']) {
    testApp('the debts in $language with a large font on a narrow phone', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final broken = <String, Set<String>>{};
      await _walk(
        app,
        language: language,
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

  testApp('the texts of the debts are readable', (tester, app) async {
    await loadNunito(tester);
    await _walk(
      app,
      language: 'ru',
      textScale: 1,
      check: (screen) => expectTextsReadable(tester, reason: screen),
    );
  });

  test('people are counted by the rules of the language', () {
    final [en, ru, uk] = [
      for (final language in ['en', 'ru', 'uk'])
        lookupAppLocalizations(Locale(language)).debtsPeople,
    ];

    expect([1, 2].map(en), ['1 person', '2 people']);
    expect([1, 2, 5, 21].map(ru), [
      '1 человек',
      '2 человека',
      '5 человек',
      '21 человек',
    ]);
    expect([1, 2, 5, 11, 21, 22, 25].map(uk), [
      '1 людина',
      '2 людини',
      '5 людей',
      '11 людей',
      '21 людина',
      '22 людини',
      '25 людей',
    ]);
  });
}
