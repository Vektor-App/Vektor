import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';

/// The screens of the notifications on every size.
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
    final channel = app.notifications = FakeNotificationChannel(
      apps: const [
        AppInfo(package: 'com.bank', appLabel: 'Банк'),
        AppInfo(package: 'com.savings', appLabel: 'Сберегательный банк'),
      ],
    );
    app.server
      ..settings['language'] = language
      ..settings['setup_step'] = 'notifications'
      ..addAccount('Повседневная карта с длинным названием')
      ..addAccount('Накопления');
    await app.show(
      locale: Locale(language),
      size: size,
      textScale: textScale,
      brightness: brightness,
    );
    await app.signIn();
    await app.waitFor(find.text(texts.setupNotificationsConnect));
    await check('setup');
    await open(find.text(texts.setupNotificationsSkip));
    await open(find.text(texts.more));
    await check('more');
    await open(find.text(texts.sources));
    await app.waitFor(find.text(texts.sourcesConnect));
    await check('none');
    await app.act(() async => channel.setAccess(isGranted: true));
    await app.waitFor(find.text(texts.sourcesAccessLeft));
    await check('access left');
    await app.act(() async => channel.setAccess(isGranted: false));

    await open(find.text(texts.sourcesConnect));
    await check('read');
    await open(find.text(texts.continueAction));
    await check('restricted');
    await open(find.text(texts.connectDone));
    await check('access');
    await open(find.text(texts.connectOpenSettings));
    await app.waitFor(find.text(texts.connectNotGranted));
    await check('not granted');
    await app.act(() async => channel.setAccess(isGranted: true));
    await app.waitFor(find.text(texts.connectGranted));
    await check('granted');
    await open(find.text(texts.continueAction));
    await check('awake');
    await open(find.text(texts.connectDone));
    await app.waitFor(find.text('Сберегательный банк'));
    await check('apps');
    await open(find.text('Сберегательный банк'));
    await check('chosen');
    await open(find.text(texts.choose));
    await open(find.text('Накопления'));
    await open(find.text(texts.connectReadApps(1)));
    await app.waitFor(find.text(texts.sourcesConnectAnother));
    // The message is over the last button for a while.
    await app.tester.pump(const Duration(seconds: 5));
    await app.tester.pumpAndSettle();
    app.server
      ..addSource(
        'com.gone',
        deviceId: app.storage.deviceId,
        appLabel: 'Старый банк',
        lastNotificationAt: '2026-12-02T10:05:00.000Z',
      )
      ..change();
    await app.waitFor(find.text('Старый банк'));
    await check('sources');
    await app.act(() async {
      app.server
        ..editFeed = ((feed) => FeedView(
          rev: feed.rev,
          computedFor: feed.computedFor,
          current: feed.current,
          canSpend: feed.canSpend,
          warnings: [
            Silence(
              deviceId: app.storage.deviceId,
              package: 'com.savings',
              appLabel: 'Сберегательный банк',
              days: 4,
            ),
          ],
        ))
        ..change();
    });
    await app.waitFor(find.text(texts.silenceCheck));
    await check('silent');
    await open(find.text(texts.silenceCheck));
    await app.waitFor(find.text(texts.connectOpenVektor));
    await check('check');
    await open(find.text(texts.back));
    await open(find.text(texts.silenceHide));
    await app.waitFor(find.text(texts.silenceHidden));
    await check('hidden');
    await app.act(() async => channel.setAccess(isGranted: false));
    await app.waitFor(find.text(texts.sourcesOff));
    await check('off');

    await open(find.text('Старый банк'));
    await check('source');
    await open(find.text(texts.sourceStop));
    await check('stop');
  }

  for (final (name, size, textScale, brightness) in [
    ('a small phone', const Size(320, 568), 1.0, Brightness.light),
    ('a large font', const Size(320, 568), 2.0, Brightness.light),
    ('a wide window', const Size(1440, 900), 1.0, Brightness.light),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      // An overflow fails the test by itself.
      await walk(
        app,
        (_) async {},
        size: size,
        textScale: textScale,
        brightness: brightness,
      );
    });
  }

  for (final brightness in Brightness.values) {
    // High enough for all of it: what is scrolled away is not measured right.
    testApp('the texts can be read: ${brightness.name}', (tester, app) async {
      await walk(
        app,
        (screen) => expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: screen,
        ),
        size: const Size(390, 1800),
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
        (screen) async => broken.addAll([
          for (final word in brokenWords(tester)) '$screen: $word',
        ]),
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
}
