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

  testWidgets('S-26 a corrected purchase, its account goes to the archive and '
      'back', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    final created = await other.command(
      CreateAccount(
        id(),
        name: 'Second card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(15000, eur),
      ),
    );
    await other.command(
      RecordTransaction(
        id(),
        accountId: (created.result! as Map)['accountId']! as String,
        amount: Money(-2000, eur),
        occurredAt: DateTime.now().toUtc(),
        intent: EntryIntent.everyday,
      ),
    );

    Future<FeedView> feed() async =>
        (await other.sync(0, todayOfUser(), Duration.zero)).feed!;
    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await openApp(tester, login);
    await waitFor(tester, find.text('You can spend'));
    expect((await feed()).canSpend.untilPayout.minor, 113000);

    await tap(find.text('More'));
    await tap(find.text('Accounts'));
    await tap(find.text('Second card'));
    await tap(find.text('-20.00'));
    await tap(find.text('Edit'));
    await tester.enterText(field('Amount'), '30');
    await tester.pumpAndSettle();
    await tap(find.text('Save'));
    await waitFor(tester, find.text('History'));
    await tap(find.byTooltip('Back'));
    await waitFor(tester, find.text('-30.00'));
    await tap(find.byTooltip('Back'));
    expect((await feed()).canSpend.untilPayout.minor, 112000);

    await tap(find.byTooltip('Archive Second card'));
    await waitFor(
      tester,
      find.text('The balance 120.00 will no longer be counted'),
    );
    await tap(find.widgetWithText(FilledButton, 'Archive'));
    await waitFor(tester, find.text('1 account'));
    final FeedView(:canSpend, :current) = await feed();
    expect(canSpend.untilPayout.minor, 100000);
    expect(current.balances, hasLength(1));

    await tap(find.text('Archived'));
    await tap(find.text('Second card'));
    await waitFor(tester, find.text('Not part of any calculation'));
    expect(find.text('-30.00'), findsOneWidget);

    await tap(find.text('Restore the account'));
    await waitFor(tester, find.text('Enter a balance'));
    expect((await feed()).canSpend.untilPayout.minor, 112000);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
