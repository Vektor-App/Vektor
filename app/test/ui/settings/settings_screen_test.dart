import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/src/ui/settings/currency_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/auth/new_password_screen.dart';
import 'package:vektor_app/src/ui/settings/language_screen.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_app/src/ui/settings/time_zone_screen.dart';

import '../../support/app_harness.dart';

void main() {
  Future<void> openSettings(
    AppHarness app, {
    Locale locale = const Locale('en'),
  }) async {
    app.server.settings['threshold_primary'] = 120050;
    await app.show(locale: locale);
    await app.signIn();
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.waitFor(find.text('Settings'));
    await app.tap(find.text('Settings'));
    await app.waitFor(find.text('1,200.50'));
  }

  testApp('the language of the account changes texts and numbers', (
    tester,
    app,
  ) async {
    await openSettings(app);

    // Another device, AC-51.
    app.server.settings['language'] = 'ru';
    app.server.change();

    await app.waitFor(find.text('Настройки'));
    expect(find.text('1\u00A0200,50'), findsOneWidget);
    // The open screen stays open.
    expect(find.byType(SettingsScreen), findsOneWidget);

    await app.tap(find.text('Язык'));
    await tester.pumpAndSettle();
    await app.tap(find.text('English'));
    await app.submit();
    await app.waitFor(find.text('1,200.50'));
    expect(app.server.settings['language'], 'en');
  });

  testApp('the language of the account counts, not the one of the device', (
    tester,
    app,
  ) async {
    app.server.settings['language'] = 'en';
    await openSettings(app, locale: const Locale('ru'));

    // After the sign-out the one of the device again.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('Адрес сервера'));
  });

  testApp('the time zone and the threshold', (tester, app) async {
    await openSettings(app);

    await app.tap(find.text('Time zone'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Europe/Berlin'));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), 'kyiv');
    await tester.pump();
    await app.tap(find.text('Europe/Kyiv'));
    await tester.pumpAndSettle();
    await app.submit();
    await app.waitUntil(() => find.byType(TimeZoneScreen).evaluate().isEmpty);
    await tester.pumpAndSettle();
    expect(find.text('Europe/Kyiv'), findsOneWidget);

    await app.tap(find.text('Large expense from'));
    await tester.pumpAndSettle();
    final field = app.field('From this amount');
    expect(tester.widget<TextField>(field).controller!.text, '1200.50');
    await tester.enterText(field, '99,9');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('99.90'));

    expect(
      [for (final command in app.server.applied) command['payload']],
      [
        {'timeZone': 'Europe/Kyiv'},
        {
          'thresholds': {
            'primary': {'minor': 9990, 'currency': 'EUR'},
          },
        },
      ],
    );
  });

  testApp('without a connection a setting stays as it was', (
    tester,
    app,
  ) async {
    await openSettings(app);
    await app.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Русский'));
    await app.goOffline();

    await app.submit();

    await app.waitFor(find.text('Нужно соединение с сервером'));
    expect(app.server.requests, isNot(contains('POST /v1/commands')));
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
    await app.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Language'), findsOneWidget);
  });

  testApp('the password is changed from here', (tester, app) async {
    await openSettings(app);

    await app.tap(find.text('Change the password'));
    await tester.pumpAndSettle();

    expect(find.byType(NewPasswordScreen), findsOneWidget);
    expect(find.text('Current password'), findsOneWidget);
  });

  testApp('the main currency can be changed until there is an account', (
    tester,
    app,
  ) async {
    await openSettings(app);
    expect(find.text('EUR €'), findsOneWidget);
    await app.tap(find.text('Main currency'));
    await tester.pumpAndSettle();
    expect(find.byType(CurrencyScreen), findsOneWidget);
    await app.tap(find.text('EUR €'));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), 'jpy');
    await tester.pump();
    await app.tap(find.text('JPY ¥'));
    await tester.pumpAndSettle();
    expect(app.canSubmit, isFalse);
    await tester.enterText(app.field('Large expense from'), '30000');
    await tester.pump();
    await app.submit();
    await app.waitUntil(() => find.byType(CurrencyScreen).evaluate().isEmpty);
    await tester.pumpAndSettle();
    expect(app.server.applied.single['payload'], {
      'primaryCurrency': 'JPY',
      'thresholds': {
        'primary': {'minor': 30000, 'currency': 'JPY'},
      },
    });
    expect(find.text('JPY ¥'), findsOneWidget);

    // An archived one counts too, and the page of the settings follows.
    final account = app.server.addAccount('Old card');
    app.server.accounts[account]!['status'] = 'archived';
    app.server.change();
    await app.waitFor(find.text('there is already an account'));
    await app.tap(find.text('Main currency'));
    await tester.pumpAndSettle();
    expect(find.byType(CurrencyScreen), findsNothing);
    expect(find.text('JPY ¥'), findsOneWidget);
  });

  testApp('an account of another device stops the change of the currency', (
    tester,
    app,
  ) async {
    await openSettings(app);
    await app.tap(find.text('Main currency'));
    await tester.pumpAndSettle();
    await app.tap(find.text('EUR €'));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), 'jpy');
    await tester.pump();
    await app.tap(find.text('JPY ¥'));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Large expense from'), '30000');
    await tester.pump();
    app.server.addAccount('Card');

    await app.submit();

    await app.waitFor(
      find.text(
        'There is already an account, so the main currency stays as it was.',
      ),
    );
    expect(find.text('30000'), findsOneWidget);
  });

  testApp('a chosen language is shown at once and forgotten without saving', (
    tester,
    app,
  ) async {
    await openSettings(app);
    await app.tap(find.text('Language'));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(LanguageScreen));

    await app.tap(find.text('Русский'));
    expect(find.text('Сохранить'), findsOneWidget);
    expect(find.text('Язык'), findsNWidgets(2));
    expect(tester.state(find.byType(LanguageScreen)), same(state));

    await app.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('1,200.50'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });
}
