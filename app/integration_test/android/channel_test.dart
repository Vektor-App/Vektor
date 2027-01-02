import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/app_icon/android_app_icon.dart';
import 'package:vektor_app/src/ui/palettes.dart';
import 'package:vektor_app/testing.dart';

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

  // The change would close the app under the settings.
  patrolTest('S-34 the icon stays while the settings of the phone are open', (
    $,
  ) async {
    await app.main();
    await $.pump();
    const icon = AndroidAppIcon();
    await icon.show(AppPalette.forest);

    await NotificationChannel().openAppSettings();
    await _waitFor(AppLifecycleState.paused);
    await ask('settle');
    expect(await ask('icons'), 'ic_launcher');

    await ask('back');
    await _waitFor(AppLifecycleState.resumed);
    await icon.show(AppPalette.warmRoad);
  });
}

Future<void> _waitFor(AppLifecycleState state) async {
  while (WidgetsBinding.instance.lifecycleState != state) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
