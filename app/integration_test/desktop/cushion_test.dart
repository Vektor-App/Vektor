import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import '../../test/ui/assign/assign_support.dart' show became, statusBecame;
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('S-12 a withdrawal from the cushion says what it changes', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    final CommandResult(:result) = await other.command(
      CreateAccount(
        id(),
        name: 'Pillow',
        type: AccountType.savings,
        currencyRole: CurrencyRole.primary,
        balance: Money(90000, eur),
      ),
    );
    final savings = (result! as Map)['accountId'] as String;
    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '${todayOfUser()}'}),
    );

    Future<SavingsView> cushion() async => (await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    )).feed!.savings.single;
    Future<void> tap(Finder finder) async {
      await tester.pumpAndSettle();
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final card = (await other.sync(0, todayOfUser(), Duration.zero)).changes
        .firstWhere(
          (change) => change.entity == 'accounts' && change.id != savings,
        )
        .id;
    // Not today: the payout of today is there already.
    final day = todayOfUser().day == 15 ? 16 : 15;

    // Without an income nobody knows when the cushion is full again.
    for (final data in [
      IncomeSchedule(day: day, accountId: card),
      ExpectedIncome(
        usual: IncomeAmount(Money(200000, eur)),
        cautious: IncomeAmount(Money(200000, eur)),
      ),
      Cushion(
        accountId: savings,
        size: Money(90000, eur),
        contribution: Money(10000, eur),
      ),
    ]) {
      await other.command(
        AddPlanItem(
          id(),
          data: data,
          effectiveFrom: todayOfUser(),
          opening: data is Cushion ? Money(90000, eur) : null,
        ),
      );
    }
    expect((await cushion()).status, SavingsStatus.full);

    await openApp(tester, login);
    await waitFor(tester, find.text('Savings'));
    await tap(find.text('Savings'));
    await waitFor(tester, find.text('Emergency cushion'));
    await tap(find.text('Emergency cushion'));
    await waitFor(tester, find.text('Take money out'));
    await tap(find.text('Take money out'));
    await waitFor(tester, find.text('With Pillow, where the savings are'));
    await tap(find.text('With Pillow, where the savings are'));
    await waitFor(tester, field('Amount'));
    await tester.enterText(field('Amount'), '500');
    // The button is there only with the savings of the account.
    await waitFor(tester, find.text('Continue'));
    await tap(find.text('Continue'));
    await waitFor(tester, find.text('Withdraw 500.00'));
    expect(became('900.00', '400.00'), findsOneWidget);
    expect(statusBecame('full', 'recovering'), findsOneWidget);
    await tester.enterText(field('Reason'), 'Gearbox failed');
    await tester.pumpAndSettle();
    await tap(find.text('Withdraw 500.00'));

    // The reason alone is in the field of the form as well.
    await waitFor(tester, find.textContaining('Full again: '));
    expect(find.textContaining('Gearbox failed'), findsOneWidget);
    expect(became('900.00', '400.00'), findsOneWidget);
    await waitFor(tester, find.text('recovering'));
    final SavingsView(:accumulated, :status) = await cushion();
    expect(accumulated.minor, 40000);
    expect(status, SavingsStatus.recovering);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
