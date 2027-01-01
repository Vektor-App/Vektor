import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/entry/balance_screen.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import 'entry_support.dart';

void main() {
  Future<Map<String, Object?>> save(AppHarness app) async {
    await app.tap(find.text('Save'));
    await app.waitUntil(() => app.server.applied.isNotEmpty);
    await app.waitUntil(() => find.byType(BalanceScreen).evaluate().isEmpty);
    await app.tester.pumpAndSettle();

    return app.server.applied.last;
  }

  testApp('S-16a: a balance is entered instead, the feed follows', (
    tester,
    app,
  ) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    await openBalance(app);
    expect(find.text('The app counts 1,000.00'), findsOneWidget);
    expect(find.text('Enter what is on it, 0 is fine.'), findsOneWidget);
    expect(app.canSubmit, isFalse);

    await type(tester, '965.80');
    expect(find.text('34.20 goes to everyday spending'), findsOneWidget);
    expect(find.text('Nothing to review.'), findsOneWidget);
    final command = await save(app);

    expect(find.byType(MainScreen), findsOneWidget);
    expect(command['type'], 'recordBalance');
    expect(command['payload'], {
      'accountId': card,
      'amount': {'minor': 96580, 'currency': 'EUR'},
      'kind': 'available',
      'at': '2026-12-24T12:00:00.000Z',
    });
    await app.waitFor(find.text('1,165.80 until payout'));
  });

  testApp('S-16a: it says what becomes of the difference', (tester, app) async {
    await openFeed(app);
    await openBalance(app);
    const large =
        'It is at or above your threshold of 200.00. After saving it waits in '
        'the review queue';

    for (final (typed, title, text) in [
      ('800.01', '199.99 goes to everyday spending', 'Nothing to review.'),
      ('800', '200.00 is not accounted for', '$large.'),
      (
        '1199.99',
        '199.99 makes everyday spending smaller',
        'Nothing to review.',
      ),
      ('1200', '200.00 came from somewhere', '$large as an inflow.'),
      ('-50', '1,050.00 is not accounted for', '$large.'),
    ]) {
      await type(tester, typed);
      expect(find.text(title), findsOneWidget, reason: typed);
      expect(find.text(text), findsOneWidget, reason: typed);
    }

    // Nothing has changed.
    await type(tester, '1000');
    expect(find.textContaining('everyday spending'), findsNothing);
    expect(app.canSubmit, isTrue);

    // The savings are not in the everyday spending.
    await choose(app, 'Card', 'Pillow');
    await type(tester, '4990');
    expect(find.text('The app counts 5,000.00'), findsOneWidget);
    expect(find.textContaining('everyday spending'), findsNothing);
    await type(tester, '4000');
    expect(find.text('1,000.00 is not accounted for'), findsOneWidget);
  });

  group('a large difference', () {
    Future<void> enterLarge(WidgetTester tester, AppHarness app) async {
      await openFeed(app);
      await openBalance(app);
      await type(tester, '500');
      expect(find.text('500.00 is not accounted for'), findsOneWidget);
    }

    testApp('is saved and reviewed at once', (tester, app) async {
      await enterLarge(tester, app);

      await app.tap(find.text('Save and review'));
      await app.waitFor(find.text('1 thing to review'));

      expect(find.byType(BalanceScreen), findsNothing);
      expect(find.text('-500.00'), findsOneWidget);
      expect(app.server.applied, hasLength(1));
      await app.tap(find.text('Mark as everyday'));
      await app.waitFor(find.text('Nothing to review'));

      // The entry, which it was opened from, is closed too.
      await app.tap(find.byTooltip('Back'));
      await app.waitFor(find.text('You can spend'));
    });

    testApp('is saved and reviewed later', (tester, app) async {
      await enterLarge(tester, app);

      await app.tap(find.text('Save, review later'));
      await app.waitFor(find.text('You can spend'));

      expect(find.byType(BalanceScreen), findsNothing);
      await app.waitUntil(() => app.server.applied.isNotEmpty);
      await tester.pumpAndSettle();
      expect(app.server.applied, hasLength(1));
      expect(find.byTooltip('Back'), findsNothing);
    });

    testApp('cannot be reviewed at once without a connection', (
      tester,
      app,
    ) async {
      await enterLarge(tester, app);
      await app.goOffline();
      await app.waitFor(find.text('Saved on this device, sent later'));

      expect(find.text('Save and review'), findsNothing);
      expect(find.text('Save, review later'), findsNothing);
      expect(find.text('Save'), findsOneWidget);
    });
  });

  testApp('without a threshold nothing waits for a review', (
    tester,
    app,
  ) async {
    app.server.settings['threshold_primary'] = null;
    await openFeed(app);
    await openBalance(app);

    await type(tester, '1');

    expect(find.text('999.00 goes to everyday spending'), findsOneWidget);
  });

  testApp('a posted balance is compared without the holds', (
    tester,
    app,
  ) async {
    final ids = await openFeed(app);
    app.server.editFeed = (feed) => regular(
      FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: CurrentPeriodView(
          balances: [
            for (final balance in feed.current.balances)
              BalanceView(
                accountId: balance.accountId,
                available: balance.available,
                source: balance.source,
                asOf: balance.asOf,
                holds: Money(
                  balance.accountId == ids.card ? -4000 : 0,
                  currencies['EUR']!,
                ),
              ),
          ],
        ),
        canSpend: feed.canSpend,
      ),
    );
    app.server.change();
    await app.waitFor(find.textContaining('hold 40.00'));
    await openBalance(app);

    await app.tap(find.text('Posted'));
    expect(find.text('The app counts 1,040.00'), findsOneWidget);
    await type(tester, '1030');
    expect(find.text('10.00 goes to everyday spending'), findsOneWidget);
    final command = await save(app);

    expect((command['payload']! as Map)['kind'], 'posted');
  });

  testApp('S-8c: an old balance has a link to enter a new one', (
    tester,
    app,
  ) async {
    final ids = await openFeed(app);
    app.server.editFeed = (feed) => regular(
      FeedView(
        rev: feed.rev,
        computedFor: feed.computedFor,
        current: CurrentPeriodView(
          balances: [
            for (final balance in feed.current.balances)
              BalanceView(
                accountId: balance.accountId,
                available: balance.available,
                source: balance.source,
                asOf: balance.accountId == ids.cash
                    ? DateTime.utc(2026, 12, 19)
                    : balance.asOf,
                holds: balance.holds,
              ),
          ],
        ),
        canSpend: feed.canSpend,
      ),
    );
    app.server.change();
    await app.waitFor(find.text('updated 5 days ago'));
    expect(find.text('Enter balance'), findsOneWidget);
    expect(find.text('By the balance as of Dec 19'), findsOneWidget);
    await app.goOffline();
    await app.tap(find.text('Enter balance'));
    await app.waitFor(find.byType(BalanceScreen));
    await app.waitFor(find.text('The app counts 200.00'));
    await type(tester, '150');
    await app.tap(find.text('Save'));

    await app.waitFor(find.text('1,150.00 until payout'));
    expect(
      find.text('Provisional: not everything is sent yet'),
      findsOneWidget,
    );
    expect(find.textContaining('By the balance as of'), findsNothing);
    expect(find.text('updated 5 days ago'), findsNothing);
    expect(find.text('Enter balance'), findsNothing);
    expect(find.text('by hand, today 13:00'), findsOneWidget);
  });

  testApp('numbers that cannot be calculated are corrected by a balance', (
    tester,
    app,
  ) async {
    await openFeed(app);
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));

    await app.tap(find.text('Enter a balance'));
    await app.waitFor(find.byType(TextField));
    expect(find.textContaining('The app counts'), findsNothing);
    await choose(app, 'Card', 'Cash');
    await type(tester, '150');
    expect(find.textContaining('150.00'), findsNothing);
    app.server.hasFeed = true;
    await save(app);

    await app.waitFor(find.text('1,150.00 until payout'));
  });

  testApp('S-16a: without numbers and a connection it says "saved"', (
    tester,
    app,
  ) async {
    const saved = 'What you entered is saved on this device, sent later';
    await openFeed(app);
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    await app.goOffline();
    expect(find.text(saved), findsNothing);

    await app.tap(find.text('Enter a balance'));
    await app.waitFor(find.byType(TextField));
    await type(tester, '150');
    await app.tap(find.text('Save'));

    await app.waitFor(find.text(saved));
    expect(find.text('Then the numbers are calculated again.'), findsOneWidget);
    expect(find.text('The numbers cannot be calculated'), findsOneWidget);

    app.server.hasFeed = true;
    await app.act(() async => app.server.isOnline = true);
    await app.waitFor(find.text('350.00 until payout'));
    expect(find.text(saved), findsNothing);
  });

  /// Every state of the screen.
  Future<void> walk(
    WidgetTester tester,
    AppHarness app,
    Future<void> Function(String state) check,
  ) async {
    app.server
      ..addAccount('Повседневная карта с длинным названием', minor: 99999999999)
      ..editFeed = regular;
    await app.signIn();
    await app.waitFor(find.byType(AccountRow));
    await app.goOffline();
    await tester.pumpAndSettle();
    await app.tap(find.byIcon(Icons.add_rounded));
    await app.waitFor(find.byType(TextField));
    await app.tap(find.byType(TextButton).last);
    await app.waitFor(find.byType(BalanceScreen));
    await app.waitFor(find.byType(TextField));
    await check('empty');

    for (final text in [
      '-999999999999.99',
      '999999999999.99',
      '999999999.98',
      '1000000000',
    ]) {
      await type(tester, text);
      await check(text);
    }
  }

  for (final (name, language, size, textScale, brightness) in [
    ('a small phone', 'ru', const Size(320, 2400), 1.0, Brightness.light),
    ('a phone, dark', 'ru', const Size(390, 2400), 1.0, Brightness.dark),
    ('a large font', 'ru', const Size(320, 2400), 2.0, Brightness.light),
    (
      'a large font, Ukrainian',
      'uk',
      const Size(320, 2400),
      2.0,
      Brightness.light,
    ),
    (
      'a large font, English',
      'en',
      const Size(320, 2400),
      2.0,
      Brightness.dark,
    ),
    ('a wide window', 'ru', const Size(1440, 900), 1.0, Brightness.light),
    ('a low window', 'ru', const Size(900, 400), 1.3, Brightness.dark),
  ]) {
    testApp('the texts fit: $name', (tester, app) async {
      await app.show(
        locale: Locale(language),
        size: size,
        textScale: textScale,
        brightness: brightness,
      );

      // An overflow fails the test by itself.
      await walk(tester, app, (state) async {
        // The colours of the button change for a moment.
        await tester.pump(const Duration(seconds: 1));
        await expectLater(
          tester,
          meetsGuideline(textContrastGuideline),
          reason: state,
        );
      });
    });
  }

  for (final language in ['ru', 'uk']) {
    testApp(
      'no word is broken on a small phone in a large bold font, $language',
      (tester, app) =>
          expectWholeWords(app, language, (check) => walk(tester, app, check)),
    );
  }

  testApp('every control has a name and a size to touch', (tester, app) async {
    final semantics = tester.ensureSemantics();
    await app.show(size: const Size(390, 2400));

    await walk(tester, app, (state) async {
      await expectLater(
        tester,
        meetsGuideline(labeledTapTargetGuideline),
        reason: state,
      );
      await expectLater(
        tester,
        meetsGuideline(iOSTapTargetGuideline),
        reason: state,
      );
    });
    semantics.dispose();
  });
}
