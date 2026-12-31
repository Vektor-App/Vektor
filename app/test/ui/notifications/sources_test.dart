import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/ui/import/statement_screen.dart';
import 'package:vektor_app/src/ui/notifications/connect_screen.dart';
import 'package:vektor_app/src/ui/notifications/source_screen.dart';
import 'package:vektor_app/src/ui/notifications/sources_screen.dart';
import 'package:vektor_app/src/ui/templates/rerun_screen.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../templates/templates_support.dart';

const _bank = 'com.bank';
const _apps = [
  AppInfo(package: _bank, appLabel: 'My bank'),
  AppInfo(package: 'com.other', appLabel: 'Other bank'),
];

OriginalNotification _original(String text) => OriginalNotification(
  sourceRef: '00000000-0000-4000-a009-000000000001',
  package: _bank,
  key: text,
  text: text,
  postedAt: DateTime.utc(2026, 12, 24, 9),
  isRecognized: false,
);

/// Opens the list from "More".
Future<void> openSources(
  AppHarness app, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await app.show(size: size, textScale: textScale);
  await app.signIn();
  await app.tap(find.text('More'));
  await app.tap(find.text('Bank notifications'));
  await app.waitFor(find.byType(SourcesScreen));
}

void main() {
  FakeNotificationChannel granted() =>
      FakeNotificationChannel(apps: _apps)..setAccess(isGranted: true);

  testApp('S-14c: without a source there are the words and the way to '
      'connect', (tester, app) async {
    app.notifications = granted();
    await openSources(app);

    await app.waitFor(find.text('No banking apps connected'));
    await app.tap(find.text('Connect'));
    await app.waitFor(find.byType(ConnectScreen));
    expect(find.text('What the app will read'), findsOneWidget);
  });

  testApp('S-14c: another device says that this is only for Android', (
    tester,
    app,
  ) async {
    await openSources(app);

    expect(
      find.text('Auto-entry from notifications is available only on Android'),
      findsOneWidget,
    );
    expect(find.text('Connect'), findsNothing);

    await app.tap(find.text('Import a statement'));
    await app.waitFor(find.byType(StatementScreen));
  });

  testApp('S-14c: an app that has sent nothing says never', (
    tester,
    app,
  ) async {
    app.notifications = granted();
    final card = app.server.addAccount('Card');
    app.server
      ..addSource(
        _bank,
        deviceId: app.storage.deviceId,
        appLabel: 'My bank',
        accountId: card,
      )
      ..addSource('com.far', deviceId: 'other', appLabel: 'Far bank');
    await openSources(app);
    await app.waitFor(find.text('My bank'));

    expect(find.text('never'), findsOneWidget);
    expect(find.text('read'), findsOneWidget);
    expect(find.text('Card, no template yet'), findsOneWidget);
    // It is read on another phone.
    expect(find.text('Far bank'), findsNothing);
    expect(find.text('Each phone has its own list of apps.'), findsOneWidget);
  });

  testApp('S-25b: AC-133: the account that is hidden is not named', (
    tester,
    app,
  ) async {
    app.notifications = granted();
    app.server
      ..turnOnSecond()
      ..addAccount('Card')
      ..turnOffSecond()
      ..addSource(
        _bank,
        deviceId: app.storage.deviceId,
        appLabel: 'My bank',
        accountId: app.server.addAccount('Crowns', isSecond: true),
      );
    await openSources(app);
    await app.waitFor(find.text('Second currency, no template yet'));
    const recorded = 'Its notifications are still recorded.';
    expect(find.textContaining(recorded), findsOneWidget);
    expect(find.textContaining('Crowns'), findsNothing);
    expect(find.textContaining('Not bound'), findsNothing);

    await app.tap(find.text('My bank'));
    await app.waitFor(find.byType(SourceScreen));
    await app.settle();
    expect(find.textContaining(recorded), findsOneWidget);
    expect(find.textContaining('Crowns'), findsNothing);
  });

  testApp('the last notification and what was not kept are shown', (
    tester,
    app,
  ) async {
    app.notifications = granted();
    app.server.addSource(
      _bank,
      deviceId: app.storage.deviceId,
      appLabel: 'My bank',
      lastNotificationAt: '2026-12-24T10:05:00.000Z',
    );
    await openSources(app);
    await app.act(
      () => app.session.db.saveDropped(
        _original('code'),
        LocalDate(2026, 12, 24),
      ),
    );

    await app.waitFor(find.text('Notifications skipped in 90 days: 1'));
    expect(find.text('codes and skipped words'), findsOneWidget);
    expect(find.text('today 11:05'), findsOneWidget);
    expect(find.text('Not bound to an account, no template yet'), findsOne);

    await app.tap(find.text('My bank'));
    await app.waitFor(find.textContaining('one-time code'));
  });

  testApp('access that is switched off later is seen, and can be restored', (
    tester,
    app,
  ) async {
    final channel = app.notifications = granted();
    app.server.addSource(
      _bank,
      deviceId: app.storage.deviceId,
      appLabel: 'My bank',
    );
    await openSources(app);
    await app.waitFor(find.text('read'));

    await app.act(() async => channel.setAccess(isGranted: false));
    await app.waitFor(find.text('Bank notifications are not being read'));
    expect(find.text('not read'), findsOneWidget);

    await app.tap(find.text('Restore'));
    await app.waitFor(find.text('Give access to notifications'));
    await app.tap(find.text('Open the settings'));
    expect(channel.openedSettings, 1);
    await app.act(() async => channel.setAccess(isGranted: true));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Done, continue'));

    await app.waitFor(find.byType(SourcesScreen));
    expect(find.text('Bank notifications are not being read'), findsNothing);
    expect(find.text('read'), findsOneWidget);
  });

  testApp('an app that is not on the phone any more is not read', (
    tester,
    app,
  ) async {
    app.notifications = granted();
    app.server.addSource(
      'com.gone',
      deviceId: app.storage.deviceId,
      appLabel: 'Old bank',
    );
    await openSources(app);

    await app.waitFor(find.text('This app is not on the phone any more.'));
    expect(find.text('not read'), findsOneWidget);

    await app.tap(find.text('Old bank'));
    await app.waitFor(find.textContaining('If you do not need it'));
    expect(find.text('This app is not on the phone any more.'), findsOneWidget);
    expect(find.text('Stop reading this app'), findsOneWidget);
  });

  testApp('an app is not read any more after a question', (tester, app) async {
    final channel = app.notifications = granted();
    app.server.addSource(
      _bank,
      deviceId: app.storage.deviceId,
      appLabel: 'My bank',
    );
    await openSources(app);
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Stop reading this app'));
    await app.waitFor(find.text('Stop reading this app?'));
    expect(app.server.notificationSources, hasLength(1));

    await app.tap(find.text('Stop reading'));
    await app.waitFor(find.text('No banking apps connected'));
    expect(app.server.notificationSources, isEmpty);

    // Only the phone can take the access back.
    await app.waitFor(find.text('Vektor still has access to notifications'));
    await app.tap(find.text('Open the settings'));
    expect(channel.openedSettings, 1);
  });

  testApp('a new account leaves the warnings as they are', (tester, app) async {
    app.notifications = granted();
    final card = app.server.addAccount('Card');
    app.server.addAccount('Cash');
    app.server.addSource(
      _bank,
      deviceId: app.storage.deviceId,
      appLabel: 'My bank',
      silenceDays: 9,
      warningHidden: true,
    );
    await openSources(app);
    await app.tap(find.text('My bank'));
    await app.tap(find.text('Choose'));
    await app.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitFor(find.byType(SourcesScreen));

    final row = app.server.notificationSources.single;
    expect(row['account_id'], card);
    expect(row['silence_days'], 9);
    expect(row['warning_hidden'], isTrue);
  });

  testApp('the account of an app turns its saved notifications into '
      'transactions', (tester, app) async {
    app
      ..notifications = granted()
      ..parser = const PatientRunner();
    final card = app.server.addAccount('Card');
    app.server.addAccount('Cash');
    final template = app.server.addTemplate(templateOf(purchase));
    app.server.addSource(
      _bank,
      deviceId: app.storage.deviceId,
      appLabel: 'My bank',
      templateId: template,
    );
    await openSources(app);
    final db = app.session.db;
    await app.act(() async {
      await db.saveOriginal(
        _original(purchase),
        UpdateSettings(app.session.data.newCommandId()),
      );
      // Only the text is needed.
      await db.delete(db.outbox).go();
    });
    await app.tap(find.text('My bank'));
    await app.waitFor(find.text('Choose the account.'));
    expect(app.canSubmit, isFalse);

    await app.tap(find.text('Choose'));
    await app.tap(find.text('Card'));
    await tester.pumpAndSettle();
    await app.submit();

    await app.waitFor(find.byType(RerunScreen));
    await app.waitFor(find.text('1 new transaction'));
    expect(app.server.notificationSources.single['account_id'], card);
  });
}
