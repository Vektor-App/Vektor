import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/pairs/invite_screen.dart';
import 'package:vektor_app/src/ui/pairs/pairs_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/contrast.dart';
import '../debts/debts_support.dart';
import 'pairs_support.dart';

/// Walks through every screen of the joint payers and calls [check] on each.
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
  final sam = server.addPair('sam', PairStatus.invited, isInviter: false);

  Future<void> isShown(Type screen, String state) async {
    await app.waitFor(find.byType(screen));
    await app.settle();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$screen $state');
    await check('$screen $state');
  }

  await app.openPairs(
    locale: locale,
    size: const Size(320, 640),
    textScale: textScale,
  );
  await isShown(PairsScreen, 'received');
  server.commandRefusal = ('invitationRejected', const {'reason': 'currency'});
  await app.tap(find.text(texts.pairsAccept));
  await app.waitFor(find.text(texts.pairsOtherCurrency));
  await isShown(PairsScreen, 'refused');
  server.commandRefusal = null;

  server
    ..addPair('kim', PairStatus.active)
    ..addPair(null, PairStatus.broken)
    ..addPair('max', PairStatus.declined)
    ..addPair('noa', PairStatus.invited)
    ..setPairStatus(sam, PairStatus.active);
  await app.waitFor(find.text('max'));
  await isShown(PairsScreen, 'list');

  await app.tap(find.widgetWithText(MainButton, texts.pairsInvite));
  await isShown(InviteScreen, 'empty');
  server.commandRefusal = ('invitationRejected', const {'reason': 'linked'});
  await tester.enterText(find.byType(TextField), 'kim');
  await tester.pump();
  await app.submit();
  await app.waitFor(find.text(texts.pairsLinked('kim')));
  await isShown(InviteScreen, 'refused');

  app.turnOffPairs();
  await app.waitFor(find.text(texts.moduleOff(texts.sharedExpenses)));
  await isShown(InviteScreen, 'module off');
}

void main() {
  for (final language in ['en', 'ru']) {
    testApp('the joint payers in $language with a large font on a narrow '
        'phone', (tester, app) async {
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

  for (final language in ['en', 'ru']) {
    testApp('the invitation in "More" and beside the modules in $language', (
      tester,
      app,
    ) async {
      final texts = lookupAppLocalizations(Locale(language));
      app.server
        ..addPair('sam', PairStatus.invited, isInviter: false)
        ..addPair('kim', PairStatus.active);
      await loadNunito(tester);

      Future<void> check(String state) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: state);
        expect(brokenWords(tester), isEmpty, reason: state);
        await expectTextsReadable(tester, reason: state);
      }

      await app.openMore(
        locale: Locale(language),
        size: const Size(320, 640),
        textScale: 2,
      );
      await check('More');
      await app.tap(find.text(texts.settings));
      await app.waitFor(find.textContaining(texts.pairsTurnOn));
      await app.settle();
      await tester.ensureVisible(find.textContaining(texts.pairsTurnOn));
      await check('off');
      await app.tap(find.text(texts.sharedExpenses));
      await app.waitFor(find.textContaining(texts.pairsAnswer));
      await app.settle();
      await check('on');
    });
  }

  testApp(
    'the texts of the joint payers are readable',
    (tester, app) => _walk(
      app,
      language: 'ru',
      textScale: 1,
      check: (screen) => expectTextsReadable(tester, reason: screen),
    ),
  );

  test('payers and invitations are counted by the rules of the language', () {
    final [en, ru] = [
      for (final language in ['en', 'ru'])
        lookupAppLocalizations(Locale(language)),
    ];

    expect([1, 2].map(en.pairsCount), ['1 joint payer', '2 joint payers']);
    expect([1, 2, 5].map(ru.pairsCount), [
      '1 совместный плательщик',
      '2 совместных плательщика',
      '5 совместных плательщиков',
    ]);
    expect([1, 2, 5].map(ru.pairsWaiting), [
      '1 приглашение ждёт ответа',
      '2 приглашения ждут ответа',
      '5 приглашений ждут ответа',
    ]);
    expect([2, 5, 21].map(ru.pairsInvitationsOff), [
      '2 приглашения в общие расходы: включите модуль',
      '5 приглашений в общие расходы: включите модуль',
      '21 приглашение в общие расходы: включите модуль',
    ]);
  });
}
