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

  testWidgets('S-9 "can spend" and what it is made of', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    final today = todayOfUser();
    LocalDate inDays(int days) {
      final day = DateTime.utc(today.year, today.month, today.day + days);

      return LocalDate(day.year, day.month, day.day);
    }

    final start = inDays(-3);
    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '$start'}),
    );
    final savings =
        ((await other.command(
                  CreateAccount(
                    id(),
                    name: 'Pillow',
                    type: AccountType.savings,
                    currencyRole: CurrencyRole.primary,
                    balance: Money(0, eur),
                  ),
                )).result!
                as Map)['accountId']!
            as String;
    final card = (await other.sync(
      0,
      today,
      Duration.zero,
    )).feed!.canSpend.terms.single.items.single.id;

    for (final (data, from) in [
      (IncomeSchedule(day: inDays(5).day, accountId: card), today),
      (
        MandatoryPayment(
          name: 'Gym',
          amount: Money(30000, eur),
          frequency: EveryPeriod(inDays(2).day),
          accountId: card,
        ),
        start,
      ),
      (PeopleLine(Money(10000, eur)), start),
      (
        Goal(
          name: 'Laptop',
          accountId: savings,
          kind: GoalKind.asap,
          target: Money(90000, eur),
          contribution: Money(20000, eur),
        ),
        start,
      ),
    ]) {
      await other.command(AddPlanItem(id(), data: data, effectiveFrom: from));
    }

    await openApp(tester, login);
    await waitFor(tester, find.text('400.00 until payout'));
    expect(find.text('80.00'), findsOneWidget);
    await tester.tap(find.text('What it is made of').first);
    await waitFor(tester, find.text('80.00 per day, 5 days left'));
    await waitFor(tester, find.text('Laptop'));

    expect(find.text('400.00'), findsOneWidget);

    for (final (term, amount) in [
      ('Everyday accounts', '1,000.00'),
      ('Contributions not set aside', '-200.00'),
      ('Unpaid payments', '-300.00'),
      ('For people and the unexpected', '-100.00'),
    ]) {
      expect(find.text(term), findsOneWidget);
      expect(find.text(amount), findsWidgets, reason: term);
    }
    expect(find.text('Contingency reserve'), findsNothing);
    expect(find.text('Yearly events'), findsNothing);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
