import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/auth/sign_in_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/palettes.dart';

import '../../support/app_harness.dart';

const _login = 'POST /v1/auth/login';

void main() {
  /// Fills the form, the last field with [withPassword].
  Future<void> fill(
    WidgetTester tester,
    AppHarness app, {
    String address = 'vektor.example.org',
    String withPassword = password,
  }) async {
    await app.show();
    await tester.enterText(app.field('Server address'), address);
    await tester.enterText(app.field('Login'), 'alex');
    await tester.enterText(app.field('Password'), withPassword);
    await tester.pump();
  }

  String typedPassword(WidgetTester tester, AppHarness app) =>
      tester.widget<TextField>(app.field('Password')).controller!.text;

  testApp('needs an address and a login', (tester, app) async {
    await app.show();
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter the server address.'), findsOneWidget);

    await tester.enterText(app.field('Server address'), 'vektor.example.org');
    await tester.pump();
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter the login.'), findsOneWidget);

    await tester.enterText(app.field('Login'), 'alex');
    await tester.pump();
    expect(find.text('Enter the login.'), findsNothing);

    expect(app.canSubmit, isTrue);
    await app.submit();
    expect(find.text('Enter the password.'), findsOneWidget);
    expect(app.server.requests, isEmpty);
  });

  testApp('Enter in the last field signs in', (tester, app) async {
    await fill(tester, app);

    await tester.showKeyboard(app.field('Password'));
    await app.act(() => tester.testTextInput.receiveAction(TextInputAction.go));
    await app.waitFor(find.byType(MainScreen));
  });

  testApp('the fields are locked during the sign-in', (tester, app) async {
    await fill(tester, app, withPassword: 'wrong horse');
    final answer = Completer<void>();
    app.server.before = (_) => answer.future;
    List<bool?> enabled() => [
      for (final field in tester.widgetList<TextField>(find.byType(TextField)))
        field.enabled,
    ];

    await app.submit();
    expect(find.text('Signing in'), findsOneWidget);
    expect(enabled(), [false, false, false]);

    answer.complete();
    await app.waitFor(find.text('Wrong login or password'));
    expect(enabled(), [true, true, true]);
  });

  for (final (withEnter, code, message) in [
    (true, 'wrongCredentials', 'Wrong login or password'),
    (false, 'wrongCredentials', 'Wrong login or password'),
    (
      true,
      'temporaryPasswordExpired',
      'Temporary password expired, ask the administrator',
    ),
  ]) {
    testApp('after $code the password can be typed at once, '
        '${withEnter ? 'Enter' : 'the button'}', (tester, app) async {
      await fill(tester, app, withPassword: 'wrong horse');
      app.server.refusal = (401, code, const {});
      if (withEnter) {
        await tester.showKeyboard(app.field('Password'));
        await app.act(
          () => tester.testTextInput.receiveAction(TextInputAction.go),
        );
      } else {
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pump();
        await app.submit();
      }
      await app.waitFor(find.text(message));

      await app.waitUntil(() => app.isTypingIn('Password'));
      expect(typedPassword(tester, app), isEmpty);
    });
  }

  testApp('what was found before sending can be typed at once', (
    tester,
    app,
  ) async {
    await fill(tester, app, address: 'http://', withPassword: '');

    await app.submit();
    await tester.pump();
    expect(app.isTypingIn('Server address'), isTrue);

    await tester.enterText(app.field('Server address'), 'vektor.example.org');
    await tester.pump();
    await app.submit();
    await tester.pump();
    expect(app.isTypingIn('Password'), isTrue);
  });

  testApp('without a connection no field asks to be typed in', (
    tester,
    app,
  ) async {
    await fill(tester, app);
    app.server.isOnline = false;

    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    await app.settle();

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testApp('a second press sends nothing', (tester, app) async {
    await fill(tester, app);
    final answer = Completer<void>();
    app.server.before = (_) => answer.future;

    await tester.tap(find.byType(FilledButton));
    await tester.tap(find.byType(FilledButton));
    await tester.pump();

    expect(find.text('Signing in'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await tester.showKeyboard(app.field('Password'));
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pump();
    expect(app.server.requests, [_login]);

    app.server.refusal = (401, 'wrongCredentials', {});
    answer.complete();
    await tester.pump();
    await tester.pump();
  });

  testApp('the password is hidden and offered to the password manager', (
    tester,
    app,
  ) async {
    await app.show();

    final field = tester.widget<TextField>(app.field('Password'));

    expect(field.obscureText, isTrue);
    expect(field.enableSuggestions, isFalse);
    expect(field.autocorrect, isFalse);
    expect(field.autofillHints, [AutofillHints.password]);
    expect(tester.widget<TextField>(app.field('Login')).autofillHints, [
      AutofillHints.username,
    ]);
    expect(find.byType(AutofillGroup), findsOneWidget);
  });

  for (final (address, error) in [
    ('http://vektor.example.org', 'The address must start with https://'),
    ('https://', 'This is not a server address.'),
    (
      'vektor.example.org/app',
      'Only the server is needed, without a path or a login.',
    ),
  ]) {
    testApp('refuses the address $address without sending', (
      tester,
      app,
    ) async {
      await fill(tester, app, address: address);

      await app.submit();

      expect(find.text(error), findsOneWidget);
      expect(app.server.requests, isEmpty);
    });
  }

  final until = DateTime(2026, 12, 24, 15, 5).toUtc().toIso8601String();

  for (final (name, refusal, texts, button, isActive, isKept) in [
    (
      'wrong login or password',
      (401, 'wrongCredentials', const <String, Object?>{}),
      ['Wrong login or password'],
      'Sign in',
      true,
      false,
    ),
    (
      'suspended until time',
      (429, 'loginLocked', <String, Object?>{'until': until}),
      [
        'Sign-in is suspended until 15:05',
        'There were 5 failed attempts in a row.',
      ],
      'Sign in',
      false,
      false,
    ),
    (
      'server busy',
      (429, 'loginBusy', const <String, Object?>{}),
      ['Server busy, try again later', 'This attempt was not counted.'],
      'Try again',
      true,
      true,
    ),
    (
      'temporary password expired',
      (401, 'temporaryPasswordExpired', const <String, Object?>{}),
      ['Temporary password expired, ask the administrator'],
      'Sign in',
      true,
      false,
    ),
    (
      'server unavailable',
      null,
      ['Server unavailable', 'Check the address and the connection.'],
      'Try again',
      true,
      true,
    ),
  ]) {
    testApp('state: $name', (tester, app) async {
      await fill(tester, app);
      app.server
        ..refusal = refusal
        ..isOnline = refusal != null;

      await app.submit();

      for (final text in texts) {
        expect(find.text(text), findsOneWidget);
      }
      expect(find.widgetWithText(FilledButton, button), findsOneWidget);
      expect(app.canSubmit, isActive);
      expect(typedPassword(tester, app), isKept ? password : isEmpty);

      if (!isActive) {
        final sent = app.server.requests.length;
        await tester.showKeyboard(app.field('Password'));
        await app.act(
          () => tester.testTextInput.receiveAction(TextInputAction.go),
        );
        expect(app.server.requests, hasLength(sent));
        expect(find.text(texts.first), findsOneWidget);
        expect(find.text('Enter the password.'), findsNothing);
      }

      // Another try is possible after a change.
      await tester.enterText(app.field('Password'), password);
      await tester.pump();
      expect(app.canSubmit, isTrue);
    });
  }

  testWidgets('on the web the server is the one of the page', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppPalette.warmRoad.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const SignInScreen(
          serverUrl: null,
          login: null,
          webOrigin: 'https://vektor.example.org',
        ),
      ),
    );

    expect(find.text('Server address'), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'alex');
    await tester.pump();
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
      isTrue,
    );
  });
}
