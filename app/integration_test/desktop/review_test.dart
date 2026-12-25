import 'dart:convert';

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

  testWidgets('S-15 a large expense is reviewed once, the line is used', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    Future<SyncBatch> sync() => other.sync(0, todayOfUser(), Duration.zero);
    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '${todayOfUser()}'}),
    );
    await other.command(
      AddPlanItem(
        id(),
        data: PeopleLine(Money(30000, eur)),
        effectiveFrom: todayOfUser(),
      ),
    );

    await openApp(tester, login);
    await waitFor(tester, find.text('You can spend'));

    // It is entered on another device.
    final accountId = (await sync()).feed!.current.balances.single.accountId;
    await other.command(
      RecordTransaction(
        id(),
        accountId: accountId,
        amount: Money(-24000, eur),
        occurredAt: DateTime.now().toUtc(),
        intent: EntryIntent.review,
      ),
    );
    await waitFor(tester, find.text('1 thing to review'));
    expect((await sync()).feed!.current.reserve!.lineLeft.minor, 30000);

    await tester.ensureVisible(find.text('1 thing to review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 thing to review'));
    await waitFor(tester, find.text('People / unexpected'));
    await tester.ensureVisible(find.text('People / unexpected'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('People / unexpected'));
    await waitFor(tester, find.text('-240.00: for people / unexpected'));
    await waitFor(tester, find.text('Nothing to review'));

    // On the other device it does not wait any more, and it is said once.
    final batch = await sync();
    final item = batch.changes
        .singleWhere((change) => change.entity == 'review_items')
        .row!;
    expect(item['status'], 'reviewed');
    expect(batch.feed!.current.reserve!.lineLeft.minor, 6000);
    await expectLater(
      other.command(
        Assign(
          id(),
          transactionId: item['transaction_id']! as String,
          assignment: const LargeOther(),
          expectStatus: ExpectedStatus.waiting,
        ),
      ),
      throwsA(
        isA<DomainError>().having(
          (error) => error.code,
          'code',
          DomainErrorCode.alreadyReviewed,
        ),
      ),
    );
    expect((await sync()).feed!.current.reserve!.lineLeft.minor, 6000);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
