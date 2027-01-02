import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/data/data_screen.dart';
import 'package:vektor_app/src/ui/data/delete_me_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/screen_layout.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/columns.dart';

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
    expectFirstCardUnderTitle(tester);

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
    expect(find.text('Delete your Vektor account'), findsNothing);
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

  testApp('a busy server says nothing of attempts', (tester, app) async {
    await open(tester, app);
    app.server.busy = ('loginBusy', const {});

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Server busy, try again later'));

    expect(find.textContaining('attempt'), findsNothing);
    expect(find.textContaining('another file'), findsOneWidget);
  });

  testApp('a server without the export and the deletion says so', (
    tester,
    app,
  ) async {
    await open(tester, app);
    app.server.isOld = true;

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The server cannot do this yet'));
    expect(app.files.saved, isEmpty);

    await app.tap(find.text('Delete your Vektor account'));
    await app.waitFor(find.byType(DeleteMeScreen));
    await delete(tester, app);
    await app.waitFor(find.text('The server cannot do this yet'));

    expect(find.textContaining('may already be deleted'), findsNothing);
    expect(canPress(tester, 'Keep'), isTrue);
    expect(canPress(tester, 'Export the data first'), isTrue);
  });

  testApp('the records that the server does not have are named', (
    tester,
    app,
  ) async {
    await open(tester, app);
    expect(find.textContaining('not sent to the server yet'), findsOneWidget);
    expect(find.textContaining('unsent record'), findsNothing);

    await tester.runAsync(() async {
      final refused = CommandId.random(SeededRandomSource(5));
      await app.session.db.enqueue(UpdateSettings(refused));
      await app.session.db.markFailed(
        refused,
        const DomainError(DomainErrorCode.notFound),
      );
    });
    await app.waitFor(find.text('1 unsent record will not be in the file'));

    await app.tap(find.text('Delete your Vektor account'));
    await app.waitFor(find.text('1 unsent record will be lost'));
    expect(
      find.textContaining('Unsent records on them are lost'),
      findsOneWidget,
    );
  });

  testApp('a connection that is back is seen at once', (tester, app) async {
    await open(tester, app);
    await app.goOffline();
    app.server.isOnline = true;

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('The file is saved'));
  });

  testApp('without a connection nothing is sent', (tester, app) async {
    await open(tester, app);
    await app.goOffline();

    await app.tap(find.text('Export to a file'));
    await app.waitFor(find.text('Server connection needed'));

    await app.tap(find.text('Delete your Vektor account'));
    await app.waitFor(find.byType(DeleteMeScreen));
    await delete(tester, app);
    await app.waitFor(find.text('Server connection needed'));

    expect(app.server.requests, isNot(contains(_export)));
    expect(app.server.requests, isNot(contains(_delete)));
    // It was not sent, so nothing has happened.
    expect(canPress(tester, 'Keep'), isTrue);
  });

  final ukrainian = lookupAppLocalizations(const Locale('uk'));
  for (final (locale, title, texts) in [
    (
      const Locale('en'),
      'Delete your Vektor account?',
      [
        'This cannot be undone',
        'accounts, transactions, the plan',
        'Shared ledgers stay with the joint payers, your name there becomes '
            '“deleted account”.',
        '15 days',
      ],
    ),
    (
      const Locale('ru'),
      'Удалить учётную запись?',
      [
        'Отменить это нельзя',
        'счета, операции, план',
        'ваше имя в нём сменится на «удалённая учётная запись»',
        '15 дней',
      ],
    ),
    (
      const Locale('uk'),
      ukrainian.dataDeleteTitle,
      [ukrainian.dataDeleteForGood, ukrainian.dataDeleteText, '15'],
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
    final states = <AuthState>[];
    final subscription = app.auth.states.listen(states.add);
    addTearDown(subscription.cancel);

    await delete(tester, app);
    await app.waitFor(find.text('Server address'));

    expect(app.server.users, isEmpty);
    // It does not change once more after it has come up.
    expect(states.whereType<SignedOut>(), hasLength(1));
    expect(app.storage.databases, isEmpty);
    expect(app.files.deletions, 1);
    expect(find.text('Your Vektor account is deleted'), findsOneWidget);
    expect(find.textContaining('up to 15 days'), findsOneWidget);
    expect(find.text('vektor.example.org'), findsOneWidget);
    expect(find.text('alex'), findsNothing);

    app.restart();
    await tester.runAsync(app.auth.open);
    final SignedOut(:login, :isDeleted) = app.auth.state as SignedOut;
    expect(login, isNull);
    expect(isDeleted, isFalse);
  });

  testApp('a deletion that the sync learns first is said as well', (
    tester,
    app,
  ) async {
    await openDelete(tester, app);
    final answer = Completer<void>();
    app.server.beforeAnswer = (request) async {
      if (request == _delete) await answer.future;
    };

    await delete(tester, app);
    app.server.wake();
    await app.waitFor(find.text('Server address'));
    expect(find.text('Your Vektor account is deleted'), findsNothing);
    answer.complete();
    await app.waitFor(find.text('Your Vektor account is deleted'));

    expect(find.text('alex'), findsNothing);
  });

  testApp('while this device is wiped it goes on with "Deleting"', (
    tester,
    app,
  ) async {
    await openDelete(tester, app);
    final wiped = Completer<void>();
    app.files.held = wiped.future;

    await delete(tester, app);
    await app.waitUntil(() => app.auth.state is SigningOut);

    expect(find.text('Deleting'), findsOneWidget);
    expect(find.text('Signing out'), findsNothing);
    wiped.complete();
    await app.waitFor(find.text('Your Vektor account is deleted'));
  });

  testApp('the password is asked for, and Enter does not delete', (
    tester,
    app,
  ) async {
    await openDelete(tester, app);

    tester.view.physicalSize = const Size(1920, 1080);
    await tester.pump();
    expectButtonUnder(tester, blockOf(find.text('Password')));
    tester.view.physicalSize = const Size(390, 844);
    await tester.pump();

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
      find.text('Wrong password. Your Vektor account was not deleted.'),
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
    // What is lost is still said.
    expect(find.text('Export the data first'), findsOneWidget);
    expect(find.textContaining('up to 15 days'), findsOneWidget);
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
    // Else nobody would see the answer.
    expect(tester.widget<BackArrow>(find.byType(BackArrow)).onPressed, isNull);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(DeleteMeScreen), findsOneWidget);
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
      find.textContaining('Your Vektor account may already be deleted.'),
      findsOneWidget,
    );
    // The arrow and the button do the same.
    expect(canPress(tester, 'Keep'), isTrue);
    expect(tester.widget<PopScope>(find.byType(PopScope)).canPop, isTrue);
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
    // Another device can have ended the session as well.
    expect(find.text('Your Vektor account is deleted'), findsNothing);
    expect(find.text('alex'), findsOneWidget);
  });

  testApp('the export is offered before the deletion', (tester, app) async {
    await openDelete(tester, app);

    await app.tap(find.text('Export the data first'));
    await app.waitFor(find.text('The file is saved'));

    expect(app.files.saved, hasLength(1));
    expect(app.server.users, isNotEmpty);
    await app.tap(find.text('Delete your Vektor account'));
    await app.waitFor(find.byType(DeleteMeScreen));
  });

  testApp('"Keep" changes nothing', (tester, app) async {
    await openDelete(tester, app);

    await app.tap(find.text('Keep'));
    await app.waitFor(find.byType(DataScreen));

    expect(app.server.requests, isNot(contains(_delete)));
  });
}
