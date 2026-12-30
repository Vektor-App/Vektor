import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:patrol/patrol.dart';
import 'package:vektor_app/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../desktop/support.dart';
import 'support.dart';

void main() {
  // An app that every phone has.
  const chosen = 'Settings';

  patrolTest('S-13 the setup stops without the access, and goes on with it; a '
      'refused permission changes nothing', ($) async {
    final tester = $.tester;
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    await seed(client, login);
    await ask('access false');
    await openApp(tester, login);

    Future<void> tap(String text) async {
      await waitFor(tester, find.text(text));
      await tester.tap(find.text(text));
      await tester.pump();
    }

    await tap('More');
    await tap('Bank notifications');
    await tap('Connect');
    await tap('Continue');
    await tap('Done, continue');

    await tap('Open the settings');
    await _waitForState(AppLifecycleState.paused);
    await ask('back');
    await waitFor(tester, find.text('Access not granted'));

    await tap('Open the settings');
    await _waitForState(AppLifecycleState.paused);
    await ask('allow');
    await ask('back');
    // The app was not started again.
    await waitFor(tester, find.text('Access granted'));

    await tap('Continue');
    await tap('Done, continue');
    await waitFor(tester, find.text('Search'));
    await tester.enterText(field('Search'), 'settin');
    await tester.pumpAndSettle();
    await tap(chosen);
    await tap('Read 1 app');

    expect(
      await $.platform.mobile.isPermissionDialogVisible(
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
    );
    await $.platform.mobile.denyPermission();

    await waitFor(tester, find.text('Last notification'));
    expect(find.text(chosen), findsOneWidget);
    expect(find.text('read'), findsOneWidget);
    expect(await NotificationChannel().isAccessGranted(), isTrue);

    // The next test finds nobody signed in.
    await tester.tap(find.byTooltip('Back'));
    await tap('Data and account');
    await tap('Sign out');
    await waitFor(tester, find.text('Server address'));
    await ask('access false');
  });
}

Future<void> _waitForState(AppLifecycleState state) async {
  while (WidgetsBinding.instance.lifecycleState != state) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
