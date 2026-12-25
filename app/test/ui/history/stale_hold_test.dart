import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/refusal_block.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart';

void main() {
  /// The history of the card with a hold of 40.00 made on [day].
  Future<String> openHold(
    AppHarness app, {
    String day = '2026-12-09',
    Map<String, Object?> columns = const {},
  }) async {
    final (:card, cash: _, savings: _) = await openFeed(app);
    final id = app.server.addTransaction(
      card,
      -4000,
      at: '${day}T10:00:00.000Z',
      on: day,
      columns: {
        'source': 'notification',
        'status': 'hold',
        'merchant': 'Hotel deposit',
        ...columns,
      },
    );
    app.server.change();
    await app.tap(find.text('Card'));
    await app.waitFor(find.text('Hotel deposit'));
    await app.settle();

    return id;
  }

  final old = find.text('not posted for a long time');

  for (final (decision, button, done) in [
    ('cancelled', 'Cancelled by the bank', '-40.00: cancelled by the bank'),
    ('keep', 'Keep', '-40.00: the hold stays'),
  ]) {
    testApp('a hold of 15 days is answered: $decision', (tester, app) async {
      final id = await openHold(app);
      expect(old, findsOneWidget);
      expect(find.text('hold since Dec 9'), findsOneWidget);

      await app.tap(find.text(button));
      await app.waitFor(find.text(done));
      await app.waitUntil(() => old.evaluate().isEmpty);

      expect(app.server.applied.last['type'], 'resolveHold');
      expect(app.server.applied.last['payload'], {
        'transactionId': id,
        'decision': decision,
      });
    });
  }

  for (final (name, day, columns) in [
    ('of 14 days', '2026-12-10', <String, Object?>{}),
    (
      'that was kept',
      '2026-12-01',
      <String, Object?>{'hold_kept_at': '2026-12-20T10:00:00.000Z'},
    ),
    ('that is posted', '2026-12-01', <String, Object?>{'status': 'posted'}),
  ]) {
    testApp('a hold $name is not asked about', (tester, app) async {
      await openHold(app, day: day, columns: columns);

      expect(old, findsNothing);
    });
  }

  testApp('without a connection it cannot be answered', (tester, app) async {
    await openHold(app);

    await app.goOffline();
    await app.waitFor(find.text('Server connection needed'));

    expect(old, findsOneWidget);
    expect(
      tester
          .widgetList<TextButton>(
            find.ancestor(
              of: find.text('Keep'),
              matching: find.byType(TextButton),
            ),
          )
          .single
          .enabled,
      isFalse,
    );
  });

  for (final (code, text) in [
    ('payoutLinked', 'Something else is counted from it'),
    ('invalidPayload', 'Something else is counted from it'),
    ('savingsUsed', 'Something else is counted from it'),
    ('closedPeriodsNotRewritten', 'It has paid for something in a closed'),
  ]) {
    testApp('a refusal is explained: $code', (tester, app) async {
      await openHold(app);
      app.server.commandRefusal = (code, const {});

      await app.tap(find.text('Cancelled by the bank'));
      await app.waitFor(find.textContaining(text));

      expect(old, findsOneWidget);
    });
  }

  testApp('answered on another device it is no error', (tester, app) async {
    final id = await openHold(app);
    app.server.transactions[id]!['status'] = 'posted';

    await app.tap(find.text('Keep'));
    await app.settle();
    expect(find.byType(RefusalBlock), findsNothing);
    app.server.change();
    await app.waitUntil(() => old.evaluate().isEmpty);

    expect(find.text('The server has refused the request'), findsNothing);
    // It is not what was answered here.
    expect(find.text('-40.00: the hold stays'), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testApp('it can be read and touched: ${brightness.name}', (
      tester,
      app,
    ) async {
      final semantics = tester.ensureSemantics();
      final card = app.server.addAccount('Карта', minor: 100000);
      final hold = app.server.addTransaction(
        card,
        -4000,
        at: '2026-12-01T10:00:00.000Z',
        on: '2026-12-01',
        columns: {
          'source': 'notification',
          'status': 'hold',
          'merchant': 'Hotel deposit',
        },
      );
      final later = app.server.addTransaction(card, -4000);
      app.server
        ..addDuplicate(later, hold)
        ..editFeed = regular;
      await loadNunito(tester);
      await app.show(
        locale: const Locale('ru'),
        size: const Size(320, 2400),
        textScale: 2,
        brightness: brightness,
      );
      await app.signIn();
      await app.tap(find.text('Карта'));
      await app.waitFor(find.text('Банк отменил'));
      await app.waitFor(find.text('Похожи на повтор: 1'));
      await app.settle();

      expect(brokenWords(tester), isEmpty);
      for (final guideline in [
        textContrastGuideline,
        labeledTapTargetGuideline,
        iOSTapTargetGuideline,
      ]) {
        await expectLater(tester, meetsGuideline(guideline));
      }
      semantics.dispose();
    });
  }
}
