import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:vektor_app/main.dart' as app;

import '../../test/capture/notification_channel_contract.dart';
import 'support.dart';

void main() {
  for (final MapEntry(key: name, value: check)
      in notificationChannelContract.entries) {
    patrolTest('NotificationChannel: $name', ($) async {
      final phone = AndroidPhone();
      await phone.setAccess(isGranted: false);
      await ask('clear');
      await ask('keepInbox');
      // Else the first app makes Android ask for it, and its question stays on
      // the screen for the next test, which can be lost then.
      await ask('letPost');

      await check(phone);
    });
  }

  patrolTest('the capture runs until no app is chosen', ($) async {
    final phone = AndroidPhone();
    await ask('clear');
    await ask('keepInbox');
    await phone.setAccess(isGranted: true);
    await phone.channel.setWatchedPackages([phone.package]);
    expect(await ask('isCapturing'), 'false');

    await phone.post('one', title: 'Bank', text: 'paid_30');
    await phone.settle();
    expect(await ask('isCapturing'), 'true');

    await phone.channel.setWatchedPackages([]);
    expect(await ask('isCapturing'), 'false');
  });

  patrolTest('the access is known when the user comes back from the settings', (
    $,
  ) async {
    await app.main();
    await $.pump();
    final phone = AndroidPhone();
    await phone.setAccess(isGranted: false);
    final seen = StreamIterator(phone.channel.accessGranted);
    await seen.moveNext();
    expect(seen.current, isFalse);

    await phone.channel.openAccessSettings();
    await _waitFor(AppLifecycleState.paused);
    await ask('allow');
    await ask('back');

    await seen.moveNext();
    expect(seen.current, isTrue);
    await seen.cancel();
    await phone.setAccess(isGranted: false);
  });
}

Future<void> _waitFor(AppLifecycleState state) async {
  while (WidgetsBinding.instance.lifecycleState != state) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
