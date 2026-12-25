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

  testWidgets('S-7k a gift goes from the review to a pot, the contribution '
      'stays', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    Future<SyncBatch> sync() => other.sync(0, todayOfUser(), Duration.zero);
    Future<SavingsView> laptop() async => (await sync()).feed!.savings.single;
    await other.command(
      CreateAccount(
        id(),
        name: 'Pillow',
        type: AccountType.savings,
        currencyRole: CurrencyRole.primary,
        balance: Money(0, eur),
      ),
    );
    final pillow =
        (await sync()).changes
                .singleWhere(
                  (change) =>
                      change.entity == 'accounts' &&
                      change.row!['name'] == 'Pillow',
                )
                .row!['id']!
            as String;
    await other.command(
      AddPlanItem(
        id(),
        data: Goal(
          name: 'Laptop',
          accountId: pillow,
          target: Money(200000, eur),
          kind: GoalKind.asap,
          contribution: Money(30000, eur),
        ),
        effectiveFrom: todayOfUser(),
      ),
    );
    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '${todayOfUser()}'}),
    );
    await other.command(
      RecordTransaction(
        id(),
        accountId: pillow,
        amount: Money(50000, eur),
        occurredAt: DateTime.now().toUtc(),
        intent: EntryIntent.review,
      ),
    );
    expect((await laptop()).left.minor, 30000);

    Future<void> tap(String text) async {
      await waitFor(tester, find.text(text));
      await tester.ensureVisible(find.text(text));
      await tester.pumpAndSettle();
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await openApp(tester, login);
    await tap('1 thing to review');
    await tap('To a savings pot or the cushion');
    await tap('Money from outside');
    await tap('Save');
    await waitFor(tester, find.text('+500.00: set aside, Laptop'));
    expect(find.text('Money from outside'), findsOneWidget);
    await waitFor(tester, find.text('Nothing to review'));

    final SavingsView(:accumulated, :deposited, :left) = await laptop();
    expect(accumulated.minor, 50000);
    expect(deposited.minor, 0);
    expect(left.minor, 30000);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
