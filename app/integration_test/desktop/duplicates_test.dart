import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('a purchase entered by hand and caught by a phone counts once, '
      'taken apart it counts twice', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    Future<int> balance() async => (await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    )).feed!.current.balances.single.available.minor;
    final accountId = (await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    )).feed!.current.balances.single.accountId;
    final now = DateTime.now().toUtc();
    await other.command(
      SaveNotificationSource(
        id(),
        package: 'com.example.bank',
        appLabel: 'Bank',
        accountId: accountId,
        silenceDays: 3,
        warningHidden: false,
      ),
    );
    await other.command(
      RecordTransaction(
        id(),
        accountId: accountId,
        amount: Money(-6400, eur),
        occurredAt: now,
        intent: EntryIntent.everyday,
      ),
    );
    await other.command(
      RecordNotification(
        id(),
        sourceRef: SecureRandomSource().uuid(),
        notificationKey: 'a' * 64,
        package: 'com.example.bank',
        postedAt: now.add(const Duration(seconds: 2)),
        parsed: ParsedNotification(
          amount: Money(-6400, eur),
          merchant: 'Bakery',
        ),
      ),
    );
    expect(await balance(), 93600);

    Future<void> tap(String text) async {
      await waitFor(tester, find.text(text));
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pump();
    }

    await openApp(tester, login);
    await waitFor(tester, find.text('1 transaction looks like a repeat'));
    await tap('Open the review');
    await waitFor(tester, find.text('Bakery'));
    expect(find.text('-64.00'), findsNWidgets(2));

    await tap('Merge');
    await waitFor(tester, find.text('-64.00: one transaction'));
    expect(await balance(), 93600);

    await tap('Take apart');
    await waitFor(tester, find.text('-64.00: two transactions'));
    expect(await balance(), 87200);
    expect(find.text('Merge'), findsNothing);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
