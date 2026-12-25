import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Chip, Split;
import 'package:vektor_app/src/ui/chip.dart';
import 'package:vektor_app/src/ui/history/transaction_line.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show loseAnswer, payloadOf, type;
import 'savings_support.dart';

const _own = 'A transfer from my own account';
const _outside = 'Money from outside';

/// A credit of 100 to the savings, set aside for the laptop. Its debit is not
/// known.
String _addCredit(
  AppHarness app,
  SavingsIds ids, {
  MoneyOrigin? from,
  bool isByRule = false,
  String on = '2026-12-20',
}) {
  final server = app.server;
  final id = server.addTransaction(
    ids.pillow,
    10000,
    at: '${on}T10:00:00.000Z',
    on: on,
  );
  final transfer = server.addTransfer(
    id,
    ToSavings([Split(SavingsTarget.goal(ids.laptop), euros(100))], from: from),
  );
  server.transfers[transfer] = {
    ...server.transfers[transfer]!,
    'debit_tx': null,
    'credit_tx': id,
    'by_rule': isByRule,
  };

  return id;
}

Finder _chosen(String label) => find.byWidgetPredicate(
  (widget) => widget is Chip && widget.label == label && widget.isSelected,
);

void main() {
  SavingsIds add(AppHarness app) {
    final ids = addSavings(app);
    app.server.editFeed = (feed) =>
        withSavings(withForecast(feed), viewsOf(ids));

    return ids;
  }

  Future<void> openSplit(AppHarness app) async {
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
  }

  /// From the history of the account.
  Future<void> openPage(AppHarness app) async {
    await openSavings(app, isFeed: true);
    await app.waitFor(find.text('Pillow'));
    await app.tap(find.text('Pillow').last);
    final line = find.byType(TransactionLine);
    await app.waitFor(line);
    await app.tap(line);
    await app.waitFor(find.text('Money from'));
  }

  Map<String, Object?> assignment(SavingsIds ids, MoneyOrigin from) =>
      ToSavings([
        Split(SavingsTarget.goal(ids.laptop), euros(100)),
      ], from: from).toJson();

  testApp('S-7k the history of the pot does not call it a transfer until that '
      'is said', (tester, app) async {
    _addCredit(app, add(app));
    await openSavings(app);
    await openPot(app, 'Laptop');
    await app.waitFor(find.text('Change where it goes'));

    expect(find.text('Set aside'), findsOneWidget);
    expect(find.text('Transfer'), findsNothing);
  });

  for (final (from, title) in [
    (null, 'Delete the transaction?'),
    (MoneyOrigin.outside, 'Delete the transaction?'),
    (MoneyOrigin.own, 'Delete the transfer?'),
  ]) {
    testApp('S-7k it is deleted under its name: ${from?.name}', (
      tester,
      app,
    ) async {
      final ids = add(app);
      final id = _addCredit(app, ids, from: from);
      app.server.correct(
        id,
        'assignment',
        null,
        ToSavings([
          Split(SavingsTarget.goal(ids.laptop), euros(100)),
        ], from: from).toJson(),
      );
      await openPage(app);
      await app.tap(find.text('Delete'));

      await app.waitFor(find.text(title));
    });
  }

  testApp('S-7k AC-200 a credit alone is not saved until it is said where the '
      'money is from', (tester, app) async {
    final ids = add(app);
    final id = _addCredit(app, ids);
    await openSplit(app);

    expect(find.text('Where is the money from?'), findsOneWidget);
    expect(_chosen(_own), findsNothing);
    expect(_chosen(_outside), findsNothing);
    expect(app.canSubmit, isFalse);
    expect(find.text('Say where the money is from.'), findsOneWidget);
    // Whether it is a transfer is not said yet.
    expect(find.text('To Pillow'), findsOneWidget);
    expect(find.text('Set aside'), findsOneWidget);
    expect(find.textContaining('ransfer to'), findsNothing);
    expect(find.text('Moved to savings'), findsNothing);

    await app.tap(find.text(_outside));
    expect(
      find.text(
        'It does not replace the contribution from the payout: that one stays '
        'until the goal is reached.',
      ),
      findsOneWidget,
    );
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect(payloadOf(app), {
      'transactionId': id,
      'assignment': assignment(ids, MoneyOrigin.outside),
    });

    // The history says it, and the answer can be changed.
    await app.waitFor(find.text(_outside));
    await app.tap(find.text('Change where it goes'));
    await app.waitFor(find.text('Where does it go?'));
    expect(_chosen(_outside), findsOneWidget);
    await app.tap(find.text(_own));
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect(payloadOf(app)['assignment'], assignment(ids, MoneyOrigin.own));
    await app.waitFor(find.text('Transfer'));
    expect(find.text(_outside), findsNothing);
  });

  testApp('S-7k what a rule has set aside is from an own account, and can be '
      'corrected', (tester, app) async {
    final ids = add(app);
    _addCredit(app, ids, isByRule: true);
    await openSplit(app);
    expect(_chosen(_own), findsOneWidget);
    expect(app.canSubmit, isTrue);

    await app.tap(find.text(_outside));
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect(payloadOf(app)['assignment'], assignment(ids, MoneyOrigin.outside));
  });

  testApp('S-7h a transfer whose debit is known is not asked about', (
    tester,
    app,
  ) async {
    final ids = add(app);
    final id = app.server.addTransaction(
      ids.card,
      -10000,
      at: '2026-12-20T10:00:00.000Z',
      on: '2026-12-20',
    );
    app.server.addTransfer(
      id,
      ToSavings([Split(SavingsTarget.goal(ids.laptop), euros(100))]),
      otherAccountId: ids.pillow,
    );
    await openSplit(app);
    expect(find.text('Where is the money from?'), findsNothing);
    expect(find.text('Transfer to Pillow'), findsOneWidget);
    expect(find.text('Moved to savings'), findsOneWidget);
    expect(app.canSubmit, isTrue);

    await app.tap(find.text('Open the transaction'));
    await app.waitFor(find.text('Source'));
    expect(find.text('Money from'), findsNothing);
  });

  group('S-7k a transfer from an own account counts as a contribution', () {
    final hint = find.text('It counts as a contribution of this period.');

    testApp('of the open period', (tester, app) async {
      _addCredit(app, add(app));
      await openSplit(app);
      expect(hint, findsNothing);

      await app.tap(find.text(_own));
      expect(hint, findsOneWidget);

      await app.tap(find.text(_outside));
      expect(hint, findsNothing);
    });

    testApp('but not in a closed one', (tester, app) async {
      _addCredit(app, add(app), on: '2026-11-14');
      await openSplit(app);
      await app.tap(find.text(_own));
      expect(_chosen(_own), findsOneWidget);
      expect(hint, findsNothing);
    });

    testApp('and not when a part has no contribution', (tester, app) async {
      final ids = add(app);
      app.server.editFeed = (feed) => withSavings(withForecast(feed), [
        for (final view in viewsOf(ids))
          if (view.itemId == ids.laptop)
            savingsOf(ids.laptop, ids.pillow, accumulated: 900)
          else
            view,
      ]);
      _addCredit(app, ids);
      await openSplit(app);
      await app.tap(find.text(_own));
      expect(_chosen(_own), findsOneWidget);
      expect(hint, findsNothing);

      await type(app, {'Laptop': '60', 'Emergency cushion': '40'});
      expect(hint, findsNothing);

      await type(app, {'Laptop': '', 'Emergency cushion': '100'});
      expect(hint, findsOneWidget);
    });
  });

  testApp('S-7k after a lost answer the same one is sent again', (
    tester,
    app,
  ) async {
    final ids = add(app);
    _addCredit(app, ids);
    await openSplit(app);
    await app.tap(find.text(_outside));
    loseAnswer(app);
    await app.submit();
    await app.waitFor(find.text('Try again'));
    await tester.ensureVisible(find.text(_own));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_own), warnIfMissed: false);
    await tester.pump();
    expect(_chosen(_outside), findsOneWidget);

    app.clock.advance(const Duration(minutes: 7));
    app.server.losesSync = false;
    app.server.change();
    await app.goOnline();
    await app.settle();
    await app.tap(find.text('Try again'));
    await app.waitFor(find.text('Saved'));
    expect(app.server.applied, hasLength(1));
    expect(payloadOf(app)['assignment'], assignment(ids, MoneyOrigin.outside));
  });

  for (final (from, isByRule, answer, action) in [
    (null, false, 'not said', 'Say it'),
    (null, true, 'my own account', 'Change the source'),
    (MoneyOrigin.own, false, 'my own account', 'Change the source'),
    (MoneyOrigin.outside, false, 'outside', 'Change the source'),
  ]) {
    testApp('S-7k the page of the transaction says where the money is from: '
        '$answer${isByRule ? ', by a rule' : ''}', (tester, app) async {
      final ids = add(app);
      final id = _addCredit(app, ids, from: from, isByRule: isByRule);
      await openPage(app);
      expect(find.text(answer), findsOneWidget);
      expect(
        find.text(_outside),
        from == MoneyOrigin.outside ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('transfer between your accounts'),
        answer == 'my own account' ? findsWidgets : findsNothing,
      );
      expect(
        find.text('Set aside'),
        from == null ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Transfer'),
        from == MoneyOrigin.own ? findsOneWidget : findsNothing,
      );

      expect(
        find.text('The amount and the date cannot be changed'),
        findsOneWidget,
      );

      final next = from == MoneyOrigin.outside ? _own : _outside;
      await app.tap(find.text(action));
      await app.waitFor(find.text('Where is the money from?'));
      // It is under it.
      expect(find.text('Open the transaction'), findsNothing);
      await app.tap(find.text(next));
      await app.submit();
      await app.waitFor(
        find.text(from == MoneyOrigin.outside ? 'my own account' : 'outside'),
      );
      expect(payloadOf(app)['transactionId'], id);
      expect(
        payloadOf(app)['assignment'],
        assignment(
          ids,
          from == MoneyOrigin.outside ? MoneyOrigin.own : MoneyOrigin.outside,
        ),
      );
    });
  }

  testApp('S-7k the history of the transaction has both answers', (
    tester,
    app,
  ) async {
    final ids = add(app);
    final id = _addCredit(app, ids, from: MoneyOrigin.own);
    app.server.correct(
      id,
      'assignment',
      assignment(ids, MoneyOrigin.outside),
      assignment(ids, MoneyOrigin.own),
    );
    await openPage(app);
    await app.waitFor(find.text('Purpose changed'));
    expect(
      find.text(
        'set aside, money from outside \uFFFC set aside, from my own account',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testApp(
    'S-7k the page that is opened from the question does not ask it too',
    (tester, app) async {
      _addCredit(app, add(app));
      await openSplit(app);
      await app.tap(find.text('Open the transaction'));
      await app.waitFor(find.text('not said'));
      expect(find.text('Say it'), findsNothing);
    },
  );

  testApp('S-7k the answer of a closed goal stays as it is', (
    tester,
    app,
  ) async {
    final ids = add(app);
    _addCredit(app, ids);
    await openPage(app);
    await app.waitFor(find.text('Say it'));
    app.server
      ..editFeed = ((feed) => withSavings(withForecast(feed), [
        for (final view in viewsOf(ids))
          if (view.itemId != ids.laptop) view,
      ]))
      ..change();
    await app.waitUntil(() => find.text('Say it').evaluate().isEmpty);
    expect(find.text('Money from'), findsOneWidget);
    expect(find.text('not said'), findsOneWidget);
  });

  testApp('S-7k without a connection the answer cannot be changed', (
    tester,
    app,
  ) async {
    final ids = add(app);
    _addCredit(app, ids);
    await openPage(app);
    await app.waitFor(find.text('Say it'));
    await app.goOffline();
    await app.waitUntil(
      () => !tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Say it'))
          .enabled,
    );
  });

  testApp('S-7k money that is split keeps the answer', (tester, app) async {
    final ids = add(app);
    _addCredit(app, ids, from: MoneyOrigin.outside);
    await openSplit(app);
    await type(app, {'Laptop': '60', 'Emergency cushion': '40'});
    await app.submit();
    await app.waitFor(find.text('Saved'));
    expect((payloadOf(app)['assignment']! as Map)['from'], 'outside');
  });

  for (final language in ['en', 'ru']) {
    testApp('$language: the question fits a small phone in a large font', (
      tester,
      app,
    ) async {
      final isRu = language == 'ru';
      _addCredit(app, add(app));
      await openSavings(
        app,
        locale: Locale(language),
        size: const Size(320, 690),
        textScale: 2,
      );
      await app.tap(find.text('Laptop'));
      await app.tap(
        find.text(isRu ? 'Изменить, куда отложено' : 'Change where it goes'),
      );
      await app.waitFor(
        find.text(isRu ? 'Откуда деньги?' : 'Where is the money from?'),
      );
      await loadNunito(tester);
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);

      await app.tap(
        find.text(isRu ? 'Открыть операцию' : 'Open the transaction'),
      );
      await app.waitFor(find.text(isRu ? 'Откуда деньги' : 'Money from'));
      await tester.pumpAndSettle();
      expect(brokenWords(tester), isEmpty);
    });
  }
}
