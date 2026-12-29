import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/notifications/connect_screen.dart';
import 'package:vektor_app/src/ui/notifications/source_screen.dart';
import 'package:vektor_app/src/ui/notifications/sources_screen.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import 'sources_test.dart' show openSources;

const _bank = 'com.bank';
const _off = 'Bank notifications are not being read';
const _silent = 'No notifications from My bank for 4 days';
const _crowded = 'Remove the notifications of My bank';
const _hide = 'Hide until the next notification';
const _hidden =
    'The warning about silence is hidden until the next notification.';
const _gone = 'This app is not on the phone any more.';

void main() {
  /// The bank is read on this phone, with the account "Card", and is silent for
  /// 4 days until the user hides it.
  void addSilentBank(AppHarness app, {bool isGranted = true}) {
    app.notifications =
        FakeNotificationChannel(
            apps: const [AppInfo(package: _bank, appLabel: 'My bank')],
          )
          ..setAccess(isGranted: isGranted)
          ..setWatchedPackages([_bank]).ignore();
    app.server
      ..addSource(
        _bank,
        deviceId: app.storage.deviceId,
        appLabel: 'My bank',
        accountId: app.server.addAccount('Card'),
        silenceDays: 2,
      )
      ..editFeed = (feed) => _withSilence(feed, app.storage.deviceId);
  }

  Future<void> openFeed(
    AppHarness app, {
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    await app.show(locale: locale, textScale: textScale);
    await app.signIn();
    await app.waitFor(find.byIcon(Icons.notes_rounded));
    await app.settle();
  }

  testApp('S-14: a silent app has a banner until it is hidden', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    await openFeed(app);
    await app.waitFor(find.text(_silent));
    expect(find.text('Check access or enter the balance.'), findsOneWidget);
    expect(find.text(_off), findsNothing);

    await app.tap(find.text('Check access'));
    await app.waitFor(find.byType(ConnectScreen));
    expect(find.text('Access granted'), findsOneWidget);
    expect(find.textContaining('Step'), findsNothing);
    expect(find.text('Continue'), findsNothing);
    expect(find.textContaining('hide the warning'), findsOneWidget);
    await app.tap(find.text('Open the settings of Vektor'));
    expect(app.notifications!.openedAppSettings, 1);
    await app.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ConnectScreen), findsNothing);

    await app.tap(find.text(_hide));
    await app.waitUntil(() => find.text(_silent).evaluate().isEmpty);
    final row = app.server.notificationSources.single;
    expect(row['warning_hidden'], isTrue);
    // Nothing else of it is changed.
    expect(row['silence_days'], 2);
    expect(row['account_id'], isNotNull);
  });

  testApp('the balance is entered from the banner', (tester, app) async {
    addSilentBank(app);
    await openFeed(app);
    await app.waitFor(find.text(_silent));

    await app.tap(
      find.descendant(
        of: find.ancestor(
          of: find.text('Check access'),
          matching: find.byType(Wrap),
        ),
        matching: find.text('Enter balance'),
      ),
    );
    await app.waitFor(find.byType(BalanceScreen));
  });

  testApp('without a connection the warning stays and says why', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    await openFeed(app);
    await app.waitFor(find.text(_silent));
    await app.goOffline();

    await app.tap(find.text(_hide));
    await app.waitFor(find.text('Server connection needed'));
    expect(find.text(_silent), findsOneWidget);

    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );
    expect(find.text(_silent), findsOneWidget);
  });

  testApp('an app that is not on the phone is not asked for the access', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    app.notifications!.apps = const [
      AppInfo(package: 'com.other', appLabel: 'Other'),
    ];
    await openFeed(app);
    await app.waitFor(find.text(_silent));
    expect(find.text(_gone), findsOneWidget);
    expect(find.text('Check access'), findsNothing);

    await app.tap(find.text('Open'));
    await app.waitFor(find.byType(SourceScreen));
    expect(find.text(_gone), findsOneWidget);
    expect(find.text(_silent), findsNothing);
  });

  testApp('without the list of the apps none of them is gone', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    app.notifications!.apps = const [];
    await openFeed(app);

    await app.waitFor(find.text('Check access'));
    expect(find.text(_gone), findsNothing);
  });

  testApp('S-14: without the access the feed says it and leads to it', (
    tester,
    app,
  ) async {
    addSilentBank(app, isGranted: false);
    await openFeed(app);

    await app.waitFor(find.text(_off));
    // Without the access nothing can come.
    expect(find.text(_silent), findsNothing);
    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('Give access to notifications'));
    await app.act(() async => app.notifications!.setAccess(isGranted: true));
    await app.act(
      () async =>
          tester.state<NavigatorState>(find.byType(Navigator).first).pop(),
    );
    await tester.pumpAndSettle();
    expect(find.text(_off), findsNothing);
  });

  testApp('without an app nobody misses the access', (tester, app) async {
    addSilentBank(app, isGranted: false);
    app.server.notificationSources.clear();
    await openFeed(app);

    expect(find.text(_off), findsNothing);
    expect(find.text(_silent), findsNothing);
  });

  testApp('an app that only another device reads does not miss the access', (
    tester,
    app,
  ) async {
    addSilentBank(app, isGranted: false);
    app.server
      ..notificationSources.clear()
      ..addSource(_bank, deviceId: 'other', appLabel: 'My bank');
    await openFeed(app);

    expect(find.text(_off), findsNothing);
  });

  testApp('a device that reads no notifications calls no app silent', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    app.notifications = null;
    await openFeed(app);

    expect(find.text(_silent), findsNothing);
    expect(find.text(_off), findsNothing);
  });

  testApp('the source of another device is not silent here', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    app.server.editFeed = (feed) =>
        _withSilence(feed, '3f2504e0-4f89-41d3-9a0c-0305e82c3399');
    await openFeed(app);

    expect(find.text(_silent), findsNothing);
  });

  testApp('the list of the apps says who is silent', (tester, app) async {
    addSilentBank(app);
    await openSources(app);
    await app.waitFor(find.text('silent for 4 days'));
    expect(find.text('read'), findsNothing);

    await app.tap(find.text('Enter balance'));
    await app.waitFor(find.byType(BalanceScreen));
    await app.act(
      () async =>
          tester.state<NavigatorState>(find.byType(Navigator).first).pop(),
    );
    await tester.pumpAndSettle();

    await app.tap(find.text(_hide));
    await app.waitFor(find.text('read'));
    expect(find.text('silent for 4 days'), findsNothing);
    expect(app.server.notificationSources.single['warning_hidden'], isTrue);
    expect(find.text(_hidden), findsOneWidget);

    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));
    expect(find.text(_hidden), findsOneWidget);
  });

  testApp('the page of an app says that it is silent', (tester, app) async {
    addSilentBank(app);
    await openSources(app);
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));
    await app.waitFor(find.text(_silent));

    await app.tap(find.text(_hide));
    await app.waitFor(find.text(_hidden));
    expect(find.text(_silent), findsNothing);
  });

  testApp('another threshold brings a hidden warning back', (
    tester,
    app,
  ) async {
    addSilentBank(app);
    app.server.notificationSources.single['warning_hidden'] = true;
    await openSources(app);
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));

    await app.tap(find.text('2 days'));
    // Seven values need no search.
    expect(find.text('Search'), findsNothing);
    await app.tap(find.text('3 days'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.byType(SourcesScreen));

    final row = app.server.notificationSources.single;
    expect(row['silence_days'], 3);
    expect(row['warning_hidden'], isFalse);
  });

  for (final (textScale, isColumn) in [(1.0, false), (2.0, true)]) {
    testApp('the buttons of a silent app at the font size $textScale', (
      tester,
      app,
    ) async {
      addSilentBank(app);
      await loadNunito(tester);
      await openSources(app, textScale: textScale);
      await app.waitFor(find.text('Check access'));

      expect(
        tester.getCenter(find.text('Enter balance')).dy >
            tester.getCenter(find.text('Check access')).dy,
        isColumn,
      );
    });
  }

  testApp('the user says after how many days to warn', (tester, app) async {
    addSilentBank(app);
    await openSources(app);
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('2 days'));
    await app.tap(find.text('7 days'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.byType(SourcesScreen));

    expect(app.server.notificationSources.single['silence_days'], 7);
  });

  testApp('from 40 notifications of a bank on the user is asked to remove '
      'them', (tester, app) async {
    addSilentBank(app);
    app.server.editFeed = null;
    final channel = app.notifications!..setShown({_bank: 39, 'com.other': 49});
    await openFeed(app);
    expect(find.text(_crowded), findsNothing);

    await app.act(() async => channel.setShown({_bank: 40}));
    await app.waitFor(find.text(_crowded));
    expect(
      find.text(
        '40 of them are on the phone. Swipe them away in the notification '
        'shade. Android keeps no more than 50 of one app: purchases over that '
        'are lost.',
      ),
      findsOne,
    );

    await app.act(() async => channel.setShown({_bank: 39}));
    await app.waitUntil(() => find.text(_crowded).evaluate().isEmpty);

    await app.tap(find.text('More'));
    await app.tap(find.text('Bank notifications'));
    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));
    expect(find.text(_crowded), findsNothing);
    await app.act(() async => channel.setShown({_bank: 41}));
    await app.waitFor(find.text(_crowded));
    await app.act(() async => channel.setShown(const {}));
    await app.waitUntil(() => find.text(_crowded).evaluate().isEmpty);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testApp('S-14: fits a small phone with large text ($locale)', (
      tester,
      app,
    ) async {
      addSilentBank(app);
      app.notifications!.setShown({_bank: 45});
      await loadNunito(tester);
      await openFeed(app, locale: locale, textScale: 2);
      await app.waitUntil(
        () =>
            find.byIcon(Icons.notifications_none_rounded).evaluate().length ==
            2,
      );

      expect(brokenWords(tester), isEmpty);
    });
  }
}

FeedView _withSilence(FeedView feed, String deviceId) => FeedView(
  rev: feed.rev,
  computedFor: feed.computedFor,
  current: feed.current,
  canSpend: feed.canSpend,
  warnings: [
    Silence(deviceId: deviceId, package: _bank, appLabel: 'My bank', days: 4),
  ],
);
