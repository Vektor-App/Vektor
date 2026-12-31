import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart';
import 'savings_support.dart';

/// Today is December 24, the next payouts are on January 15 and later.
void main() {
  /// The savings account 'Pillow', without pots.
  String addPillow(AppHarness app, {Money? cushionSize}) {
    app.server
      ..addAccount('Card', minor: 98020)
      ..editFeed = (feed) =>
          withSavings(withForecast(feed), const [], cushionSize: cushionSize);

    return app.server.addAccount('Pillow', type: 'savings', minor: 100000);
  }

  testApp('S-7 a goal "by a date" says its contribution before it is added', (
    tester,
    app,
  ) async {
    final pillow = addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    expect(app.canSubmit, isFalse);
    await type(app, {'How much you need': '600', 'Name': 'Glasses'});
    expect(find.text('Choose the date.'), findsOneWidget);
    await pickDay(app, 'Needed by', '31');

    // This period, there is no other payout before it.
    expect(find.text('600.00 with each payout'), findsOneWidget);
    expect(
      find.text('The first contribution is subtracted from “can spend” now.'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    expect(payloadOf(app), {
      'kind': 'goal',
      'data': Goal(
        name: 'Glasses',
        accountId: pillow,
        kind: GoalKind.byDate,
        target: euros(600),
        date: LocalDate(2026, 12, 31),
      ).toJson(),
      'effectiveFrom': '2026-12-24',
    });
  });

  testApp('S-7 a goal "as early as possible" with an opening amount', (
    tester,
    app,
  ) async {
    final pillow = addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await app.tap(find.text('As early as possible'));
    await type(app, {
      'How much you need': '900',
      'Name': 'Laptop',
      'With each payout': '100',
      'Set aside already': '600',
    });

    // Now, on January 15 and on February 15.
    expect(find.text('Expected: Feb 15, 2027'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    expect(payloadOf(app), {
      'kind': 'goal',
      'data': Goal(
        name: 'Laptop',
        accountId: pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ).toJson(),
      'effectiveFrom': '2026-12-24',
      'opening': euros(600).toJson(),
    });
  });

  testApp('S-7 an opening amount that is not on the account is refused', (
    tester,
    app,
  ) async {
    addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await app.tap(find.text('As early as possible'));
    await type(app, {
      'How much you need': '9000',
      'Name': 'Laptop',
      'With each payout': '100',
      'Set aside already': '5000',
    });
    app.server.commandRefusal = (
      'invalidPayload',
      const {'field': 'payload.opening'},
    );
    await app.submit();

    await app.waitFor(
      find.text('There is not that much free money on this account.'),
    );
    expect(app.server.planVersions, isEmpty);
  });

  testApp('S-7 the cushion takes the size of the hint', (tester, app) async {
    final pillow = addPillow(app, cushionSize: euros(6240));
    await openSavings(app);
    await app.tap(find.text('Set up the emergency cushion'));
    await app.waitFor(find.text('Three periods of your plan are 6,240.00'));
    await app.tap(find.text('Use it as the size'));
    await type(app, {'With each payout': '250'});
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    expect(
      payloadOf(app)['data'],
      Cushion(
        accountId: pillow,
        size: euros(6240),
        contribution: euros(250),
      ).toJson(),
    );
  });

  testApp('S-7j the server refuses a date that has passed', (
    tester,
    app,
  ) async {
    addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await type(app, {'How much you need': '600', 'Name': 'Glasses'});
    await pickDay(app, 'Needed by', '25');
    app.server.commandRefusal = ('goalDateInPast', const {});
    await app.submit();

    await app.waitFor(
      find.text('This date has passed. Choose a date in the future.'),
    );
  });

  testApp('S-7j a date that passes while the form is open is not sent', (
    tester,
    app,
  ) async {
    addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await type(app, {'How much you need': '600'});
    await pickDay(app, 'Needed by', '24');
    app.clock.advance(const Duration(days: 1));
    await type(app, {'Name': 'Glasses'});

    expect(
      find.text('This date has passed. Choose a date in the future.'),
      findsWidgets,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('a pot is only on a savings account', (tester, app) async {
    app.server.addAccount('Card');
    addPillow(app);
    app.server.addAccount('Vault', type: 'savings');
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await app.tap(find.text('Pillow'));
    await app.waitFor(find.text('Vault'));

    expect(find.text('Card'), findsNothing);
  });

  testApp('a change of a pot has a day and a reason, and says what it does', (
    tester,
    app,
  ) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) =>
        withSavings(withForecast(feed), viewsOf(ids));
    await openSavings(app);
    await openPot(app, 'Summer trip');
    await app.tap(find.text('Edit'));
    await app.tap(find.text('In the plan'));
    await app.waitFor(find.text('Edit the savings pot'));
    // It is only for a new one.
    expect(find.text('Set aside already'), findsNothing);
    expect(find.text('Nothing has changed yet.'), findsOneWidget);
    await type(app, {'How much you need': '1050', 'Reason': 'Cheaper'});

    // 300 and not 450 more in the 6 payouts from January 15 to June 15.
    expect(
      find.text('50.00 with each payout instead of 75.00'),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    final payload = payloadOf(app);
    expect(payload['itemId'], ids.trip);
    expect(payload['effectiveFrom'], '2027-01-15');
    expect(payload['reason'], 'Cheaper');
    expect((payload['data']! as Map)['target'], euros(1050).toJson());
  });

  for (final isAllocated in [true, false]) {
    testApp(
      isAllocated
          ? 'S-7b a goal by a date that is changed from today gets the new '
                'contribution from the next payout'
          : 'S-7b a goal by a date that was added in this period gets the new '
                'contribution now',
      (tester, app) async {
        final ids = addSavings(app);
        app.server
          ..addOpenPeriod(
            '2026-12-15',
            allocation: [
              PayoutDeduction(
                kind: PayoutDeductionKind.contributions,
                amount: euros(-75),
                items: [
                  CanSpendItem(
                    id: isAllocated ? ids.trip : ids.laptop,
                    amount: euros(-75),
                  ),
                ],
              ),
            ],
          )
          ..editFeed = (feed) => withSavings(withForecast(feed), viewsOf(ids));
        await openSavings(app);
        await openPot(app, 'Summer trip');
        await app.tap(find.text('Edit'));
        await app.tap(find.text('In the plan'));
        await app.waitFor(find.text('Edit the savings pot'));
        await type(app, {'How much you need': '1050', 'Reason': 'Cheaper'});
        await app.tap(choiceOf('From'));
        await app.waitFor(find.byTooltip('Previous month'));
        await tester.tap(find.byTooltip('Previous month'));
        await app.waitFor(find.text('December 2026'));
        await tester.tap(find.text('24').last);
        await tester.tap(find.text('OK'));
        await app.settle();

        expect(
          find.text(
            isAllocated
                ? 'The first contribution comes from the next payout.'
                : 'The first contribution is subtracted from “can spend” now.',
          ),
          findsOneWidget,
        );
        // 1,050 less 750 for 6 payouts, or less 637.50 for this one too.
        expect(
          find.textContaining(
            '${isAllocated ? '50.00' : '58.93'} with each payout',
          ),
          findsOneWidget,
        );
      },
    );
  }

  testApp('another account of a pot takes no contribution again', (
    tester,
    app,
  ) async {
    final ids = addSavings(app);
    app.server
      ..addAccount('Vault', type: 'savings')
      ..editFeed = (feed) => withSavings(withForecast(feed), viewsOf(ids));
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Edit'));
    await app.tap(find.text('In the plan'));
    await app.waitFor(find.text('Edit the savings pot'));
    await app.settle();
    expect(find.textContaining('The first contribution'), findsNothing);
    await app.tap(choiceOf('Account'));
    await app.tap(find.text('Vault'));
    await app.settle();
    expect(find.textContaining('Expected: '), findsOneWidget);
    expect(find.text('If every payout has enough for it.'), findsOneWidget);
    expect(find.textContaining('The first contribution'), findsNothing);

    await type(app, {'With each payout': '70'});
    expect(find.textContaining('The first contribution'), findsOneWidget);
  });

  testApp('a lost answer is not another pot', (tester, app) async {
    addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await app.tap(find.text('As early as possible'));
    await type(app, {
      'How much you need': '900',
      'Name': 'Laptop',
      'With each payout': '100',
    });
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await app.submit();
    await app.waitFor(find.text('The plan is saved'));

    expect(app.server.planVersions, hasLength(1));
  });

  testApp('leaving a form that may be saved warns first', (tester, app) async {
    addPillow(app);
    await openSavings(app);

    for (final isCushion in [false, true]) {
      await app.tap(
        find.text(
          isCushion ? 'Set up the emergency cushion' : 'Add a savings pot',
        ),
      );
      await app.waitFor(find.text('Set aside already'));
      if (!isCushion) await app.tap(find.text('As early as possible'));
      await type(app, {
        if (isCushion) 'Size': '900' else 'How much you need': '900',
        if (!isCushion) 'Name': 'Laptop',
        'With each payout': '100',
      });
      app.server.losesAnswerTo = 'POST /v1/commands';
      await app.submit();
      await app.waitFor(find.text('Try again'));
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('It may have been added already'));
      await app.tap(find.text('Leave'));
      await app.waitUntil(() => find.text('Try again').evaluate().isEmpty);
    }
  });

  testApp('an opening amount that is enough says that the pot is full', (
    tester,
    app,
  ) async {
    addPillow(app);
    await openSavings(app);
    await app.tap(find.text('Add a savings pot'));
    await app.waitFor(find.text('How much you need'));
    await app.tap(find.text('As early as possible'));
    await type(app, {
      'How much you need': '900',
      'Name': 'Laptop',
      'With each payout': '100',
      'Set aside already': '900',
    });

    expect(find.text('The savings pot is full'), findsOneWidget);
    expect(
      find.textContaining(
        'until there is a change, a transfer or a new period',
      ),
      findsOneWidget,
    );
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('the form fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final ids = addSavings(app);
      app.server.editFeed = (feed) =>
          withSavings(withForecast(feed), viewsOf(ids));
      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );
      await app.tap(find.text('Summer trip'));
      await app.waitFor(find.byIcon(Icons.chevron_left_rounded));
      await app.tap(find.text(lookupAppLocalizations(locale).potEdit));
      await app.tap(find.text(lookupAppLocalizations(locale).inPlan));
      await app.waitUntil(
        () => find.byType(TextField).evaluate().length > 2,
        reason: 'the form',
      );
      await app.settle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });
  }
}
