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

  testWidgets('S-25 the module of debts is turned off and on', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    final today = todayOfUser();
    CommandId id() => CommandId.random(SecureRandomSource());
    Future<SyncBatch> sync([int since = 0]) =>
        other.sync(since, today, Duration.zero);

    await other.command(UpdateSettings(id(), modules: const {Module.debts}));
    final robin =
        ((await other.command(SaveCounterparty(id(), name: 'Robin'))).result!
                as Map)['counterpartyId']!
            as String;
    final card = (await sync()).feed!.current.balances.single.accountId;

    for (final (kind, minor, accountId) in [
      // Before the app, to give back today.
      (DebtKind.borrowed, 15000, null),
      (DebtKind.borrowed, 5000, card),
    ]) {
      await other.command(
        RecordDebt(
          id(),
          counterpartyId: robin,
          kind: kind,
          amount: Money(minor, eur),
          date: today,
          expectedDate: today,
          accountId: accountId,
        ),
      );
    }

    Future<void> tap(Finder finder) async {
      await waitFor(tester, finder);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    // From "More".
    Future<void> turn({required bool isOn}) async {
      await tap(find.text('Settings'));
      await waitFor(tester, find.textContaining('A module that is off hides'));
      await tap(find.text('Debts'));
      await waitFor(
        tester,
        find.byWidgetPredicate(
          (widget) => widget is Switch && widget.value == isOn,
        ),
      );
      await tap(find.byTooltip('Back'));
    }

    await openApp(tester, login);
    // 1,050.00 on the card without the 200.00 of Robin.
    await waitFor(tester, find.text('850.00'));
    await tap(find.text('More'));
    await waitFor(tester, find.text('you owe 200.00'));
    final before = await sync();

    await turn(isOn: false);
    expect(find.text('Debts'), findsNothing);
    final off = await sync(before.rev);
    expect(off.feed!.canSpend.untilPayout.minor, 105000);
    expect(off.feed!.debts, isEmpty);
    expect(off.changes.map((change) => change.entity), ['users']);
    await tap(find.text('Feed'));
    await waitFor(tester, find.text('1,050.00'));

    // What was borrowed is still no income of the user.
    await tap(find.text('Card').first);
    await tap(find.text('+50.00'));
    await waitFor(tester, find.text('debt or loan'));
    await waitFor(tester, find.textContaining('The module “Debts” is off'));
    expect(find.text('Change what it was'), findsNothing);
    await tap(find.byTooltip('Back'));
    await tap(find.byTooltip('Back'));

    await tap(find.text('More'));
    await turn(isOn: true);
    await waitFor(tester, find.text('you owe 200.00'));
    Map<String, Object?> numbersOf(SyncBatch batch) =>
        batch.feed!.toJson()..remove('rev');
    expect(numbersOf(await sync()), numbersOf(before));
    await tap(find.text('Feed'));
    await waitFor(tester, find.text('850.00'));

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
