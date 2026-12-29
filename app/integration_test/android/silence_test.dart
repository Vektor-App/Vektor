import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:patrol/patrol.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/original_notification.dart';
import 'package:vektor_app/src/local/user_data.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../desktop/support.dart';
import 'support.dart';

/// The app of `tool/notification_poster`.
const _bank = 'app.vektor.poster';
const _off = 'Bank notifications are not being read';
const _silent = 'No notifications from Test bank for 4 days';
const _shown = '$_silent/Check access or enter the balance.';
const _crowded = 'Remove the notifications of Test bank';

void main() {
  patrolTest('S-14 a silent bank: a banner, and one notification of the phone '
      'when it is allowed; without the access the feed says it', ($) async {
    final (session, login) = await _start($, isAllowed: false);
    await $.platform.mobile.denyPermission();
    await http.post(
      Uri.parse('$seedAddress/earlier-sign-ins'),
      body: jsonEncode({'login': login, 'days': 5}),
    );
    await session.data.submit(
      RecordNotification(
        session.data.newCommandId(),
        sourceRef: session.data.newCommandId().value,
        notificationKey: 'a' * 64,
        package: _bank,
        postedAt: DateTime.now().toUtc().subtract(const Duration(days: 4)),
      ),
    );
    await waitFor($.tester, find.text(_silent));
    expect(find.text(_off), findsNothing);

    await ask('setSilent $_bank 4');
    expect(await ask('runWork silence'), isEmpty);

    await ask('letPost');
    expect(await ask('runWork silence'), _shown);
    await ask('clearOwn');
    expect(await ask('runWork silence'), isEmpty);

    // A new one ends the silence, the next one is another. An app that is gone
    // cannot send anything.
    await _show(1);
    await _waitUntilGone($.tester, find.text(_silent));
    expect(await ask('runWork silence'), isEmpty);
    await ask('setSilent $_bank 4');
    addTearDown(() => ask('setInstalled $_bank true'));
    await ask('setInstalled $_bank false');
    expect(await ask('runWork silence'), isEmpty);
    await ask('setInstalled $_bank true');
    expect(await ask('runWork silence'), _shown);

    await _show(2);
    await _waitUntil($.tester, () async => (await ask('ownShown')).isEmpty);

    await ask('access false');
    await _comeBack($.tester);
    await waitFor($.tester, find.text(_off));
  });

  patrolTest('S-14 the notification of the phone goes when the warning is '
      'hidden, the app is not read any more, or the user signs out', ($) async {
    final (session, _) = await _start($);
    final Session(:data) = session;
    Future<void> isGoneAfter(Future<void> Function() act) async {
      await ask('setSilent $_bank 4');
      expect(await ask('runWork silence'), _shown);
      await act();
      await _waitUntil($.tester, () async => (await ask('ownShown')).isEmpty);
    }

    await isGoneAfter(() => _save(data, isHidden: true));

    await _save(data);
    await _waitUntil(
      $.tester,
      () async => !(await data.notificationSources.first).single.warningHidden,
    );
    await isGoneAfter(
      () => data.submit(
        DeleteNotificationSource(data.newCommandId(), package: _bank),
      ),
    );

    await _save(data);
    await _waitUntil(
      $.tester,
      () async => (await ask('inbox')).contains(_bank),
    );
    await isGoneAfter(NotificationChannel().clear);
  });

  patrolTest('40 notifications of a bank on the phone are said, until some of '
      'them are removed', ($) async {
    await _start($);
    // Android adds a summary of its own, which counts in its limit too.
    for (var id = 1; id <= 38; id++) {
      await _show(id);
    }
    await _comeBack($.tester);
    expect(find.text(_crowded), findsNothing);

    await _show(39);
    await _comeBack($.tester);
    await waitFor($.tester, find.text(_crowded));

    await ask('clear');
    await _comeBack($.tester);
    await _waitUntilGone($.tester, find.text(_crowded));
  });

  patrolTest('the old texts are deleted when nothing is caught', ($) async {
    final (session, _) = await _start($);
    Future<int> count() async =>
        (await session.db.select(session.db.originalNotifications).get())
            .length;
    final id = session.data.newCommandId();
    await session.db.saveOriginal(
      OriginalNotification(
        sourceRef: id.value,
        package: _bank,
        key: 'old',
        text: 'old',
        postedAt: DateTime.now().toUtc().subtract(const Duration(days: 92)),
        isRecognized: false,
      ),
      UpdateSettings(id),
    );
    expect(await count(), 1);

    await ask('runWork purge');

    await _waitUntil($.tester, () async => await count() == 0);
  });
}

/// A user who reads the bank on this phone. With [isAllowed] Vektor may show
/// notifications.
Future<(Session, String login)> _start(
  PatrolIntegrationTester $, {
  bool isAllowed = true,
}) async {
  final client = http.Client();
  addTearDown(client.close);
  addTearDown(() async {
    await ask('clear');
    await ask('access false');
  });
  final login = 'alex-${SecureRandomSource().uuid()}';
  await seed(client, login);
  if (isAllowed) await ask('letPost');
  await ask('access true');
  await openApp($.tester, login);
  await waitFor($.tester, find.byType(CanSpendBlock));

  final auth = AppScope.of($.tester.element(find.byType(Navigator).first)).auth;
  final Session(:data) = (auth.state as SignedIn).session;
  await _save(data);
  await _waitUntil($.tester, () async => (await ask('inbox')).contains(_bank));

  return ((auth.state as SignedIn).session, login);
}

Future<void> _save(UserData data, {bool isHidden = false}) async => data.submit(
  SaveNotificationSource(
    data.newCommandId(),
    package: _bank,
    appLabel: 'Test bank',
    templateId: null,
    accountId: (await data.accounts.first).single.id,
    silenceDays: defaultSilenceDays,
    warningHidden: isHidden,
  ),
);

Future<void> _show(int id) => ask(
  'show ${base64Encode(utf8.encode(jsonEncode({'id': id, 'title': 'Bank', 'text': 'News $id'})))}',
);

/// The user looks at the list of the notifications and closes it.
Future<void> _comeBack(WidgetTester tester) async {
  bool isInFront() =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  await ask('openShade');
  await _waitUntil(tester, () => !isInFront());
  await ask('closeShade');
  await _waitUntil(tester, isInFront);
  await ask('settle');
  await tester.pumpAndSettle();
}

Future<void> _waitUntilGone(WidgetTester tester, Finder finder) =>
    _waitUntil(tester, () => finder.evaluate().isEmpty);

Future<void> _waitUntil(
  WidgetTester tester,
  FutureOr<bool> Function() isDone,
) async {
  final waited = Stopwatch()..start();

  while (!await isDone()) {
    if (waited.elapsed > const Duration(minutes: 1)) fail('Waited too long');

    await tester.pump(const Duration(milliseconds: 50));
  }
}
