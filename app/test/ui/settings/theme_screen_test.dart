import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';

import '../../support/app_harness.dart';

void main() {
  Future<void> openTheme(WidgetTester tester, AppHarness app) async {
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.waitFor(find.text('Settings'));
    await app.tap(find.text('Settings'));
    await app.waitFor(find.text('Theme'));
    await app.tap(find.text('Theme'));
    await tester.pumpAndSettle();
  }

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(Scaffold).last)).brightness;

  testApp('a theme is used at once, without the server', (tester, app) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.goOffline();

    for (final (name, expected) in [
      ('Dark', Brightness.dark),
      ('Light', Brightness.light),
      ('Dark', Brightness.dark),
      ('Same as the system', Brightness.light),
    ]) {
      await app.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(brightness(tester), expected, reason: name);
    }
    expect(app.server.requests, isNot(contains('POST /v1/commands')));

    // The row follows, also when the look is the same.
    await app.tap(find.text('Light'));
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Light'), findsOneWidget);
  });

  testApp('the theme stays after a sign-out and a restart', (
    tester,
    app,
  ) async {
    await app.show();
    await app.signIn();
    await openTheme(tester, app);
    await app.tap(find.text('Dark'));

    await tester.runAsync(() => app.auth.signOut(confirmedUnsent: true));
    await app.waitFor(find.text('Server address'));
    expect(brightness(tester), Brightness.dark);

    await tester.pumpWidget(const SizedBox());
    app.restart();
    await app.show();
    expect(find.text('Server address'), findsOneWidget);
    expect(brightness(tester), Brightness.dark);
  });

  testApp('the theme follows the system until one is chosen', (
    tester,
    app,
  ) async {
    await app.show();
    expect(brightness(tester), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await app.signIn();
    await openTheme(tester, app);
    await app.tap(find.text('Light'));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.light);
  });
}
