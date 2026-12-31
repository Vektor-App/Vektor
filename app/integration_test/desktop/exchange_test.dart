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

  testWidgets('S-22 an exchange into the second currency', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);

    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openApp(tester, login);
    await waitFor(tester, find.text('You can spend'));
    await tap(find.text('More'));
    expect(find.text('Exchange'), findsNothing);

    // The module asks for the currency first.
    await tap(find.text('Settings'));
    await tap(find.text('Second currency'));
    await tap(find.text('Choose'));
    await waitFor(tester, find.text('Search'));
    await tester.enterText(field('Search'), 'czk');
    await tester.pumpAndSettle();
    await tap(find.text('CZK Kč'));
    await tester.enterText(field('Large in the second currency, CZK'), '5000');
    await tester.pumpAndSettle();
    await tap(find.byType(FilledButton));
    await waitFor(tester, find.text('CZK Kč'));
    await tap(find.byTooltip('Back'));

    await tap(find.text('Exchange'));
    await tap(find.text('Add an account'));
    await waitFor(tester, find.text('New account'));
    await tester.enterText(field('Name'), 'Crowns');
    await tester.enterText(field('On it right now, CZK'), '2000');
    await tester.pumpAndSettle();
    await tap(find.byType(FilledButton));

    await waitFor(tester, find.text('I gave'));
    await tester.enterText(field('Amount, EUR'), '400');
    await tester.enterText(field('Amount, CZK'), '9000');
    await tester.pumpAndSettle();
    expect(find.text('22.5'), findsOneWidget);
    await tap(find.byType(FilledButton));
    await waitFor(tester, find.textContaining('last on '));

    await tap(find.text('Feed'));
    await waitFor(tester, find.text('Exchange into the second currency'));
    expect(find.text('400.00\u00A0EUR'), findsOneWidget);
    expect(find.text('11,000.00'), findsOneWidget);

    final SyncBatch(:changes, :feed) = await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    );
    final exchange = changes
        .singleWhere((change) => change.entity == 'exchanges')
        .row!;
    expect((exchange['from_amount'], exchange['to_amount']), (40000, 900000));
    // The euros have left the card, and the crowns are not a part of it.
    expect(feed!.canSpend.untilPayout.minor, 60000);
    expect(
      {
        for (final BalanceView(:available) in feed.current.balances)
          available.currency.code: available.minor,
      },
      {'EUR': 60000, 'CZK': 1100000},
    );

    await tap(find.text('Card'));
    await tap(find.text('Exchange to Crowns'));
    await waitFor(tester, find.text('22.5'));
    expect(find.text('9,000.00'), findsOneWidget);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
