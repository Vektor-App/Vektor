import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/columns.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' hide pickDay;
import 'savings_support.dart';

/// Today is December 24, this period is from November 15 on, the payouts are on
/// the 15th.
void main() {
  /// All of [addSavings], with a reserve of 180 on the card.
  SavingsIds addAll(AppHarness app, {List<Warning> warnings = const []}) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(
      withForecast(feed),
      viewsOf(ids),
      reserve: ReserveView(
        accountId: ids.card,
        amount: euros(180),
        lineLeft: euros(0),
      ),
      warnings: warnings,
    );

    return ids;
  }

  testApp('S-7a without a savings account the section leads to one', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 100000);
    await openSavings(app);

    expect(
      find.text('Savings pots and the cushion need a savings account'),
      findsOneWidget,
    );
    expect(find.text('Add a savings pot'), findsNothing);
    await app.tap(find.text('Create a savings account'));
    await app.waitFor(find.text('New account'));
    await type(app, {'On it right now': '500', 'Name': 'Pillow'});
    await app.submit();

    await app.waitFor(find.text('No savings pots yet'));
    expect(payloadOf(app)['type'], 'savings');
    expect(find.text('Add a savings pot'), findsOneWidget);
    expect(find.text('Set up the emergency cushion'), findsOneWidget);
  });

  testApp('S-7 every pot says what is in it and what is missing', (
    tester,
    app,
  ) async {
    addAll(app);
    await openSavings(app);

    // 2,400 + 750 + 300 in the pots, 180 in the reserve.
    expect(find.text('3,630.00'), findsOneWidget);
    expect(find.text('3,450.00 on Pillow, 180.00 on Card'), findsOneWidget);
    expect(find.text('2,400.00'), findsOneWidget);
    expect(find.text('of 3,000.00'), findsOneWidget);
    expect(find.text('building'), findsOneWidget);
    expect(find.text('250.00 this period'), findsOneWidget);
    expect(find.text('not set aside yet'), findsOneWidget);
    expect(
      find.text('Expected full: Feb 15, 2027, also if income is cautious'),
      findsOneWidget,
    );
    expect(find.text('not on track'), findsOneWidget);
    expect(find.text('set aside'), findsOneWidget);
    expect(find.text('Needed by Jul 1, 2027'), findsOneWidget);
    expect(find.text('40.00 left to set aside'), findsOneWidget);
    expect(
      find.text('Expected: Jun 15, 2027, if income is cautious Aug 15, 2027'),
      findsOneWidget,
    );
    expect(find.text('Contingency reserve'), findsOneWidget);
    // There is one already.
    expect(find.text('Set up the emergency cushion'), findsNothing);
  });

  testApp('S-7e a goal that is far away has no date', (tester, app) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(withForecast(feed), [
      savingsOf(
        ids.laptop,
        ids.pillow,
        contribution: 10,
        forecast: const ForecastDates(),
      ),
    ]);
    await openSavings(app);

    expect(
      find.text('Expected: not earlier than in 12 payouts'),
      findsOneWidget,
    );
  });

  testApp('S-7i the warning about an account stays under what is set aside', (
    tester,
    app,
  ) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(
      withForecast(feed),
      [viewsOf(ids).first],
      warnings: [
        SetAsideMoreThanBalance(accountId: ids.pillow, amount: euros(200)),
      ],
    );
    await openSavings(app);

    await expectTogether(
      tester,
      'Set aside',
      'Set aside more than is in the account: 200.00',
    );
  });

  testApp('S-7i more is set aside than there is on the account', (
    tester,
    app,
  ) async {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(
      withForecast(feed),
      viewsOf(ids),
      warnings: [
        SetAsideMoreThanBalance(accountId: ids.pillow, amount: euros(200)),
      ],
    );
    await openSavings(app);

    expect(
      find.text('Set aside more than is in the account: 200.00'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Pillow: enter its balance, or record a transfer to it. If the money '
        'was spent from a savings pot, record the purchase in that pot.',
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Enter a balance'));
    await app.waitFor(find.text('Pillow'));
  });

  testApp('without a connection the pots are shown and nothing changes them', (
    tester,
    app,
  ) async {
    addAll(app);
    await openSavings(app);
    await app.goOffline();
    await app.waitFor(find.textContaining('Data as of'));

    expect(find.text('Summer trip'), findsOneWidget);
    expect(
      find.text('Savings can be changed only with a connection.'),
      findsOneWidget,
    );
    final add = find.ancestor(
      of: find.text('Add a savings pot'),
      matching: find.byType(TextButton),
    );
    expect(tester.widget<TextButton>(add).enabled, isFalse);
    await openPot(app, 'Laptop');
    expect(app.canSubmit, isFalse);
  });

  testApp('in a wide window the pots are beside the total, as on a phone', (
    tester,
    app,
  ) async {
    addAll(app);
    await openSavings(app, size: const Size(1440, 900));

    final total = tester.getTopLeft(find.text('Set aside'));
    final pot = tester.getTopLeft(find.text('Laptop'));
    final add = tester.getTopLeft(find.text('Add a savings pot'));
    expect(pot.dx, greaterThan(total.dx));
    expect(add.dx, greaterThan(pot.dx - 0.01));
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('the section fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      addAll(app);
      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });

    testApp('a section without an account fits it too: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openSavings(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);

      app.server.addAccount('Pillow', type: 'savings');
      app.server.change();
      final add = find.text(lookupAppLocalizations(locale).savingsAdd);
      await app.waitFor(add);
      final label = tester.getRect(add);
      final button = tester.getRect(find.byType(FilledButton));
      expect(label.top - button.top, greaterThanOrEqualTo(8));
      expect(button.bottom - label.bottom, greaterThanOrEqualTo(8));
    });
  }
}
