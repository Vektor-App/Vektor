import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/data/data_screen.dart';
import 'package:vektor_app/src/ui/data/delete_me_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';

import '../../support/app_harness.dart';

const _export = 'GET /v1/export';
const _delete = 'DELETE /v1/me';

void main() {
  Future<void> open(
    WidgetTester tester,
    AppHarness app, {
    Locale locale = const Locale('en'),
  }) async {
    app.server.settings['language'] = locale.languageCode;
    app.server.addAccount('Card');
    await app.show(locale: locale);
    await app.signIn();
    unawaited(
      Navigator.of(tester.element(find.byType(MainScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => DataScreen(session: app.session),
        ),
      ),
    );
    await app.waitFor(find.byType(DataScreen));
  }

  Future<void> openDelete(
    WidgetTester tester,
    AppHarness app, {
    Locale locale = const Locale('en'),
  }) async {
    await open(tester, app, locale: locale);
    await app.tap(find.byType(TextButton).last);
    await app.waitFor(find.byType(DeleteMeScreen));
  }

  Future<void> delete(
    WidgetTester tester,
    AppHarness app, {
    String typed = password,
  }) async {
    await tester.enterText(find.byType(TextField), typed);
    await tester.pump();
    await app.submit();
  }

  bool canPress(WidgetTester tester, String label) => tester
      .widget<TextButton>(
        find.ancestor(of: find.text(label), matching: find.byType(TextButton)),
      )
      .enabled;

  testApp('the export is saved as a file with its date', (tester, app) async {
    await open(tester, app);

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The file is saved'));

    final MapEntry(:key, :value) = app.files.saved.entries.single;
    expect(key, matches(r'^vektor-export-2026-12-2[45]\.json$'));
    final file = jsonDecode(utf8.decode(value)) as Map<String, Object?>;
    expect(file['formatVersion'], 1);
    expect((file['accounts']! as List).single, containsPair('name', 'Card'));
  });

  testApp('an export that takes long is shown and can be cancelled', (
    tester,
    app,
  ) async {
    await open(tester, app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _export) await answer.future;
    };

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Collecting your data'));
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.text('Delete the account'), findsNothing);
    await app.tap(find.text('Cancel'));
    await app.waitFor(find.text('Export to a file'));
    answer.complete();
    await app.settle();

    expect(app.files.saved, isEmpty);
    expect(find.text('The file is saved'), findsNothing);
    expect(find.text('Server unavailable'), findsNothing);
  });

  testApp('nothing is saved after the screen is closed', (tester, app) async {
    await open(tester, app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _export) await answer.future;
    };
    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Collecting your data'));

    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.byType(MainScreen));
    answer.complete();
    await app.settle();

    expect(app.files.saved, isEmpty);
  });

  testApp('without a place for the file nothing is said', (tester, app) async {
    await open(tester, app);
    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The file is saved'));
    app.files.isCancelling = true;

    await app.tap(find.text('Export to a file'));
    await app.settle();

    expect(find.text('Export to a file'), findsOneWidget);
    expect(find.text('The file is saved'), findsNothing);
    expect(find.text('The file is not saved'), findsNothing);
  });

  testApp('a file that cannot be written is not saved', (tester, app) async {
    await open(tester, app);
    app.files.error = Exception('disk');

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The file is not saved'));

    expect(find.text('Choose another place and try again.'), findsOneWidget);
    app.files.error = null;
    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The file is saved'));
    expect(find.text('The file is not saved'), findsNothing);
  });

  testApp('an export without an answer can be tried again', (
    tester,
    app,
  ) async {
    await open(tester, app);
    app.server.losesAnswerTo = _export;

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Server unavailable'));
    expect(app.files.saved, isEmpty);

    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('The file is saved'));
    expect(find.text('Server unavailable'), findsNothing);
  });

  testApp('without a connection nothing is sent', (tester, app) async {
    await open(tester, app);
    await app.goOffline();

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Server connection needed'));

    await app.tap(find.text('Delete the account'));
    await app.waitFor(find.byType(DeleteMeScreen));
    await delete(tester, app);
    await app.waitFor(find.text('Server connection needed'));

    expect(app.server.requests, isNot(contains(_export)));
    expect(app.server.requests, isNot(contains(_delete)));
    // It was not sent, so nothing has happened.
    expect(canPress(tester, 'Keep'), isTrue);
  });

  for (final (locale, title, texts) in [
    (
      const Locale('en'),
      'Delete the account?',
      ['This cannot be undone', 'accounts, transactions, the plan', '15 days'],
    ),
    (
      const Locale('ru'),
      'Удалить учётную запись?',
      ['Отменить это нельзя', 'счета, операции, план', '15 дней'],
    ),
  ]) {
    testApp('S-27d: deletion screen, ${locale.languageCode}', (
      tester,
      app,
    ) async {
      await openDelete(tester, app, locale: locale);

      expect(find.text(title), findsOneWidget);
      for (final text in texts) {
        expect(find.textContaining(text), findsOneWidget);
      }
      // All of it is said before anything is sent.
      expect(app.server.requests, isNot(contains(_delete)));
    });
  }

  testApp('the deletion signs out and wipes this device', (tester, app) async {
    await openDelete(tester, app);

    await delete(tester, app);
    await app.waitFor(find.text('Server address'));

    expect(app.server.users, isEmpty);
    expect(app.auth.state, isA<SignedOut>());
    expect(app.storage.databases, isEmpty);
    expect(app.files.deletions, 1);
    app.restart();
    await tester.runAsync(app.auth.open);
    expect(app.auth.state, isA<SignedOut>());
  });

  testApp('the password is asked for, and Enter does not delete', (
    tester,
    app,
  ) async {
    await openDelete(tester, app);

    await app.submit();
    expect(find.text('Enter the password.'), findsOneWidget);
    await app.waitUntil(() => app.isTypingIn('Password'));

    await tester.enterText(find.byType(TextField), password);
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );

    expect(find.text('Enter the password.'), findsNothing);
    expect(app.server.requests, isNot(contains(_delete)));
  });

  testApp('a wrong password deletes nothing', (tester, app) async {
    await openDelete(tester, app);

    await delete(tester, app, typed: 'wrong horse');
    await app.waitFor(
      find.text('Wrong password. The account was not deleted.'),
    );

    await app.waitUntil(() => app.isTypingIn('Password'));
    expect(app.server.users, isNotEmpty);
    expect(app.auth.state, isA<SignedIn>());

    await tester.enterText(find.byType(TextField), password);
    await tester.pump();
    expect(find.textContaining('Wrong password'), findsNothing);
  });

  testApp('after 5 wrong passwords it says until when', (tester, app) async {
    await openDelete(tester, app);
    final until = DateTime(2026, 12, 24, 15, 5);
    app.server.refusal = (
      429,
      'loginLocked',
      {'until': until.toUtc().toIso8601String()},
    );

    await delete(tester, app, typed: 'wrong horse');
    await app.waitFor(find.text('Not possible until 15:05'));

    expect(find.text('There were 5 wrong passwords in a row.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(find.text('Export the data first'), findsNothing);
    expect(canPress(tester, 'Keep'), isTrue);
  });

  testApp('a busy server has not counted the attempt', (tester, app) async {
    await openDelete(tester, app);
    app.server.refusal = (429, 'loginBusy', const {});

    await delete(tester, app);
    await app.waitFor(find.text('Server busy, try again later'));
    expect(find.text('This attempt was not counted.'), findsOneWidget);

    app.server.refusal = null;
    await app.tap(find.widgetWithText(MainButton, 'Try again'));
    await app.waitFor(find.text('Server address'));
  });

  testApp('while it is deleted there is no "Keep"', (tester, app) async {
    await openDelete(tester, app);
    final answer = Completer<void>();
    app.server.before = (request) async {
      if (request == _delete) await answer.future;
    };

    await delete(tester, app);
    await app.waitFor(find.text('Deleting'));

    expect(app.canSubmit, isFalse);
    expect(canPress(tester, 'Keep'), isFalse);
    expect(canPress(tester, 'Export the data first'), isFalse);
    answer.complete();
    await app.waitFor(find.text('Server address'));
  });

  testApp('a lost answer says that it may have happened', (tester, app) async {
    await openDelete(tester, app);
    app.server.before = (request) async {
      if (request == _delete) app.server.isOnline = false;
    };

    await delete(tester, app);
    await app.waitFor(find.text('Server unavailable'));

    expect(
      find.textContaining('The account may already be deleted.'),
      findsOneWidget,
    );
    expect(canPress(tester, 'Keep'), isFalse);
    app.server
      ..before = null
      ..isOnline = true;
    await app.tap(find.widgetWithText(MainButton, 'Try again'));
    await app.waitFor(find.text('Server address'));
    expect(app.server.users, isEmpty);
  });

  testApp('a deletion whose answer was lost wipes the device too', (
    tester,
    app,
  ) async {
    await openDelete(tester, app);
    app.server.losesAnswerTo = _delete;

    await delete(tester, app);
    app.server.wake();
    await app.waitFor(find.text('Server address'));

    expect(app.storage.databases, isEmpty);
  });

  testApp('the export is offered before the deletion', (tester, app) async {
    await openDelete(tester, app);

    await app.tap(find.text('Export the data first'));
    await app.waitFor(find.text('The file is saved'));

    expect(app.files.saved, hasLength(1));
    expect(app.server.users, isNotEmpty);
    await app.tap(find.text('Delete the account'));
    await app.waitFor(find.byType(DeleteMeScreen));
  });

  testApp('"Keep" changes nothing', (tester, app) async {
    await openDelete(tester, app);

    await app.tap(find.text('Keep'));
    await app.waitFor(find.byType(DataScreen));

    expect(app.server.requests, isNot(contains(_delete)));
  });
}
