import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import 'savings_support.dart';

/// What the feed, the breakdown, a payout and the history of the plan say about
/// the savings.
void main() {
  SavingsIds add(
    AppHarness app, {
    List<Warning> Function(SavingsIds ids)? warnings,
  }) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) => withSavings(
      withForecast(feed),
      viewsOf(ids),
      warnings: warnings?.call(ids) ?? const [],
      marks: [GoalReached(ids.laptop, euros(900)), CushionFull(euros(3150))],
      deductions: [
        PayoutDeduction(
          kind: PayoutDeductionKind.contributions,
          amount: euros(-425),
          items: [
            CanSpendItem(id: ids.cushion, amount: euros(-250)),
            CanSpendItem(id: ids.trip, amount: euros(-75)),
            CanSpendItem(id: ids.laptop, amount: euros(-100)),
          ],
        ),
      ],
    );

    return ids;
  }

  testApp('S-7 the feed says what is not set aside yet', (tester, app) async {
    add(app);
    await openSavings(app, isFeed: true);
    // The feed can be drawn before the names of the pots are read.
    await app.waitFor(find.text('Laptop: not set aside yet'));

    expect(find.text('Emergency cushion: not set aside yet'), findsOneWidget);
    expect(find.text('Laptop: not set aside yet'), findsOneWidget);
    expect(find.text('Summer trip: not set aside yet'), findsNothing);
    await app.tap(find.text('Laptop: not set aside yet'));
    await app.waitFor(find.byType(EntryScreen));
    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '40.00',
    );
  });

  testApp('S-7c the feed says which pot is not on track', (tester, app) async {
    add(app);
    await openSavings(app, isFeed: true);

    await app.waitFor(find.text('Summer trip: not on track'));
    await app.tap(find.text('Open the savings pot'));
    await app.waitFor(find.text('Not on track for Jul 1, 2027'));
  });

  testApp('S-7i the feed says that more is set aside than there is', (
    tester,
    app,
  ) async {
    add(
      app,
      warnings: (ids) => [
        SetAsideMoreThanBalance(accountId: ids.pillow, amount: euros(200)),
      ],
    );
    await openSavings(app, isFeed: true);

    expect(
      find.textContaining('Set aside more than is in the account: 200.00'),
      findsOneWidget,
    );
    expect(find.text('Enter balance'), findsOneWidget);
  });

  testApp('S-7 "can spend" names what is not set aside yet', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    await app.tap(find.text('What it is made of').first);
    await app.waitFor(find.text('Contributions not set aside'));

    expect(find.text('Emergency cushion'), findsOneWidget);
    expect(find.text('250.00'), findsOneWidget);
    await app.tap(find.text('Laptop'));
    await app.waitFor(find.text('Accumulated'));
  });

  testApp('S-8 a payout names its contributions and what they reach', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    // In the list of the payouts too.
    await app.waitFor(find.text('Laptop: reached'));
    expect(find.text('Cushion full'), findsOneWidget);
    await app.tap(find.text('What it is made of').last);
    await app.waitFor(find.text('Free after'));

    expect(
      find.text('Contributions to savings pots and the cushion'),
      findsOneWidget,
    );
    expect(find.text('Emergency cushion'), findsOneWidget);
    expect(find.text('Summer trip'), findsOneWidget);
    expect(find.text('75.00'), findsOneWidget);
    expect(find.text('Laptop: reached'), findsOneWidget);
    expect(find.text('900.00 after this payout'), findsOneWidget);
    expect(find.text('Cushion full'), findsOneWidget);
    expect(find.text('3,150.00 after this payout'), findsOneWidget);
  });

  testApp('S-11 the plan history shows the date of a goal before and after', (
    tester,
    app,
  ) async {
    final ids = add(app);
    app.server.addPlanVersion(
      Goal(
        name: 'Laptop',
        accountId: ids.pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(50),
      ),
      itemId: ids.laptop,
      reason: 'A smaller step',
      was: Goal(
        name: 'Laptop',
        accountId: ids.pillow,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      ),
      goalDates: GoalDates(
        before: ForecastDates(
          usual: LocalDate(2027, 6, 15),
          cautious: LocalDate(2027, 6, 15),
        ),
        after: const ForecastDates(),
      ),
    );
    await openSavings(app, isFeed: true);
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(find.text('Plan history'));
    await app.waitFor(find.text('Emergency cushion added'));

    expect(
      find.text(
        'as early as possible, 100.00 with each payout \uFFFC '
        'as early as possible, 50.00 with each payout',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Expected: Jun 15, 2027, also if income is cautious \uFFFC '
        'not earlier than in 12 payouts',
        findRichText: true,
      ),
      findsOneWidget,
    );
    expect(find.text('1,200.00, by Jul 1, 2027, Pillow'), findsOneWidget);
  });

  testApp('S-11b a pot with money says why it cannot be undone', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    await app.tap(find.byIcon(Icons.article_outlined));
    await app.tap(find.text('Plan history'));
    await app.waitFor(find.text('Laptop added'));
    app.server.commandRefusal = ('undoUnavailable', const {});
    await app.tap(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.semanticsLabel == 'Undo: Laptop',
      ),
    );
    await app.waitFor(find.text('Undo the change?'));
    await app.submit();

    await app.waitFor(find.textContaining('there is money in it already'));
  });

  for (final locale in const [Locale('en'), Locale('ru'), Locale('uk')]) {
    testApp('the feed fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      add(app);
      await openSavings(
        app,
        isFeed: true,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );
      await app.settle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });
  }
}
