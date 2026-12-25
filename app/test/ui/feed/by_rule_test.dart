import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/src/ui/history/transaction_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../../support/forecast.dart';
import '../../support/savings.dart';
import '../plan/plan_support.dart' show payloadOf;
import '../savings/savings_support.dart';

void main() {
  /// A rule has set 100 of a transaction aside for the laptop, which is seen
  /// while the period [isOpen]. Gives the id of the transaction.
  Future<String> openFeed(
    AppHarness app, {
    int minor = -10000,
    String kind = 'everyday',
    bool isJoined = false,
    bool isOpen = true,
    Locale locale = const Locale('en'),
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    final server = app.server;
    final ids = addSavings(app);
    final target = SavingsTarget.goal(ids.laptop);
    String side(int minor, Map<String, Object?> columns) =>
        server.addTransaction(
          minor < 0 ? ids.card : ids.pillow,
          minor,
          at: '2026-12-20T10:00:00.000Z',
          on: '2026-12-20',
          columns: columns,
        );
    final id = side(minor, {'kind': kind});
    final transfer = server.setAsideByRule(id, target);
    if (isJoined) {
      server.transfers[transfer]!['credit_tx'] = side(-minor, {
        'kind': 'everyday',
        'transfer_id': transfer,
      });
    }

    server.editFeed = (feed) => withSavings(
      withForecast(feed),
      viewsOf(ids),
      warnings: [
        if (isOpen && server.transfers[transfer]?['by_rule'] == true)
          SetAsideByRule(transactionId: id, target: target, amount: euros(100)),
      ],
    );
    await openSavings(
      app,
      isFeed: true,
      locale: locale,
      size: size,
      textScale: textScale,
      brightness: brightness,
    );

    return id;
  }

  for (final (name, minor, kind, isJoined, now) in [
    (
      'an expense',
      -10000,
      'everyday',
      false,
      'It counts as an everyday expense now.',
    ),
    (
      'an inflow',
      10000,
      'everyday',
      false,
      'It counts as everyday income now.',
    ),
    ('a large expense', -10000, 'large', false, 'Say in "Review" what it was.'),
    (
      'both sides',
      -10000,
      'everyday',
      true,
      'It is just a transfer between your accounts now, nothing is spent.',
    ),
  ]) {
    testApp('S-7g what a rule has set aside is taken back: $name', (
      tester,
      app,
    ) async {
      final id = await openFeed(
        app,
        minor: minor,
        kind: kind,
        isJoined: isJoined,
      );
      await app.waitFor(find.text('Set aside by rule'));
      final origin = minor < 0
          ? 'Dec 20, 11:00, from Card'
          : 'Dec 20, 11:00, to Pillow';
      await app.waitFor(find.text('100.00 for Laptop\n$origin'));
      expect(
        find.bySemanticsLabel('Cancel assignment: 100.00 for Laptop, $origin'),
        findsOneWidget,
      );
      await app.tap(find.text('Open'));
      await app.waitFor(find.byType(TransactionScreen));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      await app.tap(find.text('Cancel assignment'));
      await app.waitFor(find.text('100.00 is not set aside any more'));
      await tester.pumpAndSettle();

      final [laptop] = [
        for (final version in app.server.planVersions)
          if ((version['data']! as Map)['name'] == 'Laptop')
            version['item_id']! as String,
      ];
      expect(app.server.applied.last['type'], 'unassign');
      expect(payloadOf(app), {
        'transactionId': id,
        'assignment': ToSavings([Split(SavingsTarget.goal(laptop), euros(100))])
            .toJson(),
      });
      expect(find.text('Set aside by rule'), findsNothing);
      expect(find.text(now), findsOneWidget);

      await app.tap(find.text('Open'));
      await app.waitFor(find.byType(TransactionScreen));
      await app.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await app.tap(find.text('Hide'));
      await tester.pumpAndSettle();
      expect(find.text(now), findsNothing);
    });
  }

  testApp('a lost answer still says where the money is', (tester, app) async {
    await openFeed(app);
    await app.waitFor(find.text('Set aside by rule'));
    app.server.losesAnswerTo = 'POST /v1/commands';
    await app.tap(find.text('Cancel assignment'));

    await app.waitFor(find.text('100.00 is not set aside any more'));
  });

  testApp('what is spent already stays set aside, and it says why', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await app.waitFor(find.text('Set aside by rule'));
    app.server.commandRefusal = ('savingsUsed', const {});
    await app.tap(find.text('Cancel assignment'));

    await app.waitFor(find.text('These savings cannot be changed any more'));
    expect(find.text('Set aside by rule'), findsOneWidget);
    expect(find.textContaining('is not set aside any more'), findsNothing);
  });

  testApp('without a connection it cannot be taken back', (tester, app) async {
    await openFeed(app);
    await app.waitFor(find.text('Set aside by rule'));
    await app.goOffline();
    await app.waitFor(
      find.text('Savings can be changed only with a connection.'),
    );

    final button = find.ancestor(
      of: find.text('Cancel assignment'),
      matching: find.byType(TextButton),
    );
    expect(tester.widget<TextButton>(button).enabled, isFalse);
  });

  testApp('after the period it is taken back on its own screen', (
    tester,
    app,
  ) async {
    await openFeed(app, isOpen: false);
    await app.waitFor(find.text('Card'));
    await app.settle();
    expect(find.text('Set aside by rule'), findsNothing);
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('-100.00'));
    await app.tap(find.text('-100.00'));
    await app.waitFor(find.byType(TransactionScreen));

    await app.tap(find.text('Cancel assignment'));
    await app.waitFor(find.text('It counts as an everyday expense now.'));
    expect(find.text('Set aside by rule'), findsNothing);
  });

  for (final (locale, brightness) in [
    (const Locale('en'), Brightness.light),
    (const Locale('ru'), Brightness.dark),
  ]) {
    testApp('it fits a small phone with large letters: $locale', (
      tester,
      app,
    ) async {
      await loadNunito(tester);
      await openFeed(
        app,
        locale: locale,
        size: const Size(320, 480),
        textScale: 2,
        brightness: brightness,
      );
      final undo = find.text(
        locale.languageCode == 'ru'
            ? 'Отменить назначение'
            : 'Cancel assignment',
      );
      await app.waitFor(undo);
      await app.tap(undo);
      await app.waitFor(
        find.textContaining(
          locale.languageCode == 'ru'
              ? 'больше не отложено'
              : 'is not set aside any more',
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(brokenWords(tester), isEmpty);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    });
  }
}
