import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/src/local/settings.dart';
import 'package:vektor_app/src/ui/accounts/account_form_screen.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/plan/payout_setup_screen.dart';
import 'package:vektor_app/src/ui/setup/setup_screen.dart';
import 'package:vektor_app/src/ui/theme.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../import/statement_support.dart';

const _command = 'POST /v1/commands';

void main() {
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
    String value,
  ) async {
    await app.tap(choiceOf(label));
    await tester.pumpAndSettle();
    await tester.enterText(app.field('Search'), value);
    await tester.pump();
    await app.tap(find.text(value).last);
    await tester.pumpAndSettle();
  }

  Future<void> enter(
    WidgetTester tester,
    AppHarness app,
    Map<String, String> values,
  ) async {
    for (final MapEntry(key: label, :value) in values.entries) {
      await tester.enterText(app.field(label), value);
    }
    await tester.pump();
  }

  /// The last step of the setup.
  Future<void> openSetup(AppHarness app) async {
    app.server.settings['setup_step'] = 'income';
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('When and how much?'));
  }

  /// From the feed, after a setup without payouts.
  Future<void> openLater(AppHarness app) async {
    await app.show();
    await app.signIn();
    await app.waitFor(find.text('Set up payouts'));
    await app.tap(find.text('Set up payouts'));
    await app.waitFor(find.byType(PayoutSetupScreen));
    await app.waitFor(find.text('Save'));
  }

  Future<void> fill(WidgetTester tester, AppHarness app) async {
    await choose(tester, app, 'Payout day', 'the 15th');
    await enter(tester, app, {
      'Usual income': '2400',
      'Cautious income': '1800',
    });
  }

  List<Object?> types(AppHarness app) => [
    for (final command in app.server.applied) command['type'],
  ];

  Map<String, Object?> payload(AppHarness app, int index) =>
      app.server.applied[index]['payload']! as Map<String, Object?>;

  testApp('S-4 the setup saves the payout day and the income', (
    tester,
    app,
  ) async {
    app.server.addAccount('Pillow', type: 'savings');
    final card = app.server.addAccount('Card');
    await openSetup(app);
    await app.waitFor(find.text('Payout day'));

    // An everyday account is the first choice.
    expect(find.text('Card'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    expect(find.text('Choose the payout day.'), findsOneWidget);
    await choose(tester, app, 'Payout day', 'the 31st');
    expect(find.text('In a shorter month, its last day.'), findsOneWidget);
    await choose(tester, app, 'Payout day', 'the 15th');
    expect(find.text('In a shorter month, its last day.'), findsNothing);
    expect(
      find.text('Enter the usual and the cautious income.'),
      findsOneWidget,
    );
    await enter(tester, app, {
      'Usual income': '2400',
      'Cautious income': '1800',
    });
    await app.submit();

    await app.waitFor(find.byType(MainScreen));
    expect(types(app), ['addPlanItem', 'addPlanItem', 'updateSettings']);
    expect(payload(app, 0), {
      'kind': 'incomeSchedule',
      'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
      'effectiveFrom': '2026-12-24',
    });
    expect(payload(app, 1), {
      'kind': 'expectedIncome',
      'data': ExpectedIncome(
        usual: IncomeAmount(euros(2400)),
        cautious: IncomeAmount(euros(1800)),
      ).toJson(),
      'effectiveFrom': '2026-12-24',
    });
    expect(payload(app, 2), {'setupStep': 'done'});
  });

  for (final isResumed in [false, true]) {
    testApp('"Later" is seen without scrolling, resumed: $isResumed', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      app.server
        ..addAccount('Card')
        ..settings['setup_step'] = isResumed ? 'income' : 'threshold';
      await app.show(locale: const Locale('ru'));
      await app.signIn();
      if (!isResumed) {
        await app.waitFor(find.text('Продолжить'));
        await app.submit();
      }
      await app.waitFor(find.text('Позже'));

      expect(tester.view.physicalSize, const Size(390, 844));
      expect(tester.getRect(find.text('Позже')).bottom, lessThan(844));
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .maxScrollExtent,
        0,
      );
    });
  }

  testApp('S-4h cautious above usual is refused at the field', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openLater(app);
    await fill(tester, app);
    expect(app.canSubmit, isTrue);

    await enter(tester, app, {'Cautious income': '2500'});
    expect(
      find.text('Cautious income cannot be greater than usual.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
    expect(find.text('Lower the cautious income.'), findsOneWidget);
    expect(app.server.applied, isEmpty);
  });

  testApp('a rate for some hours', (tester, app) async {
    app.server.addAccount('Card');
    await openLater(app);
    await choose(tester, app, 'Payout day', 'the 15th');
    await app.tap(find.text('Rate × hours'));
    expect(find.text('Enter the rates and the hours.'), findsOneWidget);
    expect(find.text('Each payout'), findsNothing);

    Finder fields(String label) => app.field(label);
    await tester.enterText(fields('Rate').first, '20,50');
    await tester.enterText(fields('Hours').first, '120');
    await tester.enterText(fields('Rate').last, '20.');
    await tester.enterText(fields('Hours').last, '9x0');
    await tester.enterText(fields('Hours').last, '90');
    await tester.pump();

    expect(find.text('2,460.00'), findsOneWidget);
    expect(find.text('1,800.00'), findsOneWidget);
    await tester.enterText(fields('Rate').first, '999999999999');
    await tester.enterText(fields('Hours').first, '999999999999');
    await tester.pump();
    expect(find.text('This amount is too large.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await tester.enterText(fields('Rate').first, '20,50');
    await tester.enterText(fields('Hours').first, '120');
    await tester.pump();
    await app.submit();

    await app.waitFor(find.byType(MainScreen));
    expect(payload(app, 1)['data'], {
      'type': 'expectedIncome',
      'usual': {
        'type': 'incomeRate',
        'rate': '20.50',
        'hours': '120',
        'currency': 'EUR',
      },
      'cautious': {
        'type': 'incomeRate',
        'rate': '20',
        'hours': '90',
        'currency': 'EUR',
      },
    });
  });

  testApp('without a connection nothing is saved, then it can be tried again', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openLater(app);
    await fill(tester, app);
    await app.goOffline();
    await app.submit();
    await app.waitFor(find.text('Server connection needed'));
    expect(app.server.requests, isNot(contains(_command)));
    expect(find.text('2400'), findsOneWidget);

    await app.goOnline();
    await app.submit();
    await app.waitFor(find.byType(AccountRow));
    expect(types(app), ['addPlanItem', 'addPlanItem']);
  });

  testApp('half of it is saved: only the rest is asked for and sent', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openSetup(app);
    await app.waitFor(find.text('Payout day'));
    await fill(tester, app);
    var count = 0;
    app.server.before = (request) async {
      if (request == _command && ++count == 2) app.server.isOnline = false;
    };

    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    expect(types(app), ['addPlanItem']);
    // The day is saved.
    expect(find.text('Payout day'), findsNothing);
    expect(find.text('2400'), findsOneWidget);
    app.server.before = null;
    await app.goOnline();
    await app.submit();

    await app.waitFor(find.byType(MainScreen));
    expect(types(app), ['addPlanItem', 'addPlanItem', 'updateSettings']);
  });

  testApp('a lost answer about the day: it is not added twice', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card');
    await openLater(app);
    await fill(tester, app);
    app.server
      ..losesAnswerTo = _command
      ..losesSync = true;

    await app.submit();
    await app.waitFor(find.text('Server unavailable'));
    app.server.losesSync = false;
    await app.goOnline();
    await app.submit();

    await app.waitFor(find.byType(AccountRow));
    expect(types(app), ['addPlanItem', 'addPlanItem']);
  });

  testApp('"Later" ends the setup without payouts', (tester, app) async {
    app.server.addAccount('Card');
    await openSetup(app);
    await app.waitFor(find.text('Later'));
    app.server.isOnline = false;
    await app.tap(find.text('Later'));
    await app.waitFor(find.text('Server unavailable'));
    // The main button is about the payouts.
    expect(find.text('Try again'), findsNothing);
    await app.goOffline();
    await app.tap(find.text('Later'));
    await app.waitFor(find.text('Server connection needed'));
    expect(find.text('Try again'), findsNothing);
    await app.goOnline();
    await app.tap(find.text('Later'));

    await app.waitFor(find.byType(MainScreen));
    expect(types(app), ['updateSettings']);
    expect(app.server.settings['setup_step'], 'done');
  });

  for (final (name, hasAccount, isFilled) in [
    ('the payouts', true, true),
    ('"Later"', true, false),
    ('"Later" without an account', false, false),
  ]) {
    testApp('the setup does not close the only screen: it ends with $name', (
      tester,
      app,
    ) async {
      if (hasAccount) app.server.addAccount('Card');
      await openSetup(app);
      // On a device the answer can come before the frame that opens the main
      // screen: here that frame never comes.
      final data = app.session.data;
      late Settings settings;
      await waitForData(app, data.settings, (next) {
        if (next != null) settings = next;

        return next != null;
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: SetupScreen(data: data, settings: settings),
        ),
      );
      await app.waitFor(find.text('Later'));

      if (isFilled) {
        await fill(tester, app);
        await app.submit();
      } else {
        await app.tap(find.text('Later'));
      }

      await app.waitUntil(() => app.server.settings['setup_step'] == 'done');
      await app.waitUntil(() => find.text('Saving').evaluate().isEmpty);
      await tester.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
    });
  }

  testApp('while the rest is being saved the fields stay', (tester, app) async {
    app.server.addAccount('Card');
    await openSetup(app);
    await app.waitFor(find.text('Payout day'));
    await fill(tester, app);
    final answer = Completer<void>();
    var count = 0;
    app.server.before = (request) async {
      if (request == _command && ++count == 2) await answer.future;
    };

    await app.submit();
    await app.waitUntil(() => count == 2);
    await app.settle();
    expect(find.text('Payout day'), findsOneWidget);
    expect(find.text('Saving'), findsOneWidget);

    answer.complete();
    await app.waitFor(find.byType(MainScreen));
  });

  testApp('payouts that another device has set up only end the setup', (
    tester,
    app,
  ) async {
    final card = app.server.addAccount('Card');
    app.server
      ..addPlanVersion(IncomeSchedule(day: 15, accountId: card))
      ..addPlanVersion(
        ExpectedIncome(
          usual: IncomeAmount(euros(2400)),
          cautious: IncomeAmount(euros(1800)),
        ),
      );
    await openSetup(app);
    await app.waitFor(find.text('Continue'));
    expect(find.text('Payout day'), findsNothing);
    await app.submit();

    await app.waitFor(find.byType(MainScreen));
    expect(types(app), ['updateSettings']);
  });

  testApp('without an account it asks for one first', (tester, app) async {
    await openSetup(app);
    await app.waitFor(find.text('Add an account first'));
    expect(find.text('Later'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.byType(AccountFormScreen));
    await enter(tester, app, {'On it right now': '0', 'Name': 'Cash'});
    await app.submit();

    await app.waitFor(find.text('Payout day'));
    expect(find.text('Cash'), findsOneWidget);
  });
}
