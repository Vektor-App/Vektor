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

  testWidgets('S-7 a contribution lowers "can spend" until its transfer', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    await other.command(
      CreateAccount(
        id(),
        name: 'Pillow',
        type: AccountType.savings,
        currencyRole: CurrencyRole.primary,
        balance: Money(0, eur),
      ),
    );
    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '${todayOfUser()}'}),
    );

    Future<FeedView> feed() async =>
        (await other.sync(0, todayOfUser(), Duration.zero)).feed!;
    Future<void> tap(Finder finder) async {
      // A field with the focus scrolls into view.
      await tester.pumpAndSettle();
      // In a low window it is under the edge.
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openApp(tester, login);
    await waitFor(tester, find.text('You can spend'));
    expect((await feed()).canSpend.untilPayout.minor, 100000);

    await tap(find.text('Savings'));
    await waitFor(tester, find.text('Add a savings pot'));
    await tap(find.text('Add a savings pot'));
    await waitFor(tester, find.text('New savings pot'));
    await tester.enterText(field('How much you need'), '900');
    await tester.enterText(field('Name'), 'Laptop');
    await tap(find.text('As early as possible'));
    await tester.enterText(field('With each payout'), '300');
    await tester.pumpAndSettle();
    await tap(find.text('Add the savings pot'));
    await waitFor(tester, find.text('Laptop'));

    await tap(find.text('Feed'));
    await waitFor(tester, find.text('Laptop: not set aside yet'));
    expect((await feed()).canSpend.untilPayout.minor, 70000);

    await tap(find.text('Laptop: not set aside yet'));
    await waitFor(tester, find.text('Continue'));
    expect(
      tester.widget<TextField>(field('Amount')).controller!.text,
      '300.00',
    );
    await tap(find.text('Continue'));
    await waitFor(tester, find.text('Where does it go?'));
    await tap(find.text('Save'));

    await waitFor(tester, find.text('The transfer is saved'));
    while (find.text('Laptop: not set aside yet').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // The card has 300 less, and nothing is taken for the pot any more.
    final FeedView(:canSpend, :savings) = await feed();
    expect(canSpend.untilPayout.minor, 70000);
    expect(savings.single.accumulated.minor, 30000);
    expect(savings.single.left.minor, 0);
    await tap(find.text('Savings'));
    await waitFor(tester, find.text('300.00'));

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
