import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/notifications/connect_screen.dart';
import 'package:vektor_app/src/ui/notifications/sources_screen.dart';
import 'package:vektor_app/testing.dart';

import '../../support/app_harness.dart';
import '../templates/templates_support.dart';
import 'sources_test.dart' show openSources;

const _apps = [
  AppInfo(package: 'com.bank', appLabel: 'Bank app'),
  AppInfo(package: 'com.chat', appLabel: 'Chat'),
  AppInfo(package: 'com.savings', appLabel: 'Savings bank'),
];

/// Fails until [isFixed].
class _BrokenList extends FakeNotificationChannel {
  var isFixed = false;

  @override
  Future<List<AppInfo>> listApps() async =>
      isFixed ? _apps : throw Exception('no answer');
}

void main() {
  FakeNotificationChannel phone({bool isGranted = false}) =>
      FakeNotificationChannel(apps: _apps)..setAccess(isGranted: isGranted);

  /// The choice of the apps, with the access.
  Future<void> openChoice(AppHarness app) async {
    app.notifications ??= phone(isGranted: true);
    await openSources(app);
    await app.tap(find.text('Connect'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.waitFor(find.text('Bank app'));
  }

  testApp('S-13: the setup stops at the access, and goes on when it is '
      'granted', (tester, app) async {
    final channel = app.notifications = phone();
    final card = app.server.addAccount('Card');
    await openSources(app);
    await app.tap(find.text('Connect'));
    await app.waitFor(find.textContaining('without the text'));
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Allow restricted settings'));
    await app.tap(find.text('Open the settings'));
    expect(channel.openedAppSettings, 1);

    await app.tap(find.text('Done, continue'));
    await app.waitFor(find.text('Give access to notifications'));
    expect(find.text('Access not granted'), findsNothing);
    await app.tap(find.text('Open the settings'));
    await app.waitFor(find.text('Access not granted'));
    expect(channel.openedSettings, 1);
    expect(find.text('Continue'), findsNothing);

    await app.act(() async => channel.setAccess(isGranted: true));
    await app.waitFor(find.text('Access granted'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.tap(find.text('Bank app'));
    await app.tap(find.text('Read 1 app'));

    await app.waitFor(find.byType(SourcesScreen));
    await app.waitFor(find.text('Bank app'));
    final source = app.server.notificationSources.single;
    expect(source['package'], 'com.bank');
    expect(source['app_label'], 'Bank app');
    expect(source['device_id'], app.storage.deviceId);
    // The only one.
    expect(source['account_id'], card);
    expect(source['template_id'], isNull);
  });

  testApp('a refused access leads to the restricted settings and back', (
    tester,
    app,
  ) async {
    app.notifications = phone();
    await openSources(app);
    await app.tap(find.text('Connect'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.tap(find.text('Open the settings'));
    await app.waitFor(find.text('Access not granted'));

    await app.tap(find.text('Allow restricted settings'));
    await app.waitFor(find.text('Tap the three dots at the top.'));
    await app.act(() => tester.binding.handlePopRoute());
    await app.waitFor(find.text('Access not granted'));

    // Every step back, then out of it.
    for (final title in [
      'Allow restricted settings',
      'What the app will read',
    ]) {
      await app.act(() => tester.binding.handlePopRoute());
      await app.waitFor(find.text(title));
    }
    await app.act(() => tester.binding.handlePopRoute());
    await app.waitFor(find.text('No banking apps connected'));
    expect(find.byType(ConnectScreen), findsNothing);
  });

  testApp('every step can be put off', (tester, app) async {
    final channel = app.notifications = phone();
    await openSources(app);

    for (var steps = 0; steps < 5; steps++) {
      await app.tap(find.text('Connect'));
      await app.waitFor(find.byType(ConnectScreen));
      channel.setAccess(isGranted: false);
      for (final next in [
        'Continue',
        'Done, continue',
        'Continue',
        'Done, continue',
      ].take(steps)) {
        if (find.text('Give access to notifications').evaluate().isNotEmpty) {
          await app.act(() async => channel.setAccess(isGranted: true));
        }
        await app.tap(find.text(next));
      }

      await app.tap(find.text('Not now'));
      await app.waitUntil(
        () => find.byType(ConnectScreen).evaluate().isEmpty,
        reason: 'step $steps is left',
      );
      expect(find.text('No banking apps connected'), findsOneWidget);
    }
    expect(app.server.notificationSources, isEmpty);
  });

  testApp('a refused access is seen on a small phone', (tester, app) async {
    app.notifications = phone();
    await openSources(app, size: const Size(320, 568), textScale: 2);
    await app.tap(find.text('Connect'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.tap(find.text('Open the settings'));
    await app.waitFor(find.text('Access not granted'));
    await tester.pumpAndSettle();

    expect(find.text('Access not granted').hitTestable(), findsOneWidget);
  });

  testApp('an app that is installed meanwhile is there after the return, the '
      'choice stays', (tester, app) async {
    app.server.addAccount('Card');
    final channel = app.notifications = phone(isGranted: true);
    await openChoice(app);
    await app.tap(find.text('Bank app'));

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.paused);
    channel.apps = const [
      AppInfo(package: 'com.new', appLabel: 'New bank'),
      ..._apps,
    ];
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await app.waitFor(find.text('New bank'));
    await app.tap(find.text('New bank'));
    await app.tap(find.text('Read 2 apps'));
    await app.waitFor(find.byType(SourcesScreen));
    expect(app.server.notificationSources, hasLength(2));
  });

  testApp('without the access another app begins with it', (tester, app) async {
    app.server
      ..addAccount('Card')
      ..addSource(
        'com.bank',
        deviceId: app.storage.deviceId,
        appLabel: 'Bank app',
      );
    final channel = app.notifications = phone();
    await app.show();
    await app.signIn();
    await app.tap(find.text('More'));
    await app.waitFor(find.text('No access'));
    expect(find.text('1 app is read'), findsNothing);

    await app.tap(find.text('Bank notifications'));
    await app.tap(find.text('Connect another app'));
    await app.waitFor(find.text('Give access to notifications'));
    await app.act(() async => channel.setAccess(isGranted: true));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.tap(find.text('Chat'));

    // It is taken back before the end.
    await app.act(() async => channel.setAccess(isGranted: false));
    await app.tap(find.text('Read 1 app'));
    await app.waitFor(
      find.text('Saved. Vektor has no access to notifications'),
    );
  });

  testApp('with the access there is nothing to unlock', (tester, app) async {
    await openChoice(app);

    expect(find.text('Chat'), findsOneWidget);
    expect(find.textContaining('notifications today'), findsNothing);
  });

  testApp('each app gets its account and its template', (tester, app) async {
    app.server.addAccount('Card');
    final savings = app.server.addAccount('Savings account');
    final template = app.server.addTemplate(templateOf(purchase));
    await openChoice(app);
    expect(find.text('Choose at least one app.'), findsOneWidget);

    await app.tap(find.text('Savings bank'));
    expect(find.text('Choose the account of Savings bank.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Without a template'), findsOneWidget);
    await app.tap(find.text('Choose'));
    await app.tap(find.text('Savings account'));
    await tester.pumpAndSettle();

    await app.tap(find.text('Bank app'));
    // The template of that app is taken by itself.
    expect(find.text('The template of this app'), findsOneWidget);
    await app.tap(find.text('Choose'));
    await app.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Read 2 apps'));
    await app.waitFor(find.byType(SourcesScreen));

    final rows = {
      for (final row in app.server.notificationSources) row['package']: row,
    };
    expect(rows, hasLength(2));
    expect(rows['com.savings']!['account_id'], savings);
    expect(rows['com.savings']!['template_id'], isNull);
    expect(rows['com.bank']!['template_id'], template);
  });

  testApp('an app is found by its name, and one that is read is not in the '
      'list', (tester, app) async {
    app.notifications = phone(isGranted: true);
    app.server
      ..addAccount('Card')
      ..addSource(
        'com.bank',
        deviceId: app.storage.deviceId,
        appLabel: 'Bank app',
      );
    await openSources(app);
    await app.tap(find.text('Connect another app'));
    await app.waitFor(find.text('Chat'));
    expect(find.text('Bank app'), findsNothing);
    // The phone has asked with the first one.
    expect(find.textContaining('the phone may ask'), findsNothing);

    await typeIn(app, 'Search', 'saV');
    expect(find.text('Chat'), findsNothing);
    expect(find.text('Savings bank'), findsOneWidget);
    await typeIn(app, 'Search', 'xyz');
    expect(find.text('Nothing found'), findsOneWidget);
  });

  testApp('the button is seen under a long list, wherever it is '
      'scrolled to', (tester, app) async {
    app.server.addAccount('Card');
    app.notifications = FakeNotificationChannel(
      apps: [
        for (var i = 10; i < 99; i++)
          AppInfo(package: 'com.app$i', appLabel: 'App $i'),
        ..._apps,
      ],
    )..setAccess(isGranted: true);
    await openChoice(app);
    await app.tap(find.text('App 11'));

    final buttons = [find.text('Read 1 app'), find.text('Not now')];
    for (final button in buttons) {
      expect(button.hitTestable(), findsOneWidget);
    }
    await tester.ensureVisible(find.text('Savings bank'));
    await tester.pumpAndSettle();
    for (final button in buttons) {
      expect(button.hitTestable(), findsOneWidget);
    }
  });

  testApp('the buttons leave room for the list on a small phone with a large '
      'font, and for the search over the keyboard', (tester, app) async {
    app.notifications = FakeNotificationChannel(
      apps: [
        for (var i = 10; i < 40; i++)
          AppInfo(package: 'com.app$i', appLabel: 'App $i'),
        ..._apps,
      ],
    )..setAccess(isGranted: true);
    await openChoice(app);
    tester.view.physicalSize = const Size(320, 568);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();
    // The buttons have one of their own.
    final list = find.byType(SingleChildScrollView).hitTestable().first;
    final notNow = find.text('Not now');

    expect(notNow.hitTestable(), findsOneWidget);
    expect(tester.getSize(list).height, greaterThan(568 / 2));

    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    await tester.ensureVisible(app.field('Search'));
    await tester.pumpAndSettle();
    expect(app.field('Search').hitTestable(), findsOneWidget);
    expect(tester.getSize(list).height, greaterThan(200));
    await tester.ensureVisible(notNow);
    await tester.pumpAndSettle();
    expect(notNow.hitTestable(), findsOneWidget);
  });

  testApp('without an account one is added in place', (tester, app) async {
    await openChoice(app);
    await app.tap(find.text('Bank app'));

    await app.waitFor(find.text('Add an account'));
    expect(app.canSubmit, isFalse);
    app.server
      ..addAccount('Card')
      ..change();
    await app.waitFor(find.text('Card'));
    expect(app.canSubmit, isTrue);
  });

  testApp('after a lost connection the choice stays and is sent again', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openChoice(app);
    await app.tap(find.text('Bank app'));
    await app.goOffline();
    await app.tap(find.text('Read 1 app'));
    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.notificationSources, isEmpty);

    await app.goOnline();
    await app.tap(find.text('Read 1 app'));
    await app.waitFor(find.byType(SourcesScreen));
    expect(app.server.notificationSources, hasLength(1));
  });

  testApp('a list of apps that cannot be read is asked for again', (
    tester,
    app,
  ) async {
    final channel = _BrokenList()..setAccess(isGranted: true);
    app.notifications = channel;
    await openSources(app);
    await app.tap(find.text('Connect'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));
    await app.waitFor(find.text('The list of apps could not be read'));

    channel.isFixed = true;
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Bank app'));
  });

  group('the last step of the setup', () {
    Future<void> openSetup(AppHarness app, String step) async {
      app.server.settings['setup_step'] = step;
      await app.show();
      await app.signIn();
    }

    testApp('offers the notifications on Android', (tester, app) async {
      app
        ..notifications = phone(isGranted: true)
        ..server.addAccount('Card');
      await openSetup(app, 'income');
      await app.waitFor(find.text('Step 5 of 6'));
      await app.tap(find.text('Later'));
      await app.waitFor(find.text('Let the balance update itself'));
      expect(app.server.settings['setup_step'], 'notifications');

      await app.tap(find.text('Connect notifications'));
      await app.act(() => tester.binding.handlePopRoute());
      await app.waitFor(find.text('Let the balance update itself'));
      expect(app.server.settings['setup_step'], 'notifications');

      await app.tap(find.text('Connect notifications'));
      await app.tap(find.text('Continue'));
      await app.tap(find.text('Continue'));
      await app.tap(find.text('Done, continue'));
      await app.tap(find.text('Bank app'));
      await app.tap(find.text('Read 1 app'));
      await app.waitFor(find.byType(MainScreen));
      await app.waitUntil(
        () => find.byType(ConnectScreen).evaluate().isEmpty,
        reason: 'the screen closes by itself',
      );
      expect(app.server.settings['setup_step'], 'done');
      expect(app.server.notificationSources, hasLength(1));
    });

    for (final (name, steps) in [
      ('the first step', <String>[]),
      ('the choice of the apps', ['Continue', 'Continue', 'Done, continue']),
    ]) {
      testApp('is skipped from $name, also after a lost connection', (
        tester,
        app,
      ) async {
        app.notifications = phone(isGranted: true);
        await openSetup(app, 'notifications');
        await app.tap(find.text('Connect notifications'));
        for (final step in steps) {
          await app.tap(find.text(step));
        }

        await app.goOffline();
        await app.tap(find.text('Skip').last);
        await app.waitFor(find.text('Server connection needed'));
        expect(app.server.settings['setup_step'], 'notifications');

        await app.goOnline();
        await app.tap(find.text('Skip').last);
        await app.waitUntil(
          () => find.byType(ConnectScreen).evaluate().isEmpty,
          reason: 'the screen closes by itself',
        );
        await app.waitFor(find.byType(MainScreen));
        expect(app.server.settings['setup_step'], 'done');
        expect(app.server.notificationSources, isEmpty);
      });
    }

    for (final (name, channel, shown) in [
      ('is read', _SlowList(), 'Loading your data'),
      ('cannot be read', _BrokenList(), 'The list of apps could not be read'),
    ]) {
      testApp('is skipped while the list of the apps $name, also after a lost '
          'connection', (tester, app) async {
        app.notifications = channel..setAccess(isGranted: true);
        await openSetup(app, 'notifications');
        await app.tap(find.text('Connect notifications'));
        for (final step in ['Continue', 'Continue', 'Done, continue']) {
          await app.tap(find.text(step));
        }
        // The list is never read: `waitFor` would wait for it as well.
        Future<void> see(String text) async {
          await app.waitUntil(() => find.text(text).evaluate().isNotEmpty);
          await tester.pump(const Duration(seconds: 1));
        }

        await see(shown);
        expect(find.text('Not now'), findsNothing);

        await app.goOffline();
        await app.tap(find.text('Skip'));
        await see('Server connection needed');
        await app.goOnline();
        await app.tap(find.text('Skip'));
        await app.waitFor(find.byType(MainScreen));
        expect(app.server.settings['setup_step'], 'done');
        expect(app.server.notificationSources, isEmpty);
      });
    }

    testApp('can be skipped, or left for the step before', (tester, app) async {
      app.notifications = phone();
      await openSetup(app, 'notifications');
      await app.waitFor(find.text('Step 6 of 6'));
      expect(find.textContaining('“More”, “Bank'), findsOneWidget);
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('Step 5 of 6'));
      await app.tap(find.text('Later'));
      await app.waitFor(find.text('Step 6 of 6'));

      await app.tap(find.text('Skip'));
      await app.waitFor(find.byType(MainScreen));
      expect(app.server.settings['setup_step'], 'done');
    });

    testApp('is not there on another device', (tester, app) async {
      await openSetup(app, 'notifications');
      await app.waitFor(find.text('Step 5 of 5'));
      await app.tap(find.text('Later'));

      await app.waitFor(find.byType(MainScreen));
      expect(app.server.settings['setup_step'], 'done');
    });
  });
}

/// The list never comes.
class _SlowList extends FakeNotificationChannel {
  @override
  Future<List<AppInfo>> listApps() => Completer<List<AppInfo>>().future;
}
