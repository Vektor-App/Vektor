import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/warning_block.dart';

import '../../support/app_harness.dart';
import '../../support/broken_words.dart';
import '../entry/entry_support.dart';

void main() {
  /// Saves [amount]; the server refuses it with [code].
  Future<void> refuse(
    WidgetTester tester,
    AppHarness app,
    String amount, {
    String code = 'notFound',
    String reason = 'the account',
    Future<void> Function(AppHarness app) open = openEntry,
  }) async {
    app.server.commandRefusal = (code, const {});
    await open(app);
    await type(tester, amount);
    await app.tap(find.text('Save'));
    await app.waitFor(find.textContaining('Not sent: $reason'));
    await tester.pumpAndSettle();
    app.server.commandRefusal = null;
  }

  testApp('AC-143: a refused record is shown until it is discarded', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');

    const reason = 'Not sent: the account was deleted or archived';
    const record = '-30.00, today 13:00, Card';
    expect(find.text(reason), findsOneWidget);
    expect(find.text(record), findsOneWidget);
    expect(find.text('1,200.00 until payout'), findsOneWidget);

    // Another record is sent, and the refused one stays.
    await openEntry(app);
    await type(tester, '20');
    await app.tap(find.text('Save'));
    await app.waitFor(find.text('1,180.00 until payout'));
    expect(find.text(reason), findsOneWidget);
    expect(app.server.applied, hasLength(1));

    // The account is gone here too.
    app.server.accounts.values.first['status'] = 'archived';
    app.server.change();
    await app.waitFor(find.text('-30.00, today 13:00'));

    await app.tap(find.text('Discard'));
    await app.waitUntil(() => find.text(reason).evaluate().isEmpty);
    expect(await tester.runAsync(app.session.db.countUnsent), 0);
  });

  testApp('AC-143: each refused record has its reason', (tester, app) async {
    await openFeed(app);
    await refuse(tester, app, '1', code: 'futureDate', reason: 'its time');
    await refuse(
      tester,
      app,
      '965.8',
      code: 'invalidPayload',
      reason: 'the server',
      open: openBalance,
    );

    expect(find.text('Not sent: its time has not come yet'), findsOneWidget);
    expect(
      find.text('Not sent: the server has not accepted it'),
      findsOneWidget,
    );
    expect(find.text('Balance 965.80, today 13:00, Card'), findsOneWidget);
    expect(find.byType(WarningBlock), findsNWidgets(2));
  });

  testApp('AC-143: a refused record is shown without numbers and accounts', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');
    app.server
      ..hasFeed = false
      ..change();
    await app.waitFor(find.text('The numbers cannot be calculated'));
    expect(find.textContaining('Not sent: '), findsOneWidget);

    for (final row in app.server.accounts.values) {
      row['status'] = 'archived';
    }
    app.server.change();
    await app.waitFor(find.text('Add an account'));
    expect(find.textContaining('Not sent: '), findsOneWidget);
  });

  testApp('a refused record in Russian, on a small phone, in a large font', (
    tester,
    app,
  ) async {
    await openFeed(app);
    await refuse(tester, app, '30');
    final semantics = tester.ensureSemantics();
    await loadNunito(tester);
    await app.show(
      locale: const Locale('ru'),
      size: const Size(320, 2400),
      textScale: 2,
      brightness: Brightness.dark,
    );
    await app.waitFor(find.text('Не отправлено: счёт удалён или в архиве'));

    expect(find.text('-30,00, сегодня 13:00, Card'), findsOneWidget);
    expect(find.bySemanticsLabel('Отбросить запись -30,00'), findsOneWidget);
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    semantics.dispose();
  });
}
