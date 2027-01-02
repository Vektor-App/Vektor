import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/ui/settings/currency_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/accounts_screen.dart';
import 'package:vektor_app/src/ui/auth/devices_screen.dart';
import 'package:vektor_app/src/ui/choice_screen.dart';
import 'package:vektor_app/src/ui/entry.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/module_switch.dart';
import 'package:vektor_app/src/ui/auth/new_password_screen.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';
import 'package:vektor_app/src/ui/settings/language_screen.dart';
import 'package:vektor_app/src/ui/settings/settings_screen.dart';
import 'package:vektor_app/src/ui/settings/time_zone_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';

const _command = 'POST /v1/commands';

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
    await app.waitUntil(() => app.server.settings['language'] == 'en');
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('1,200.50'));
  });

  testApp('a language of a newer version: the one of the device', (
    tester,
    app,
  ) async {
    final texts = lookupAppLocalizations(const Locale('uk'));
    app.server.settings['language'] = 'pl';
    await app.show(locale: const Locale('uk'));
    await app.signIn();
    await app.tap(find.byIcon(Icons.more_horiz_rounded));
    await app.tap(find.text(texts.settings));

    await app.waitFor(find.text('Українська'));
    expect(find.text(texts.language), findsOneWidget);
  });

  testApp('Ukrainian is chosen and saved', (tester, app) async {
    await openSettings(app);
    await app.tap(find.text('Language'));
    await tester.pumpAndSettle();
    await app.tap(find.text('Українська'));

    await app.waitUntil(() => app.server.settings['language'] == 'uk');
    final texts = lookupAppLocalizations(const Locale('uk'));
    await app.tap(find.byTooltip(texts.back));
    await app.waitFor(find.text('1\u00A0200,50'));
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
    await app.tap(find.text('Data and account'));
    await app.waitFor(find.text('Sign out'));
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

  testApp('the password is changed from here', (tester, app) async {
    await openSettings(app);

    await app.tap(find.text('Change the password'));
    await tester.pumpAndSettle();

    expect(find.byType(NewPasswordScreen), findsOneWidget);
    await tester.enterText(app.field('Current password'), password);
    await tester.enterText(app.field('New password'), 'another horse');
    await tester.enterText(app.field('Repeat it'), 'another horse');
    await tester.pump();
    await app.submit();
    await app.waitFor(find.text('The password is changed').hitTestable());
    expect(find.byType(NewPasswordScreen), findsNothing);

    // Only until the next action.
    await app.tap(find.text('Change the password'));
    await tester.pumpAndSettle();
    await app.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('The password is changed'), findsNothing);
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
    expect(find.text('Enter an amount above zero.'), findsOneWidget);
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
        'The main currency can be changed only while there is nothing in the app yet, so it stays as it was.',
      ),
    );
    expect(find.text('30000'), findsOneWidget);
  });

  Future<void> openLanguage(WidgetTester tester, AppHarness app) async {
    await openSettings(app);
    await app.tap(find.text('Language'));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageScreen), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  }

  testApp('a language is saved by the tap', (tester, app) async {
    await openLanguage(tester, app);
    final ids = <String>[];
    final answer = Completer<void>();
    app.server
      ..onCommand = ids.add
      ..before = (request) async {
        if (request == _command) await answer.future;
      };

    // The one that is already used.
    await app.tap(find.text('English'));
    expect(ids, isEmpty);

    await app.tap(find.text('Русский'));
    expect(find.text('Язык'), findsNWidgets(2));
    expect(find.text('Сохраняем'), findsOneWidget);
    answer.complete();
    await app.waitUntil(() => find.text('Сохраняем').evaluate().isEmpty);
    expect(find.text('Язык'), findsNWidgets(2));
    expect(app.server.applied.single['payload'], {'language': 'ru'});

    // The same one again later is a new command.
    await app.tap(find.text('English'));
    await app.waitUntil(() => app.server.settings['language'] == 'en');
    await app.waitFor(find.text('Language'));
    await app.waitUntil(() => find.text('Saving').evaluate().isEmpty);
    await app.tap(find.text('Русский'));
    await app.waitUntil(() => app.server.settings['language'] == 'ru');
    expect(ids.toSet(), hasLength(3));
    await app.waitUntil(() => find.text('Сохраняем').evaluate().isEmpty);
    await app.tap(find.byTooltip('Назад'));
    await app.waitFor(find.text('Настройки'));
  });

  testApp('without a connection the language stays as it was', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    await app.goOffline();

    await app.tap(find.text('Русский'));

    await app.waitFor(find.text('Server connection needed'));
    expect(find.text('Language'), findsNWidgets(2));
    expect(app.server.requests, isNot(contains(_command)));
    expect(await tester.runAsync(app.session.db.countUnsent), 0);

    await app.goOnline();
    await app.waitUntil(
      () => find.text('Server connection needed').evaluate().isEmpty,
    );
    expect(find.byType(FilledButton), findsNothing);
  });

  testApp('a server that is away: the language goes back until it is saved', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    app.server.isOnline = false;

    await app.tap(find.text('Русский'));
    await app.waitFor(find.text('Server unavailable'));
    expect(find.text('Language'), findsNWidgets(2));

    await app.goOnline();
    await app.tap(find.text('Try again'));
    await app.waitUntil(() => app.server.settings['language'] == 'ru');
    await app.waitUntil(() => find.text('Язык').evaluate().length == 2);
    expect(app.server.applied, hasLength(1));
  });

  testApp('a lost answer to a saved language: the same command again', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    final ids = <String>[];
    final sync = Completer<void>();
    app.server
      ..onCommand = ids.add
      ..losesAnswerTo = _command
      ..syncHeld = sync.future;
    await app.tap(find.text('Русский'));
    await app.waitFor(find.text('Server unavailable'));

    await app.tap(find.text('Try again'));
    await app.waitUntil(() => ids.length == 2);
    expect(ids.toSet(), hasLength(1));
    sync.complete();

    await app.waitUntil(() => find.text('Язык').evaluate().length == 2);
    expect(app.server.applied, hasLength(1));
  });

  testApp('a language of another device takes the place of the chosen one', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    await app.tap(find.text('Русский'));
    await app.waitUntil(() => app.server.settings['language'] == 'ru');
    await app.waitUntil(() => find.text('Сохраняем').evaluate().isEmpty);

    app.server
      ..settings['language'] = 'en'
      ..change();

    await app.waitUntil(() => find.text('Language').evaluate().length == 2);
    expect(find.byType(FilledButton), findsNothing);
  });

  testApp('a tap on the shown language drops the one that was refused', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    final ids = <String>[];
    app.server
      ..onCommand = ids.add
      ..commandRefusal = ('notFound', const {});
    await app.tap(find.text('Русский'));
    await app.waitFor(find.text('The server has refused the request'));

    await app.tap(find.text('English'));

    expect(find.text('The server has refused the request'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
    expect(ids, hasLength(1));
  });

  testApp('a lost answer: a tap on the shown language is saved after it', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    final sync = Completer<void>();
    app.server
      ..losesAnswerTo = _command
      ..syncHeld = sync.future;
    await app.tap(find.text('Русский'));
    await app.waitFor(find.text('Server unavailable'));
    expect(app.server.settings['language'], 'ru');

    await app.tap(find.text('English'));
    await app.waitUntil(() => app.server.settings['language'] == 'en');
    sync.complete();

    await app.waitUntil(() => find.byType(FilledButton).evaluate().isEmpty);
    expect(find.text('Language'), findsNWidgets(2));
    expect(find.text('Server unavailable'), findsNothing);
    expect(
      [for (final command in app.server.applied) command['payload']],
      [
        {'language': 'ru'},
        {'language': 'en'},
      ],
    );
  });

  testApp('Enter on the language that is used keeps the focus', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    final ids = <String>[];
    app.server.onCommand = ids.add;
    bool hasFocus() =>
        Focus.of(tester.element(find.text('English'))).hasPrimaryFocus;

    for (var i = 0; i < 5 && !hasFocus(); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(hasFocus(), isTrue);

    await app.act(() => tester.sendKeyEvent(LogicalKeyboardKey.enter));

    expect(hasFocus(), isTrue);
    expect(ids, isEmpty);
  });

  testApp('a lost answer: nothing to repeat when the language came anyway', (
    tester,
    app,
  ) async {
    await openLanguage(tester, app);
    final sync = Completer<void>();
    app.server
      ..losesAnswerTo = _command
      ..syncHeld = sync.future;
    await app.tap(find.text('Русский'));
    await app.waitFor(find.text('Server unavailable'));

    sync.complete();
    await app.waitUntil(() => find.text('Язык').evaluate().length == 2);
    expect(find.text('Сервер недоступен'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);

    // Also after a later change.
    app.server
      ..settings['language'] = 'en'
      ..change();
    await app.waitUntil(() => find.text('Language').evaluate().length == 2);
    expect(find.text('Server unavailable'), findsNothing);
    expect(find.byType(FilledButton), findsNothing);
  });

  testApp('Esc closes every screen that was opened from another one', (
    tester,
    app,
  ) async {
    Future<void> escape() async {
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
    }

    Future<void> open(Finder finder) async {
      await app.tap(finder);
      await tester.pumpAndSettle();
    }

    await openSettings(app);

    for (final entry in [
      'Language',
      'Large expense from',
      'Change the password',
    ]) {
      await open(find.text(entry));
      expect(find.byType(SettingsScreen), findsNothing, reason: entry);
      await escape();
      expect(find.byType(SettingsScreen), findsOneWidget, reason: entry);
    }

    await open(find.text('Time zone'));
    await open(find.text('Europe/Berlin'));
    expect(find.byType(ChoiceScreen), findsOneWidget);
    await tester.tap(app.field('Search'));
    await escape();
    expect(find.byType(ChoiceScreen), findsNothing);
    expect(find.byType(TimeZoneScreen), findsOneWidget);
    await escape();
    await escape();
    expect(find.byType(SettingsScreen), findsNothing);

    app.server
      ..addAccount('Cash')
      ..change();
    await app.waitFor(find.text('1 account'));

    for (final (entry, screen) in [
      ('Accounts', AccountsScreen),
      ('Devices', DevicesScreen),
    ]) {
      await open(find.text(entry));
      expect(find.byType(screen), findsOneWidget);
      await escape();
      expect(find.byType(screen), findsNothing);
    }

    await open(find.text('Accounts'));
    await app.waitFor(find.byTooltip('Delete Cash'));

    for (final button in [
      find.byTooltip('Delete Cash'),
      find.text('Add an account'),
    ]) {
      await open(button);
      expect(find.byType(AccountsScreen), findsNothing);
      await escape();
      expect(find.byType(AccountsScreen), findsOneWidget);
    }

    // Nothing under the main screen.
    await escape();
    await escape();
    expect(find.byType(MainScreen), findsOneWidget);
  });

  testApp('S-3: the shared expenses are turned on with one press', (
    tester,
    app,
  ) async {
    await openSettings(app);

    await app.tap(find.text('Shared expenses'));
    await app.waitUntil(
      () => tester.widget<Switch>(find.byType(Switch).at(2)).value,
    );

    expect(app.server.applied.single['payload'], {
      'module': {'name': 'sharedExpenses', 'isOn': true},
    });
  });

  testApp('S-3: the scenarios are turned on with one press', (
    tester,
    app,
  ) async {
    await openSettings(app);

    await app.tap(find.text('Scenarios'));
    await app.waitUntil(
      () => tester
          .widget<ModuleSwitch>(find.widgetWithText(ModuleSwitch, 'Scenarios'))
          .value,
    );

    expect(app.server.applied.single['payload'], {
      'module': {'name': 'scenarios', 'isOn': true},
    });
  });

  testApp('a module is turned on and off with one press', (tester, app) async {
    app.server.settings['modules'] = ['scenarios'];
    await openSettings(app);
    bool isOn() => tester.widget<Switch>(find.byType(Switch).first).value;
    expect(isOn(), isFalse);
    // Before any press.
    expect(
      find.text(
        'A module that is off hides its data and does not delete it. '
        'Debts are not in “can spend” and the forecast then. '
        'The second currency is never in them, even when it is on.',
      ),
      findsOneWidget,
    );

    app.server.commandRefusal = ('busy', const {});
    await app.tap(find.text('Debts'));
    await app.waitFor(find.byType(RefusalBlock));
    expect(isOn(), isFalse);

    app.server.commandRefusal = null;
    await app.tap(find.text('Debts'));
    await tester.pump();
    expect(find.text('Saving'), findsOneWidget);
    await app.waitUntil(isOn);
    await app.waitUntil(() => find.text('Saving').evaluate().isEmpty);
    // Only this one: another device can have changed the others.
    expect(app.server.applied.single['payload'], {
      'module': {'name': 'debts', 'isOn': true},
    });
    expect(app.server.settings['modules'], ['scenarios', 'debts']);
    expect(find.byType(RefusalBlock), findsNothing);
    await app.settle();

    app.server.commandRefusal = ('busy', const {});
    await app.tap(find.text('Debts'));
    await app.waitFor(find.byType(RefusalBlock));
    expect(isOn(), isTrue);

    // The answer is lost, but the settings come.
    app.server
      ..commandRefusal = null
      ..losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Debts'));
    await app.waitUntil(() => !isOn());
    await app.settle();
    expect(app.server.applied.last['payload'], {
      'module': {'name': 'debts', 'isOn': false},
    });
    expect(find.byType(RefusalBlock), findsNothing);

    await app.tap(find.text('Debts'));
    await app.waitUntil(isOn);
    await app.settle();
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('Debts'));
  });

  group('AC-206: the second currency', () {
    const ofAccount = 'An account is in this currency';
    const ofLedger =
        'The ledger with sam is in this currency. Break the link to change it.';

    Entry second(WidgetTester tester) => tester.widget<Entry>(
      find.widgetWithText(Entry, 'Second currency').first,
    );

    testApp('is fixed by an active link whose ledger is in it, until the link '
        'is broken', (tester, app) async {
      app.server.turnOnSecond();
      final sam = app.server.addPair('sam', PairStatus.active, currency: 'CZK');
      await openSettings(app);
      await app.waitFor(find.text(ofLedger));
      expect(second(tester).onTap, isNull);

      app.server
        ..addAccount('Crowns', isSecond: true)
        ..change();
      await app.waitFor(find.text(ofAccount));
      expect(find.text(ofLedger), findsNothing);
      app.server.deleteAccount(app.server.accounts.keys.last);
      await app.waitFor(find.text(ofLedger));

      app.server.setPairStatus(sam, PairStatus.broken);
      await app.waitUntil(() => second(tester).onTap != null);
      expect(second(tester).text, isNull);
      await app.tap(find.text('CZK Kč'));
      await app.waitFor(find.byType(CurrencyScreen));
      await app.settle();
      await app.tap(find.text('CZK Kč'));
      await app.waitFor(find.byType(ChoiceScreen));
    });

    testApp('is not fixed by an invitation or by a ledger in the main one', (
      tester,
      app,
    ) async {
      app.server
        ..turnOnSecond()
        ..addPair('kim', PairStatus.active)
        ..addPair('sam', PairStatus.invited, currency: 'CZK');
      await openSettings(app);
      await app.waitUntil(() => second(tester).onTap != null);
      expect(second(tester).text, isNull);
    });

    testApp('cannot be changed when the other one accepts meanwhile', (
      tester,
      app,
    ) async {
      app.server.turnOnSecond();
      final sam = app.server.addPair(
        'sam',
        PairStatus.invited,
        currency: 'CZK',
      );
      await openSettings(app);
      await app.waitUntil(() => second(tester).onTap != null);
      await app.tap(find.text('CZK Kč'));
      await app.waitFor(find.byType(CurrencyScreen));
      await app.settle();
      expect(find.text(ofLedger), findsNothing);

      app.server.setPairStatus(sam, PairStatus.active);
      await app.waitFor(find.text(ofLedger));
      await app.tap(find.text('CZK Kč'));
      await tester.pumpAndSettle();
      expect(find.byType(ChoiceScreen), findsNothing);
    });
  });

  // The last ones: the real letters stay for the whole file.
  for (final language in ['ru', 'uk']) {
    testApp('no word of a currency is broken, $language', (tester, app) async {
      await loadNunito(tester);
      final texts = lookupAppLocalizations(Locale(language));
      await app.show(
        locale: Locale(language),
        size: const Size(320, 568),
        textScale: 2,
      );
      await app.signIn();
      await app.tap(find.byIcon(Icons.more_horiz_rounded));
      await app.tap(find.text(texts.settings));
      await app.tap(find.text(texts.mainCurrency));
      await tester.pumpAndSettle();
      await app.tap(find.text('EUR €'));
      await app.waitFor(find.byType(ChoiceScreen));

      for (final code in ['AZN', 'BAM', 'TMT']) {
        await tester.enterText(app.field(texts.search), code);
        await tester.pumpAndSettle();
        expect(find.byType(ChoiceOption), findsOneWidget);
        expect(brokenWords(tester), isEmpty);
      }
    });
  }
}
