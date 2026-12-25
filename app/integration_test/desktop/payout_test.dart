import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  final eur = currencies['EUR']!;
  CommandId id() => CommandId.random(SecureRandomSource());

  Future<FeedView> feedOf(ApiClient other) async =>
      (await other.sync(0, todayOfUser(), Duration.zero)).feed!;

  /// Today is the payday of a period that began 20 days ago. 1,500 came today,
  /// 1,000 are planned, and the gym of 40 five days ago has no mark.
  Future<(ApiClient, String login)> seedPayday(http.Client client) async {
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final today = todayOfUser();
    LocalDate daysAgo(int days) {
      final day = DateTime.utc(today.year, today.month, today.day - days);

      return LocalDate(day.year, day.month, day.day);
    }

    await client.post(
      Uri.parse('$seedAddress/payouts'),
      body: jsonEncode({'login': login, 'date': '${daysAgo(20)}'}),
    );
    final FeedView(:current) = await feedOf(other);
    final card = current.balances.single.accountId;

    for (final (data, from) in [
      (IncomeSchedule(day: today.day, accountId: card), today),
      (
        ExpectedIncome(
          usual: IncomeAmount(Money(150000, eur)),
          cautious: IncomeAmount(Money(150000, eur)),
        ),
        today,
      ),
      (
        MandatoryPayment(
          name: 'Gym',
          amount: Money(4000, eur),
          frequency: EveryPeriod(daysAgo(5).day),
          accountId: card,
        ),
        daysAgo(20),
      ),
      (EverydaySpending(Money(96000, eur)), today),
    ]) {
      await other.command(AddPlanItem(id(), data: data, effectiveFrom: from));
    }
    await other.command(
      RecordTransaction(
        id(),
        accountId: card,
        amount: Money(150000, eur),
        occurredAt: DateTime.now().toUtc(),
        intent: EntryIntent.review,
      ),
    );

    return (other, login);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // A field with the focus scrolls into view.
    await tester.pumpAndSettle();
    // In a low window it is under the edge.
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openShare(WidgetTester tester) async {
    await waitFor(tester, find.text('Is this the payout?'));
    await tap(tester, find.text('Confirm the payout'));
    await waitFor(tester, find.text('Received'));
    expect(
      tester.widget<TextField>(field('Received')).controller!.text,
      '1500.00',
    );
    await tap(tester, find.text('Continue'));
    await waitFor(tester, find.text('Gym'));
    await tap(tester, find.text('Skipped'));
    await tap(tester, find.text('Continue'));
    await waitFor(tester, find.text('Share out the payout'));
  }

  testWidgets('S-10 a payout closes the period with its marks and opens the '
      'next one', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final (other, login) = await seedPayday(client);
    await openApp(tester, login);
    await openShare(tester);
    expect(find.text('500.00 not allocated'), findsOneWidget);
    await tap(tester, find.text('Confirm the payout'));
    await waitFor(tester, find.text('The payout is confirmed'));

    final FeedView(:current, :suggestions) = await feedOf(other);
    expect(current.start, todayOfUser());
    expect(current.allocation!.payout.minor, 150000);
    expect(current.allocation!.free.minor, 50000);
    expect(suggestions.whereType<PayoutToConfirm>(), isEmpty);
    while (find.text('Confirm the payout').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final SyncBatch(:changes) = await other.sync(
      0,
      todayOfUser(),
      Duration.zero,
    );
    expect(
      [
        for (final Change(:entity, :row) in changes)
          if (entity == 'item_marks') row!['mark'],
      ],
      ['skipped'],
    );
    await tap(tester, find.text('Closed periods'));
    await waitFor(tester, find.text('0.01'));
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));

  testWidgets('S-10a a dialog that is left sends nothing', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final (other, login) = await seedPayday(client);
    await openApp(tester, login);
    await waitFor(tester, find.text('Is this the payout?'));
    // The sign-in of a device is a change too.
    final before = await feedOf(other);
    await openShare(tester);

    for (final title in ['Gym', 'Received', 'Your answers will not be saved']) {
      await tap(tester, find.byTooltip('Back').last);
      await waitFor(tester, find.text(title));
    }
    await tap(tester, find.text('Leave'));
    await waitFor(tester, find.text('Is this the payout?'));

    final after = await feedOf(other);
    expect(after.rev, before.rev);
    expect(after.current.start, before.current.start);
    expect(find.text('Confirm the payout'), findsOneWidget);
    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
