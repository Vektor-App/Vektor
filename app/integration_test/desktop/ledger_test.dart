import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('S-24 a shared expense is recorded and settled', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final alex = 'alex-${SecureRandomSource().uuid()}';
    final sam = 'sam-${SecureRandomSource().uuid()}';
    final mine = await seed(client, alex);
    final other = await seed(client, sam);
    final eur = currencies['EUR']!;
    final today = todayOfUser();
    CommandId id() => CommandId.random(SecureRandomSource());
    Money euros(int amount) => Money(amount * 100, eur);

    for (final (login, user) in [(alex, mine), (sam, other)]) {
      // Of today: the expense is in the open period.
      await client.post(
        Uri.parse('$seedAddress/payouts'),
        body: jsonEncode({'login': login, 'date': '$today'}),
      );
      await user.command(
        UpdateSettings(
          id(),
          module: (module: Module.sharedExpenses, isOn: true),
        ),
      );
    }

    final pairId =
        ((await mine.command(InvitePartner(id(), login: sam))).result!
                as Map)['pairId']!
            as String;
    await other.command(AnswerInvitation(id(), pairId: pairId, accept: true));

    /// Of both: what they can spend, have spent and owe.
    Future<List<(Money, Money?, Money?)>> feeds() async => [
      for (final user in [mine, other])
        if ((await user.sync(0, today, Duration.zero)).feed case final feed?)
          (
            feed.canSpend.untilPayout,
            feed.current.everydaySpent,
            feed.shared.firstOrNull?.balance,
          ),
    ];
    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openApp(tester, alex);
    await waitFor(tester, find.text('You can spend'));
    await waitFor(tester, find.text('1,000.00'));
    await tap(find.text('More'));
    await tap(find.text('Shared expenses'));
    await tap(find.text(sam));
    await waitFor(tester, find.text('No shared expenses yet'));

    await tap(find.text('Record an expense'));
    await waitFor(tester, field('Amount'));
    await tester.enterText(field('Amount'), '100');
    await tester.enterText(field('What for, if you like'), 'Groceries');
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Record'));
    await waitFor(tester, find.text('$sam owes you'));
    expect(find.text('You paid 100.00'), findsOneWidget);
    expect(find.text('+50.00'), findsOneWidget);
    expect(find.text('50.00'), findsOneWidget);
    expect(await feeds(), [
      (euros(900), euros(50), euros(50)),
      (euros(1000), euros(50), euros(-50)),
    ]);

    // The message covers the button.
    while (find.byType(SnackBar).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    await tap(find.text('Settle up'));
    await waitFor(tester, find.text('$sam gave you'));
    await tap(find.widgetWithText(FilledButton, 'Record the settlement'));
    await waitFor(tester, find.text('Settled'));
    expect(find.text('The balance became 0.00'), findsOneWidget);

    // The money of the other one, whose settlement it is too.
    final rows = (await other.sync(0, today, Duration.zero)).changes;
    final settlement = rows.singleWhere((one) => one.entity == 'settlements');
    final card = rows.singleWhere((one) => one.entity == 'accounts');
    final sent =
        ((await other.command(
                  RecordTransaction(
                    id(),
                    accountId: card.id,
                    amount: euros(-50),
                    occurredAt: DateTime.now().toUtc(),
                    intent: EntryIntent.everyday,
                  ),
                )).result!
                as Map)['transactionId']!
            as String;
    await other.command(
      Assign(id(), transactionId: sent, assignment: Settlement(settlement.id)),
    );
    expect(await feeds(), [
      (euros(950), euros(50), euros(0)),
      (euros(950), euros(50), euros(0)),
    ]);

    await tap(find.byTooltip('Back'));
    await waitFor(tester, find.text('settled'));
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
