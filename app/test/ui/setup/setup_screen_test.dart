import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/delete_account_screen.dart';
import 'package:vektor_app/src/ui/auth/new_password_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/more/sign_out_screen.dart';
import 'package:vektor_app/src/ui/settings/language_field.dart';
import 'package:vektor_app/src/ui/setup/basics_step.dart';
import 'package:vektor_app/src/ui/setup/setup_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';

const _command = 'POST /v1/commands';

void main() {
  /// Signed in for the first time.
  Future<void> openSetup(
    AppHarness app, {
    String step = 'language',
    String? deviceTimeZone = 'Europe/Berlin',
    Locale locale = const Locale('en'),
  }) async {
    final isStarted = step != 'language';
    app.server.settings = {
      ...app.server.settings,
      'primary_currency': isStarted ? 'EUR' : null,
      'time_zone': isStarted ? 'Europe/Berlin' : null,
      'threshold_primary': step == 'income' ? 20000 : null,
      'setup_step': step,
    };
    await app.show(deviceTimeZone: deviceTimeZone, locale: locale);
    await app.signIn();
    expect(find.byType(SetupScreen), findsOneWidget);
  }

  Finder choiceOf(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(InkWell),
  );

  Future<void> choose(
    WidgetTester tester,
    AppHarness app,
    String label,
    String search,
    String value,
  ) async {
    await app.tap(choiceOf(label));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), search);
    await tester.pump();
    await app.tap(find.text(value));
    await tester.pumpAndSettle();
  }

  Future<void> chooseCurrency(WidgetTester tester, AppHarness app) =>
      choose(tester, app, 'Main currency', 'eur', 'EUR €');

  bool isOn(WidgetTester tester) =>
      tester.widget<Switch>(find.byType(Switch).first).value;

  /// The step without any module.
  Future<void> passModules(AppHarness app, [String language = 'en']) async {
    await app.waitFor(
      find.text(lookupAppLocalizations(Locale(language)).setupModules),
    );
    await app.submit();
  }

  Future<void> later(AppHarness app) async {
    await app.waitFor(find.text('Later'));
    await app.tap(find.text('Later'));
  }

  Map<String, Object?> payload(AppHarness app, [int? index]) =>
      app.server.applied[index ?? app.server.applied.length - 1]['payload']!
          as Map<String, Object?>;

  testApp('every step is saved, then the main screen opens', (
    tester,
    app,
  ) async {
    await openSetup(app);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('Europe/Berlin'), findsOneWidget);
    expect(find.text('Same as on this device'), findsOneWidget);
    // The currency has no default.
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose the main currency.'), findsOneWidget);
    await chooseCurrency(tester, app);
    expect(find.text('Choose the main currency.'), findsNothing);
    await app.submit();

    await app.waitFor(find.text('Add what you need'));
    expect(payload(app), {
      'language': 'en',
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'setupStep': 'modules',
    });
    expect(find.text('Step 2 of 5'), findsOneWidget);
    // Nothing is on by itself, and it can be off again.
    expect(isOn(tester), isFalse);
    await app.tap(find.text('Debts'));
    expect(isOn(tester), isTrue);
    await app.tap(find.text('Debts'));
    expect(isOn(tester), isFalse);
    await app.tap(find.text('Debts'));
    await app.tap(find.text('Shared expenses'));
    await app.submit();

    await app.waitFor(find.text('Your accounts'));
    expect(payload(app), {
      'modules': ['debts', 'sharedExpenses'],
      'setupStep': 'accounts',
    });
    expect(find.text('Step 3 of 5'), findsOneWidget);
    // It was not left in between.
    expect(find.text('You stopped here last time'), findsNothing);
    await app.tap(find.text('Add an account'));
    await app.waitFor(find.byType(AccountFormScreen));
    await tester.enterText(app.field('On it right now'), '1 684,2');
    await tester.enterText(app.field('Name'), ' Everyday card ');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('1,684.20'));
    expect(find.text('Everyday card'), findsOneWidget);
    expect(find.text('everyday, today 10:00'), findsOneWidget);
    await app.submit();

    await app.waitFor(find.text('What is a large expense for you?'));
    expect(payload(app), {'setupStep': 'threshold'});
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await tester.enterText(app.field('From this amount'), '0');
    await tester.pump();
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    // The Enter key.
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );

    await app.waitFor(find.text('When and how much?'));
    expect(payload(app), {
      'thresholds': {
        'primary': {'minor': 20000, 'currency': 'EUR'},
      },
      'setupStep': 'income',
    });
    // Payouts need an account, and there is one.
    await app.waitFor(find.text('Payout day'));
    await later(app);

    await app.waitFor(find.byType(MainScreen));
    expect(payload(app), {'setupStep': 'done'});
    expect(app.server.applied, hasLength(6));
  });

  testApp('without a time zone of the device it is chosen by hand', (
    tester,
    app,
  ) async {
    await openSetup(app, deviceTimeZone: null);
    await chooseCurrency(tester, app);
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose the time zone.'), findsOneWidget);

    await choose(tester, app, 'Time zone', 'new y', 'America/New York');
    expect(find.text('Same as on this device'), findsNothing);
    await app.submit();

    await app.waitFor(find.text('Add what you need'));
    expect(payload(app)['timeZone'], 'America/New_York');
  });

  testApp('the language of the device is the default, a saved one is used', (
    tester,
    app,
  ) async {
    await openSetup(app, locale: const Locale('ru'));
    expect(find.text('Начнём с основного'), findsOneWidget);
    await app.tap(choiceOf('Основная валюта'));
    await tester.pumpAndSettle();
    // Enter takes the only one that is left.
    await tester.enterText(app.field('Поиск'), 'eur');
    await app.act(
      () => tester.testTextInput.receiveAction(TextInputAction.done),
    );
    await tester.pumpAndSettle();
    await app.tap(find.text('English'));
    await app.submit();

    await app.waitFor(find.text('Add what you need'));
    expect(payload(app)['language'], 'en');
  });

  testApp('S-3 Ukrainian: the default on such a device, and it is saved', (
    tester,
    app,
  ) async {
    final texts = lookupAppLocalizations(const Locale('uk'));
    await openSetup(app, locale: const Locale('uk', 'UA'));
    expect(find.byType(LanguageField), findsOneWidget);
    final tops = [
      for (final name in ['English', 'Русский', 'Українська'])
        tester.getTopLeft(find.text(name)),
    ];
    expect(
      tops,
      [...tops]..sort((a, b) {
        final byLine = a.dy.compareTo(b.dy);

        return byLine == 0 ? a.dx.compareTo(b.dx) : byLine;
      }),
    );
    await app.tap(choiceOf(texts.mainCurrency));
    await tester.pumpAndSettle();
    expect(find.text('українська гривня'), findsOneWidget);
    for (final text in ["в'єтн", 'в’єтн', 'вʼєтн', 'вьетн', 'vietn']) {
      await tester.enterText(app.field(texts.search), text);
      await tester.pump();
      expect(find.text('вʼєтнамський донг'), findsOneWidget, reason: text);
    }
    await tester.enterText(app.field(texts.search), 'eur');
    await tester.pump();
    await app.tap(find.text('EUR €'));
    await tester.pumpAndSettle();
    await app.submit();

    await app.waitUntil(() => app.server.applied.isNotEmpty);
    expect(payload(app)['language'], 'uk');
  });

  testApp('another language of the device: English is the default', (
    tester,
    app,
  ) async {
    await openSetup(app, locale: const Locale('pl', 'PL'));

    expect(
      tester.widget<LanguageField>(find.byType(LanguageField)).value,
      Language.en,
    );
  });

  testApp('an interrupted setup goes on at the same step', (tester, app) async {
    app.server.addAccount('Cash', minor: 12000);
    await openSetup(app, step: 'accounts');
    expect(find.text('You stopped here last time'), findsOneWidget);
    await app.waitFor(find.text('120.00'));

    // Another device has gone on.
    app.server.settings['setup_step'] = 'threshold';
    app.server.change();
    await app.waitFor(find.text('Step 4 of 5'));
    expect(find.text('You stopped here last time'), findsNothing);

    // Started again.
    await tester.runAsync(app.session.engine.stop);
    await tester.runAsync(app.session.db.close);
    await tester.pumpWidget(const SizedBox());
    app.restart();
    await app.show();
    await app.waitFor(find.text('Step 4 of 5'));
    expect(find.text('You stopped here last time'), findsOneWidget);
    expect(app.server.applied, isEmpty);
    expect(app.server.accounts, hasLength(1));
  });

  testApp('a lost answer: the same command is sent again', (tester, app) async {
    await openSetup(app, step: 'threshold');
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    final ids = <String>[];
    app.server
      ..losesAnswerTo = _command
      ..onCommand = ids.add;

    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(find.text('Try again'), findsOneWidget);
    await app.submit();

    await app.waitFor(find.text('Step 5 of 5'));
    expect(ids, hasLength(2));
    expect(ids.toSet(), hasLength(1));
    expect(app.server.applied, hasLength(1));
  });

  testApp('a lost answer and other values: another command', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await chooseCurrency(tester, app);
    final ids = <String>[];
    app.server
      ..isOnline = false
      ..onCommand = ids.add;
    await app.submit();
    await app.waitFor(find.text('Try again'));

    await app.tap(find.text('Русский'));
    expect(find.text('Продолжить'), findsOneWidget);
    await app.goOnline();
    await app.submit();

    await app.waitFor(find.text('Добавьте то, что нужно'));
    expect(ids.toSet(), hasLength(2));
    expect(payload(app)['language'], 'ru');
  });

  testApp('two presses send one command', (tester, app) async {
    await openSetup(app, step: 'threshold');
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    final answer = Completer<void>();
    final ids = <String>[];
    app.server
      ..onCommand = ids.add
      ..before = (request) async {
        if (request == _command) await answer.future;
      };

    await app.act(() async {
      await tester.tap(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
    });
    expect(find.text('Saving'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    answer.complete();

    await app.waitFor(find.text('Step 5 of 5'));
    expect(ids, hasLength(1));
  });

  testApp('a refused field says why and keeps what was entered', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await chooseCurrency(tester, app);

    for (final (field, text) in [
      (
        'primaryCurrency',
        'The main currency can be changed only while there is nothing in the app yet, so it stays as it was.',
      ),
      (
        'timeZone',
        'The server does not know this time zone. Choose another one.',
      ),
    ]) {
      app.server.commandRefusal = (
        'invalidPayload',
        {'field': 'payload.$field'},
      );
      await app.submit();

      await app.waitFor(find.text(text));
      expect(find.text('EUR €'), findsOneWidget);
      expect(find.text('The server has refused the request'), findsNothing);
      expect(app.canSubmit, isTrue);
    }

    await choose(tester, app, 'Time zone', 'kyiv', 'Europe/Kyiv');
    expect(
      find.text('The server does not know this time zone. Choose another one.'),
      findsNothing,
    );

    app.server.commandRefusal = ('notFound', const {});
    await app.submit();
    await app.waitFor(find.text('The server has refused the request'));
  });

  testApp('a refused threshold says so under the amount', (tester, app) async {
    await openSetup(app, step: 'threshold');
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.thresholds.primary'},
    );

    await app.submit();

    await app.waitFor(find.text('The server has not accepted this amount.'));
    expect(find.text('200'), findsOneWidget);
  });

  testApp('without a connection nothing is sent and nothing waits', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'threshold');
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    await app.goOffline();

    await app.submit();

    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.requests, isNot(contains(_command)));
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
    expect(find.byType(SetupScreen), findsOneWidget);
  });

  testApp('before the first sync the app says that it loads', (
    tester,
    app,
  ) async {
    await app.show();
    app.server.before = (request) async {
      if (request == 'GET /v1/sync') app.server.isOnline = false;
    };
    await tester.runAsync(
      () => app.auth.signIn(
        serverUrl: serverUrl,
        login: 'alex',
        password: password,
        deviceName: 'Phone',
      ),
    );
    await tester.pump();

    expect(find.text('Loading your data'), findsOneWidget);
    await app.waitUntil(
      () => find.text('Server unavailable').evaluate().isNotEmpty,
    );
    app.server
      ..before = null
      ..isOnline = true;
    await app.waitFor(find.byType(MainScreen));
  });

  Future<void> goBack(AppHarness app) => app.tap(find.byTooltip('Back'));

  testApp('back shows what is saved, and nothing is sent', (tester, app) async {
    await openSetup(app, step: 'income');

    await goBack(app);
    expect(find.text('Step 4 of 5'), findsOneWidget);
    expect(find.text('200.00'), findsOneWidget);
    await goBack(app);
    expect(find.text('Step 3 of 5'), findsOneWidget);
    await goBack(app);
    expect(find.text('Step 2 of 5'), findsOneWidget);
    await goBack(app);
    expect(find.text('Step 1 of 5'), findsOneWidget);
    expect(find.text('EUR €'), findsOneWidget);
    expect(find.byTooltip('Back'), findsNothing);
    expect(find.text('You stopped here last time'), findsNothing);
    expect(app.server.applied, isEmpty);

    // Forward again: the saved step does not go back.
    await app.tap(find.text('Русский'));
    await app.submit();
    await app.waitFor(find.text('Шаг 2 из 5'));
    expect(payload(app), {
      'language': 'ru',
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
    await passModules(app, 'ru');
    await app.waitFor(find.text('Шаг 3 из 5'));
    expect(payload(app), {'modules': <String>[]});
    await app.waitFor(find.text('Добавить позже'));
    await app.tap(find.text('Добавить позже'));
    await app.waitFor(find.text('Шаг 4 из 5'));
    // The accounts step has nothing to save.
    expect(app.server.applied, hasLength(2));
    await tester.enterText(app.field('От этой суммы'), '300');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Шаг 5 из 5'));
    expect(payload(app), {
      'thresholds': {
        'primary': {'minor': 30000, 'currency': 'EUR'},
      },
    });
    expect(app.server.settings['setup_step'], 'income');
    await app.waitFor(find.text('Позже'));
    await app.tap(find.text('Позже'));
    await app.waitFor(find.byType(MainScreen));
  });

  testApp('interrupted after back: goes on at the last saved step', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'threshold');
    await goBack(app);
    await goBack(app);
    await app.submit();
    await app.waitFor(find.text('Step 3 of 5'));

    await tester.runAsync(app.session.engine.stop);
    await tester.runAsync(app.session.db.close);
    await tester.pumpWidget(const SizedBox());
    app.restart();
    await app.show();

    await app.waitFor(find.text('Step 4 of 5'));
    expect(find.text('You stopped here last time'), findsOneWidget);
  });

  testApp('a step that was saved for the first time after back is the last', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'threshold');
    await goBack(app);
    await app.waitFor(find.text('Add later'));
    await app.tap(find.text('Add later'));
    await app.waitFor(find.text('Step 4 of 5'));
    expect(find.text('You stopped here last time'), findsNothing);
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.text('Step 5 of 5'));
    expect(payload(app)['setupStep'], 'income');
  });

  testApp('another currency needs its threshold, and no account', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await goBack(app);
    expect(find.text('Large expense from'), findsNothing);

    await choose(tester, app, 'Main currency', 'jpy', 'JPY ¥');
    expect(app.canSubmit, isFalse);
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
    await tester.enterText(app.field('Large expense from'), '30000');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('Step 2 of 5'));
    expect(payload(app), {
      'language': 'en',
      'primaryCurrency': 'JPY',
      'timeZone': 'Europe/Berlin',
      'thresholds': {
        'primary': {'minor': 30000, 'currency': 'JPY'},
      },
    });

    await passModules(app);

    // With an account it is too late.
    app.server
      ..addAccount('Cash')
      ..change();
    await app.waitFor(find.text('Cash'));
    await goBack(app);
    await goBack(app);
    await app.waitFor(
      find.text('It cannot be changed: there is already an account.'),
    );
    expect(
      find.descendant(
        of: choiceOf('Main currency'),
        matching: find.byIcon(Icons.chevron_right_rounded),
      ),
      findsNothing,
    );
    await app.tap(choiceOf('Main currency'));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsNothing);
    await app.submit();
    await app.waitFor(find.text('Step 2 of 5'));
    expect(app.server.settings['primary_currency'], 'JPY');
  });

  testApp('the back button of the system and Esc go one step back', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    expect(find.text('Step 4 of 5'), findsOneWidget);

    // Also from a field.
    await tester.tap(app.field('From this amount'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Step 3 of 5'), findsOneWidget);

    // Not two steps from a screen above.
    await app.waitFor(find.text('Add an account'));
    await app.tap(find.text('Add an account'));
    await app.waitFor(find.byType(AccountFormScreen));
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Step 3 of 5'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Step 2 of 5'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Step 1 of 5'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.text('Step 1 of 5'), findsOneWidget);
    // Nothing before it: the system puts the app away.
    expect(await tester.binding.handlePopRoute(), isFalse);
  });

  testApp('no way back while a step is being saved', (tester, app) async {
    for (final step in ['income', 'language']) {
      if (step == 'income') {
        await openSetup(app, step: step);
      } else {
        await goBack(app);
        await goBack(app);
        await goBack(app);
        await goBack(app);
      }
      final answer = Completer<void>();
      app.server
        ..commandRefusal = ('notFound', const {})
        ..before = (request) async {
          if (request == _command) await answer.future;
        };
      final title = step == 'income' ? 'Step 5 of 5' : 'Step 1 of 5';

      step == 'income' ? await later(app) : await app.submit();
      expect(find.text('Saving'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue, reason: step);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      if (step == 'income') {
        expect(
          tester
              .widget<IconButton>(
                find.ancestor(
                  of: find.byTooltip('Back'),
                  matching: find.byType(IconButton),
                ),
              )
              .onPressed,
          isNull,
        );
      }
      expect(find.text(title), findsOneWidget);
      answer.complete();
      await app.waitFor(find.text('The server has refused the request'));
      expect(find.text(title), findsOneWidget);
    }
  });

  testApp('sign-out from the first step', (tester, app) async {
    await openSetup(app, step: 'accounts');
    expect(find.text('Sign out'), findsNothing);
    await goBack(app);
    await goBack(app);

    // A record that is not sent yet is asked about.
    app.server.isOnline = false;
    await tester.runAsync(
      () => app.session.engine.record(
        UpdateSettings(CommandId.random(SecureRandomSource())),
      ),
    );
    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('1 unsent record will be lost'));
    await app.tap(find.text('Stay signed in'));
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 5'), findsOneWidget);

    await app.tap(find.text('Sign out'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.tap(find.text('Sign out and lose them'));
    await app.waitFor(find.text('Server address'));
    expect(app.storage.databases, isEmpty);
  });

  testApp('a sign-out that stops asks in the language of the account', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'accounts');
    app.server.settings['language'] = 'ru';
    app.server.change();
    await app.waitFor(find.text('Шаг 3 из 5'));
    await app.tap(find.byTooltip('Назад'));
    await app.tap(find.byTooltip('Назад'));
    final session = app.session;
    await tester.runAsync(() async {
      unawaited(
        app.auth.states
            .firstWhere((state) => state is SigningOut)
            .then(
              (_) => session.db.enqueue(
                UpdateSettings(CommandId.random(SecureRandomSource())),
              ),
            ),
      );
    });

    await app.tap(find.text('Выйти'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.waitFor(find.text('Выйти?'));

    // The setup is where it was saved, not where the sign-out was.
    await app.tap(find.text('Остаться в системе'));
    await app.waitFor(find.text('Шаг 3 из 5'));
  });

  testApp('a temporary password in the middle of the setup', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'threshold');
    app.server.settings['language'] = 'ru';
    app.server.change();
    await app.waitFor(find.text('Шаг 4 из 5'));

    // The admin has reset it.
    app.server.users['alex'] = (password: 'temporary', isTemporary: true);
    app.server.wake();
    await app.waitFor(find.byType(NewPasswordScreen));
    await app.waitFor(find.text('Новый пароль'));

    await tester.runAsync(
      () => app.auth.changePassword('temporary', 'another horse'),
    );
    await app.waitFor(find.text('Шаг 4 из 5'));
  });

  testApp('saved, but the data does not come: says so and lets go back', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    final ids = <String>[];
    app.server.onCommand = ids.add;
    app.server.losesSync = true;

    await later(app);
    await app.waitFor(find.text('Server unavailable'));
    expect(app.server.applied, hasLength(1));
    expect(find.text('Saving'), findsNothing);
    await goBack(app);
    expect(find.text('Step 4 of 5'), findsOneWidget);

    app.server.losesSync = false;
    await app.waitFor(find.byType(MainScreen));
    expect(ids, hasLength(1));
  });

  testApp('Esc works before anything is touched', (tester, app) async {
    await openSetup(app, step: 'income');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();

    expect(find.text('Step 4 of 5'), findsOneWidget);
  });

  testApp('the threshold of another currency is typed anew, above zero', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await choose(tester, app, 'Main currency', 'jpy', 'JPY ¥');
    await tester.enterText(app.field('Large expense from'), '0');
    await tester.pump();
    expect(app.canSubmit, isFalse);
    await tester.enterText(app.field('Large expense from'), '30000');
    await tester.pump();
    expect(app.canSubmit, isTrue);

    await choose(tester, app, 'Main currency', 'usd', r'USD $');

    expect(find.text('30000'), findsNothing);
    expect(app.canSubmit, isFalse);
  });

  testApp('sign-out before the first data has come', (tester, app) async {
    await app.show();
    app.server.losesSync = true;
    await tester.runAsync(
      () => app.auth.signIn(
        serverUrl: serverUrl,
        login: 'alex',
        password: password,
        deviceName: 'Phone',
      ),
    );
    await tester.pump();
    await app.waitUntil(
      () => find.text('Loading your data').evaluate().isNotEmpty,
    );

    // A record that is not sent yet is asked about.
    app.server.isOnline = false;
    await tester.runAsync(
      () => app.session.engine.record(
        UpdateSettings(CommandId.random(SecureRandomSource())),
      ),
    );
    await app.tap(find.text('Sign out'));
    await app.waitFor(find.text('1 unsent record will be lost'));
    await app.tap(find.text('Sign out and lose them'));

    await app.waitFor(find.text('Server address'));
  });

  testApp('a chosen language changes the screen at once, and nothing on it', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await choose(tester, app, 'Main currency', 'usd', r'USD $');
    expect(find.text('0.00'), findsOneWidget);
    final state = tester.state(find.byType(BasicsStep));

    await app.tap(find.text('Русский'));
    for (final text in [
      'Начнём с основного',
      'Шаг 1 из 5',
      'Продолжить',
      'Выйти',
      'Основная валюта',
      r'USD $',
      '0,00',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }

    // The screens above are in it too.
    for (final label in ['Основная валюта', 'Часовой пояс']) {
      await app.tap(choiceOf(label));
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      expect(find.text('Поиск'), findsOneWidget);
      await app.tap(find.byTooltip('Назад'));
      await tester.pumpAndSettle();
    }

    // In a low window the screen scrolls.
    tester.view.physicalSize = const Size(390, 400);
    await tester.pump();
    await tester.enterText(app.field('Крупная трата от'), '300.5');
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(
          find
              .ancestor(
                of: find.text('English'),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    scroll.jumpTo(60);
    await tester.pump();
    await app.act(() => tester.tap(find.text('English')));

    expect(find.text('Start with the basics'), findsOneWidget);
    expect(find.text('300.5'), findsOneWidget);
    expect(find.text(r'USD $'), findsOneWidget);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    expect(scroll.pixels, 60);
    expect(tester.state(find.byType(BasicsStep)), same(state));
    expect(app.server.applied, isEmpty);
  });

  testApp('a sign-out asks in the chosen language, and forgets it', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await app.tap(find.text('Русский'));
    app.server.isOnline = false;
    await tester.runAsync(
      () => app.session.engine.record(
        UpdateSettings(CommandId.random(SecureRandomSource())),
      ),
    );

    await app.tap(find.text('Выйти'));
    await app.waitFor(find.byType(SignOutScreen));
    expect(find.text('Выйти?'), findsOneWidget);
    await app.tap(find.text('Остаться в системе'));
    await tester.pumpAndSettle();
    expect(find.text('Шаг 1 из 5'), findsOneWidget);

    await app.tap(find.text('Выйти'));
    await app.waitFor(find.byType(SignOutScreen));
    await app.tap(find.text('Выйти и потерять их'));
    await app.waitFor(find.text('Server address'));
  });

  testApp('a sign-out that stops forgets a language that is not saved', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await app.tap(find.text('Русский'));
    final session = app.session;
    await tester.runAsync(() async {
      unawaited(
        app.auth.states
            .firstWhere((state) => state is SigningOut)
            .then(
              (_) => session.db.enqueue(
                UpdateSettings(CommandId.random(SecureRandomSource())),
              ),
            ),
      );
    });

    await app.tap(find.text('Выйти'));
    await app.waitFor(find.text('Sign out?'));
    await app.tap(find.text('Stay signed in'));

    await app.waitFor(find.text('Step 1 of 5'));
  });

  testApp('a chosen language stays when it could not be saved', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await chooseCurrency(tester, app);
    await app.tap(find.text('Русский'));
    await app.goOffline();

    await app.submit();
    await app.waitFor(find.text('Нужно соединение с сервером'));
    expect(find.text('Начнём с основного'), findsOneWidget);

    await app.goOnline();
    await app.submit();
    await app.waitFor(find.text('Добавьте то, что нужно'));
    await app.tap(find.byTooltip('Назад'));
    expect(find.text('Начнём с основного'), findsOneWidget);
  });

  testApp('"Add an account" has room at its sides, in line with the accounts', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash', minor: 12000);
    await openSetup(app, step: 'accounts');
    await app.waitFor(find.text('Cash'));

    for (final scale in [1.0, 2.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await tester.pumpAndSettle();
      final text = tester.getRect(find.text('Add an account'));
      final button = tester.getRect(
        find.ancestor(
          of: find.text('Add an account'),
          matching: find.byType(InkWell),
        ),
      );
      expect(text.left - button.left, 12, reason: '$scale');
      expect(button.right - text.right, greaterThanOrEqualTo(12));
      expect(text.left, tester.getTopLeft(find.text('Cash')).dx);
    }
  });

  testApp('an account of another device: only the saved currency is left', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await goBack(app);
    await choose(tester, app, 'Main currency', 'jpy', 'JPY ¥');
    await tester.enterText(app.field('Large expense from'), '30000');
    await tester.pump();
    app.server.addAccount('Cash');

    await app.submit();
    await app.waitFor(
      find.text(
        'The main currency can be changed only while there is nothing in the app yet, so it stays as it was.',
      ),
    );
    app.server.change();
    final data = (app.auth.state as SignedIn).session.data;
    var hasAccounts = false;
    final replica = data.hasAccounts.listen((has) => hasAccounts = has);
    await app.waitUntil(() => hasAccounts);
    unawaited(replica.cancel());
    await choose(tester, app, 'Main currency', 'eur', 'EUR €');

    await app.waitFor(
      find.text('It cannot be changed: there is already an account.'),
    );
    expect(app.canSubmit, isTrue);
  });

  testApp('the accounts step without accounts: add one, or later', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'accounts');
    await app.waitFor(find.text('No accounts yet'));
    expect(find.text('Continue'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Add an account'), findsOneWidget);

    await app.submit();
    await app.waitFor(find.byType(AccountFormScreen));
    await tester.enterText(app.field('On it right now'), '0');
    await tester.enterText(app.field('Name'), 'Cash');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.widgetWithText(FilledButton, 'Continue'));
    expect(find.text('Add later'), findsNothing);

    // Added by mistake.
    await app.tap(find.byTooltip('Delete Cash'));
    await app.waitFor(find.byType(DeleteAccountScreen));
    await app.submit();
    await app.waitFor(find.text('No accounts yet'));
    expect(app.server.accounts, isEmpty);

    app.server.isOnline = false;
    await app.tap(find.text('Add later'));
    await app.waitFor(find.text('Server unavailable'));
    // Beside "Add an account" it would not say what is tried.
    expect(find.text('Try again'), findsNothing);
    await app.goOnline();
    await app.tap(find.text('Add later'));
    await app.waitFor(find.text('Step 4 of 5'));
    expect(payload(app), {'setupStep': 'threshold'});
  });

  testApp('the refusal for a missing connection goes when it is back', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'income');
    await app.goOffline();
    await later(app);
    await app.waitFor(find.text('Server connection needed'));

    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );

    expect(find.text('Later'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });

  testApp('the buttons in the list of accounts are disabled while it saves', (
    tester,
    app,
  ) async {
    app.server.addAccount('Cash');
    await openSetup(app, step: 'accounts');
    await app.waitFor(find.byTooltip('Delete Cash'));
    bool isEnabled(Finder label) => tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: label,
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .enabled;
    List<bool> enabled() => [
      isEnabled(find.text('Add an account')),
      isEnabled(find.byIcon(Icons.delete_outline_rounded)),
    ];
    expect(enabled(), [true, true]);

    final answer = Completer<void>();
    app.server
      ..commandRefusal = ('notFound', const {})
      ..before = (request) async {
        if (request == _command) await answer.future;
      };
    await app.submit();
    expect(find.text('Saving'), findsOneWidget);
    expect(enabled(), [false, false]);

    answer.complete();
    await app.waitFor(find.text('The server has refused the request'));
    expect(enabled(), [true, true]);
  });

  testApp('"Try again" goes together with the refusal it is about', (
    tester,
    app,
  ) async {
    await openSetup(app, step: 'threshold');
    await tester.enterText(app.field('From this amount'), '200');
    await tester.pump();
    app.server.isOnline = false;
    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(find.text('Try again'), findsOneWidget);

    await app.goOffline();
    await app.submit();
    await app.waitFor(find.text('Server connection needed'));
    expect(find.text('Try again'), findsOneWidget);

    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );
    expect(find.text('Try again'), findsNothing);
    expect(find.text('Continue'), findsOneWidget);
  });

  testApp('a currency is found by its name in every language', (
    tester,
    app,
  ) async {
    await openSetup(app, locale: const Locale('ru', 'PL'));
    await app.tap(choiceOf('Основная валюта'));
    await tester.pumpAndSettle();

    // The one of the region, then the usual ones, then by name.
    final codes = ['PLN zł', 'EUR €', r'USD $', 'AUD'];
    final tops = [
      for (final code in codes)
        tester.getTopLeft(find.textContaining(code).first).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('польский злотый'), findsOneWidget);

    for (final (text, value) in [
      ('евро', 'EUR €'),
      ('Euro', 'EUR €'),
      ('российский рубль', 'RUB ₽'),
      ('russian rub', 'RUB ₽'),
      ('російський рубль', 'RUB ₽'),
      ('usd', r'USD $'),
    ]) {
      await tester.enterText(app.field('Поиск'), text);
      await tester.pump();
      expect(find.text(value), findsOneWidget, reason: text);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
    }
    await tester.enterText(app.field('Поиск'), 'рубль');
    await tester.pump();
    expect(find.text('RUB ₽'), findsOneWidget);
    expect(find.text('белорусский рубль'), findsOneWidget);
  });

  testApp('the chosen time zone and the one of the device come first', (
    tester,
    app,
  ) async {
    await openSetup(app);
    await choose(tester, app, 'Time zone', 'kyiv', 'Europe/Kyiv');
    await app.tap(choiceOf('Time zone'));
    await tester.pumpAndSettle();

    expect(find.text('In English, for example Europe/Warsaw.'), findsOneWidget);
    final tops = [
      for (final zone in ['Europe/Kyiv', 'Europe/Berlin', 'Africa/Abidjan'])
        tester.getTopLeft(find.text(zone)).dy,
    ];
    expect(tops, [...tops]..sort());
  });
}
