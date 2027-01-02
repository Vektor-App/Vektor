import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;

  setUp(() => storage = TestStorage());
  tearDown(() => storage.delete());

  testWidgets('S-20 a scenario is shown over the forecast and applied', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());

    Future<SyncBatch> sync() => other.sync(0, todayOfUser(), Duration.zero);
    Future<List<Map<String, Object?>>> rows(String entity) async => [
      for (final change in (await sync()).changes)
        if (change.entity == entity) ?change.row,
    ];
    // With usual and with cautious income, in cents.
    (int, int) free(Corridor corridor) =>
        (corridor.usual.minor, corridor.cautious.minor);
    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final card = (await rows('accounts')).single['id']! as String;
    for (final data in [
      IncomeSchedule(day: 15, accountId: card),
      ExpectedIncome(
        usual: IncomeAmount(Money(280000, eur)),
        cautious: IncomeAmount(Money(240000, eur)),
      ),
      EverydaySpending(Money(90000, eur)),
    ]) {
      await other.command(
        AddPlanItem(id(), data: data, effectiveFrom: todayOfUser()),
      );
    }
    await other.command(
      UpdateSettings(id(), modules: const {Module.scenarios}),
    );
    final before = (await sync()).feed!;
    expect(before.payouts, hasLength(12));
    expect(before.layers, isEmpty);

    await openApp(tester, login);
    await waitFor(tester, find.byType(PayoutRoad));
    expect(find.text('with the scenario'), findsNothing);
    await tap(find.text('More'));
    await tap(find.text('Scenarios'));
    await tap(find.text('Try this example'));
    await tap(find.text('Save and show in the feed'));

    // The second layer, over what has not changed.
    await waitFor(tester, find.text('with the scenario').first);
    expect(find.text('Working less'), findsOneWidget);
    final FeedView(:canSpend, :payouts, :layers) = (await sync()).feed!;
    expect(canSpend.untilPayout, before.canSpend.untilPayout);
    expect(
      [for (final payout in payouts) free(payout.freeBalance)],
      [for (final payout in before.payouts) free(payout.freeBalance)],
    );
    // A quarter of the income less with every payout.
    expect(
      [for (final payout in layers.single.payouts) free(payout.freeBalance)],
      [
        for (final (i, PayoutView(freeBalance: Corridor(:usual, :cautious)))
            in payouts.indexed)
          (usual.minor - 70000 * (i + 1), cautious.minor - 60000 * (i + 1)),
      ],
    );
    final versions = (await rows('plan_versions')).length;

    await tap(find.text('More'));
    await tap(find.text('Scenarios'));
    await tap(find.text('Open'));
    await tap(find.text('Apply scenario'));
    await waitFor(tester, find.text('Apply scenario?'));
    await tester.enterText(field('Reason'), 'Fewer hours');
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Apply scenario'));

    // It is off and still in the list.
    await waitFor(
      tester,
      find.byWidgetPredicate((widget) => widget is Switch && !widget.value),
    );
    expect(find.text('Working less'), findsOneWidget);
    final after = await rows('plan_versions');
    expect(after, hasLength(versions + 1));
    expect(
      after.singleWhere((row) => row['reason'] == 'Fewer hours'),
      containsPair(
        'data',
        ExpectedIncome(
          usual: IncomeAmount(Money(210000, eur)),
          cautious: IncomeAmount(Money(180000, eur)),
        ).toJson(),
      ),
    );
    expect((await rows('scenarios')).single['enabled'], isFalse);
    expect((await sync()).feed!.layers, isEmpty);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
