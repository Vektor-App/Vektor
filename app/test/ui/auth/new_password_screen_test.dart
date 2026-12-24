import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/auth/new_password_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';

import '../../support/app_harness.dart';

void main() {
  /// A user with a temporary password has just signed in.
  Future<void> forced(AppHarness app) async {
    app.server.users['alex'] = (password: 'temporary', isTemporary: true);
    await app.show();
    await app.signIn(withPassword: 'temporary');
    expect(find.text('Set your own password'), findsOneWidget);
  }

  /// The screen that the settings open.
  Future<void> fromSettings(WidgetTester tester, AppHarness app) async {
    await app.show();
    await app.signIn();
    unawaited(
      Navigator.of(tester.element(find.byType(MainScreen))).push(
        MaterialPageRoute<void>(builder: (_) => const NewPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Current password'), findsOneWidget);
  }

  Future<void> submit(
    WidgetTester tester,
    AppHarness app, {
    String? current,
    String next = 'another horse',
    String? repeated,
  }) async {
    if (current != null) {
      await tester.enterText(app.field('Current password'), current);
    }
    await tester.enterText(app.field('New password'), next);
    await tester.enterText(app.field('Repeat it'), repeated ?? next);
    await tester.pump();
    await app.submit();
  }

  testApp('forced: opens the app after the change', (tester, app) async {
    await forced(app);
    expect(find.text('Change the password first'), findsOneWidget);
    expect(find.text('Everything else opens after that.'), findsOneWidget);
    expect(find.text('Temporary password'), findsNothing);

    await submit(tester, app);
    await app.waitFor(find.byType(MainScreen));

    expect(app.server.users['alex']!.password, 'another horse');
  });

  testApp('forced after a restart asks for the temporary one', (
    tester,
    app,
  ) async {
    app.server.users['alex'] = (password: 'temporary', isTemporary: false);
    await app.show();
    await app.signIn(withPassword: 'temporary');
    app.server
      ..users['alex'] = (password: 'temporary', isTemporary: true)
      ..wake();

    await app.waitFor(find.text('Temporary password'));

    await tester.enterText(app.field('Temporary password'), 'temporary');
    await submit(tester, app);
    await app.waitFor(find.byType(MainScreen));
  });

  testApp('what is typed stays when the server still wants the change', (
    tester,
    app,
  ) async {
    await forced(app);
    final PasswordChangeNeeded(:session) =
        app.auth.state as PasswordChangeNeeded;
    await tester.pumpWidget(const SizedBox());
    var isClosed = false;
    unawaited(session.db.close().whenComplete(() => isClosed = true));
    await app.waitUntil(() => isClosed);
    final asked = Completer<void>();
    final answer = Completer<void>();
    app.server.before = (_) {
      asked.complete();

      return answer.future;
    };
    app.restart();
    await app.show();
    await app.waitUntil(() => asked.isCompleted);
    await tester.enterText(app.field('New password'), 'another horse');

    await app.act(() async => answer.complete());

    final field = tester.widget<TextField>(app.field('New password'));
    expect(field.controller!.text, 'another horse');
  });

  testApp('forced: no way back, but a sign-out', (tester, app) async {
    await forced(app);

    expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('Server address'));

    expect(app.auth.state, isA<SignedOut>());
    expect(app.server.sessions, isEmpty);
  });

  for (final (reason, next, text) in [
    (
      'tooShort',
      'nine char',
      'Too short: 9 characters, at least 10 are needed.',
    ),
    // One sign that takes two places of the text.
    ('tooShort', '🐴', 'Too short: 1 character, at least 10 are needed.'),
    ('tooLong', 'long enough', 'Too long: at most 1,000 characters.'),
    (
      'sameAsLogin',
      'alexalexal',
      'The password cannot be the same as the login.',
    ),
    (
      'sameAsTemporary',
      'temporary1',
      'This is the temporary password. Choose another one.',
    ),
  ]) {
    testApp('rejected: $reason $next', (tester, app) async {
      await forced(app);
      app.server.refusal = (422, 'weakPassword', {'reason': reason});

      await submit(tester, app, next: next);

      expect(find.text(text), findsOneWidget);
      expect(app.canSubmit, isFalse);
      await app.waitUntil(() => app.isTypingIn('New password'));

      final sent = app.server.requests.length;
      await tester.showKeyboard(app.field('Repeat it'));
      await app.act(
        () => tester.testTextInput.receiveAction(TextInputAction.done),
      );
      expect(app.server.requests, hasLength(sent));

      await tester.enterText(app.field('New password'), 'another');
      await tester.pump();
      expect(find.text(text), findsNothing);
      expect(app.canSubmit, isTrue);
    });
  }

  testApp('a wrong repetition is not sent', (tester, app) async {
    await forced(app);
    final sent = app.server.requests.length;

    await submit(tester, app, repeated: 'another house');

    expect(find.text('The passwords are not the same.'), findsOneWidget);
    expect(app.isTypingIn('Repeat it'), isTrue);
    expect(app.server.requests, hasLength(sent));
  });

  testApp('from the settings: closes after the change', (tester, app) async {
    await fromSettings(tester, app);

    await submit(tester, app, current: password);
    await app.waitFor(find.byType(MainScreen));
    await tester.pumpAndSettle();

    expect(find.byType(NewPasswordScreen), findsNothing);
    expect(app.server.users['alex']!.password, 'another horse');
  });

  testApp('from the settings: needs the current one', (tester, app) async {
    await fromSettings(tester, app);

    await submit(tester, app);

    expect(find.text('Enter the password.'), findsOneWidget);
    expect(app.isTypingIn('Current password'), isTrue);
    expect(app.server.requests, isNot(contains('POST /v1/auth/password')));
  });

  testApp('wrong current password', (tester, app) async {
    await fromSettings(tester, app);

    await submit(tester, app, current: 'wrong horse');

    expect(
      find.text('Wrong password. The password was not changed.'),
      findsOneWidget,
    );
    await app.waitUntil(() => app.isTypingIn('Current password'));
  });

  testApp('a refused temporary password can be typed at once', (
    tester,
    app,
  ) async {
    await forced(app);
    app.server.refusal = (422, 'wrongPassword', const {});

    await submit(tester, app);

    await app.waitUntil(() => app.isTypingIn('Temporary password'));
  });

  testApp('a refusal does not take the focus from a screen above', (
    tester,
    app,
  ) async {
    await fromSettings(tester, app);
    final answer = Completer<void>();
    app.server.before = (_) => answer.future;
    await submit(tester, app, current: 'wrong horse');
    unawaited(
      Navigator.of(tester.element(find.byType(NewPasswordScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: TextField(autofocus: true)),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final above = FocusManager.instance.primaryFocus;

    answer.complete();
    await app.waitUntil(
      () => find
          .text(
            'Wrong password. The password was not changed.',
            skipOffstage: false,
          )
          .evaluate()
          .isNotEmpty,
    );
    await app.settle();

    expect(FocusManager.instance.primaryFocus, above);
  });

  testApp('the fields are locked while the password is being changed', (
    tester,
    app,
  ) async {
    await fromSettings(tester, app);
    final answer = Completer<void>();
    app.server.before = (_) => answer.future;
    List<bool?> enabled() => [
      for (final field in tester.widgetList<TextField>(find.byType(TextField)))
        field.enabled,
    ];

    await submit(tester, app, current: 'wrong horse');
    expect(find.text('Saving'), findsOneWidget);
    expect(enabled(), [false, false, false]);

    answer.complete();
    await app.waitFor(
      find.text('Wrong password. The password was not changed.'),
    );
    expect(enabled(), [true, true, true]);
  });

  testApp('suspended', (tester, app) async {
    await fromSettings(tester, app);
    app.server.refusal = (
      429,
      'loginLocked',
      {'until': DateTime(2026, 12, 24, 15, 5).toUtc().toIso8601String()},
    );

    await submit(tester, app, current: 'wrong horse');

    expect(find.text('Not possible until 15:05'), findsOneWidget);
    expect(find.text('There were 5 wrong passwords in a row.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
  });

  for (final (name, refusal, text) in [
    (
      'server busy',
      (429, 'loginBusy', const <String, Object?>{}),
      'Server busy, try again later',
    ),
    ('server unavailable', null, 'Server unavailable'),
  ]) {
    testApp('$name: can be repeated', (tester, app) async {
      await fromSettings(tester, app);
      app.server
        ..refusal = refusal
        ..isOnline = refusal != null;

      await submit(tester, app, current: password);

      expect(find.text(text), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Try again'), findsOneWidget);
      app.server
        ..refusal = null
        ..isOnline = true;
      await app.submit();
      await app.waitFor(find.byType(MainScreen));
      expect(app.server.users['alex']!.password, 'another horse');
    });
  }
}
