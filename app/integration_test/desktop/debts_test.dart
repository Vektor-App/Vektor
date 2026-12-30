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

  testWidgets('S-21 a loan and its repayment', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final login = 'alex-${SecureRandomSource().uuid()}';
    final other = await seed(client, login);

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
    await tap(find.text('More'));
    expect(find.text('Debts'), findsNothing);
    await tap(find.text('Settings'));
    await tap(find.text('Debts'));
    await waitFor(
      tester,
      find.byWidgetPredicate((widget) => widget is Switch && widget.value),
    );
    await tap(find.byTooltip('Back'));

    await tap(find.text('Debts'));
    await tap(find.text('Add a counterparty'));
    await tester.enterText(field('Name or nickname'), 'Robin');
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Add'));
    await waitFor(tester, find.text('New record'));
    await tester.enterText(field('Amount'), '200');
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Record'));

    await waitFor(tester, find.text('Owed to you'));
    await waitFor(tester, find.text('200.00'));
    final FeedView(:canSpend, :debts, :current) = await feed();
    // The money has left the account, but it is no expense.
    expect(canSpend.untilPayout.minor, 80000);
    expect(debts.single.balance.minor, 20000);
    expect(current.reviewCount, 0);

    await tap(find.text('Robin'));
    await waitFor(tester, find.text('Owes you'));
    await tap(find.text('Record a repayment'));
    await tester.enterText(field('Gave back to you'), '200');
    await tester.pumpAndSettle();
    await tap(find.widgetWithText(FilledButton, 'Record'));

    await waitFor(tester, find.text('Settled'));
    await waitFor(tester, find.text('0.00'));
    expect(find.textContaining('Closed on '), findsOneWidget);
    expect((await feed()).canSpend.untilPayout.minor, 100000);
    await tap(find.byTooltip('Back'));
    await tap(find.text('Closed'));
    expect(find.text('Robin'), findsOneWidget);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
