import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/entry/entry_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show payloadOf, type;
import '../savings/savings_support.dart';
import 'entry_support.dart' show choose, openEntry;

void main() {
  SavingsIds add(AppHarness app) {
    final ids = addSavings(app);
    app.server
      ..addAccount('Cash', minor: 5000)
      ..editFeed = (feed) => withSavings(withForecast(feed), viewsOf(ids));

    return ids;
  }

  testApp('S-7 a transfer is shared out by what is not set aside yet', (
    tester,
    app,
  ) async {
    final ids = add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '290'});
    // The savings account without a choice.
    expect(find.text('To account'), findsOneWidget);
    expect(find.text('Pillow'), findsOneWidget);
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Where does it go?'));

    expect(find.text('250.00 not set aside yet'), findsOneWidget);
    expect(find.text('40.00 not set aside yet'), findsOneWidget);
    await app.submit();
    await app.waitFor(find.text('The transfer is saved'));

    expect(find.byType(EntryScreen), findsNothing);
    expect(payloadOf(app), {
      'accountId': ids.card,
      'amount': euros(-290).toJson(),
      'occurredAt': '2026-12-24T12:00:00.000Z',
      'intent': 'everyday',
      'assignment': ToSavings([
        Split(SavingsTarget.cushion, euros(250)),
        Split(SavingsTarget.goal(ids.laptop), euros(40)),
      ]).toJson(),
    });
  });

  testApp('S-7h all of a transfer has a place', (tester, app) async {
    final ids = add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '500'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Where does it go?'));

    expect(find.text('Share out 210.00 more.'), findsOneWidget);
    expect(app.canSubmit, isFalse);
    await type(app, {'Summer trip': '210'});
    await app.submit();
    await app.waitFor(find.text('The transfer is saved'));

    expect(
      payloadOf(app)['assignment'],
      ToSavings([
        Split(SavingsTarget.cushion, euros(250)),
        Split(SavingsTarget.goal(ids.trip), euros(210)),
        Split(SavingsTarget.goal(ids.laptop), euros(40)),
      ]).toJson(),
    );
  });

  testApp('a transfer between everyday accounts is only that', (
    tester,
    app,
  ) async {
    final ids = add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '20'});
    await choose(app, 'Pillow', 'Cash');
    await app.submit();
    await app.waitFor(find.text('The transfer is saved'));

    expect(payloadOf(app)['assignment'], const OwnTransfer().toJson());
    expect(payloadOf(app)['accountId'], ids.card);
    expect(payloadOf(app)['otherAccountId'], app.server.accounts.keys.last);
  });

  for (final toSavings in [true, false]) {
    testApp('a transfer whose answer is lost is recorded once: $toSavings', (
      tester,
      app,
    ) async {
      add(app);
      await openSavings(app, isFeed: true);
      await openEntry(app);
      await app.tap(find.text('Transfer'));
      await type(app, {'Amount': '290'});

      if (toSavings) {
        await app.tap(find.text('Continue'));
        await app.waitFor(find.text('Where does it go?'));
      } else {
        await choose(app, 'Pillow', 'Cash');
      }

      app.server.losesAnswerTo = 'POST /v1/commands';
      await app.submit();
      await app.waitFor(find.text('Try again'));
      app.clock.advance(const Duration(minutes: 1));
      await app.submit();
      await app.waitFor(find.text('The transfer is saved'));

      expect(app.server.transactions, hasLength(1));
    });
  }

  testApp('a plain transfer that may be saved is not entered again', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '290'});
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Just a transfer, not for savings'));
    await app.waitFor(find.textContaining('will not be saved twice'));

    // "Continue" would record another one.
    expect(app.canSubmit, isFalse);
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The transfer may have been saved already'));
    await app.tap(find.text('Stay'));
    await app.waitFor(find.textContaining('will not be saved twice'));
  });

  testApp('a shared out transfer that may be saved is not entered again', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '290'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Where does it go?'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await app.tap(find.byTooltip('Back'));
    await app.waitFor(find.text('The transfer may have been saved already'));
    await app.tap(find.text('Leave'));

    // Not back to the entry, where the same one could be sent again.
    await app.waitFor(find.text('You can spend'));
    expect(find.byType(EntryScreen), findsNothing);
  });

  testApp('another kind of entry keeps the field and its place', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true, size: const Size(320, 480));
    await openEntry(app);
    await type(app, {'Amount': '290'});
    final field = tester.state(app.field('Amount'));

    await app.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(tester.state(app.field('Amount')), same(field));

    await app.tap(find.text('Expense'));
    await tester.pumpAndSettle();
    expect(tester.state(app.field('Amount')), same(field));
  });

  testApp('a transfer needs two different accounts', (tester, app) async {
    add(app);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '20'});
    await choose(app, 'Pillow', 'Card');

    expect(find.text('Choose two different accounts.'), findsWidgets);
    expect(app.canSubmit, isFalse);
  });

  testApp('without another account a transfer says what is missing', (
    tester,
    app,
  ) async {
    app.server.addAccount('Card', minor: 100000);
    await openSavings(app, isFeed: true);
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '20'});

    expect(
      find.text('Add another account first: a transfer needs two.'),
      findsOneWidget,
    );
    expect(app.canSubmit, isFalse);
  });

  testApp('without a connection a transfer waits, an expense does not', (
    tester,
    app,
  ) async {
    add(app);
    await openSavings(app, isFeed: true);
    await app.goOffline();
    await openEntry(app);
    await type(app, {'Amount': '20'});
    expect(app.canSubmit, isTrue);
    expect(find.text('A transfer needs a connection.'), findsOneWidget);
    await app.tap(find.text('Transfer'));

    expect(app.canSubmit, isFalse);
    // Once.
    expect(
      find.textContaining('A transfer needs a connection'),
      findsOneWidget,
    );
    expect(find.text('Saved on this device, sent later'), findsNothing);
  });

  testApp('S-7 the pot records its contribution', (tester, app) async {
    final ids = add(app);
    await openSavings(app);
    await openPot(app, 'Emergency cushion');
    await app.tap(find.text('Record the transfer'));
    await app.waitFor(find.byType(EntryScreen));

    expect(
      tester.widget<TextField>(app.field('Amount')).controller!.text,
      '250.00',
    );
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Where does it go?'));
    await app.submit();
    await app.waitFor(find.text('+250.00'));

    expect(
      payloadOf(app)['assignment'],
      ToSavings([Split(SavingsTarget.cushion, euros(250))]).toJson(),
    );
    expect(payloadOf(app)['accountId'], ids.card);
  });

  testApp('more than the contribution is for the pot it was opened from', (
    tester,
    app,
  ) async {
    final ids = add(app);
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Record the transfer'));
    await app.waitFor(find.byType(EntryScreen));
    await type(app, {'Amount': '290'});
    await app.tap(find.text('Continue'));
    await app.waitFor(find.text('Where does it go?'));
    await app.submit();
    await app.waitFor(find.text('+290.00'));

    expect(
      payloadOf(app)['assignment'],
      ToSavings([Split(SavingsTarget.goal(ids.laptop), euros(290))]).toJson(),
    );
  });

  testApp('"Continue" stays above the keyboard', (tester, app) async {
    add(app);
    await openSavings(app, isFeed: true, size: const Size(390, 640));
    await openEntry(app);
    await app.tap(find.text('Transfer'));
    await type(app, {'Amount': '290'});
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await app.settle();

    expect(find.text('Continue').hitTestable(), findsOneWidget);
    expect(tester.getRect(find.text('Continue')).bottom, lessThan(640 - 260));
  });

  for (final locale in const [Locale('en'), Locale('ru')]) {
    testApp('the split fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      final isRu = locale.languageCode == 'ru';
      add(app);
      await openSavings(
        app,
        isFeed: true,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
      );
      await app.tap(
        find.byTooltip(
          isRu ? 'Добавить расход или доход' : 'Add an expense or income',
        ),
      );
      await app.waitFor(find.byType(TextField));
      await app.tap(find.text(isRu ? 'Перевод' : 'Transfer'));
      await type(app, {isRu ? 'Сумма' : 'Amount': '290'});
      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
      await app.tap(find.text(isRu ? 'Продолжить' : 'Continue'));
      await app.waitFor(find.text('Laptop'));
      await app.settle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
    });
  }
}
