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
  late String login;

  setUp(() {
    storage = TestStorage();
    login = 'alex-${SecureRandomSource().uuid()}';
  });
  tearDown(() => storage.delete());

  testWidgets('S-16 an expense is saved in 3 taps, the feed is updated', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final other = await seed(client, login);

    await openApp(tester, login);
    // In "can spend" and at the account.
    await waitFor(tester, find.text('1,000.00'));
    var taps = 0;
    Future<void> tap(Finder finder) async {
      // In a low window the button is under the edge.
      await tester.ensureVisible(finder);
      await tester.pump();
      taps++;
      await tester.tap(finder);
      await tester.pump();
    }

    await tap(find.byTooltip('Add an expense or income'));
    await waitFor(tester, find.text('Amount'));
    // The field has the focus already, so this is not a tap.
    await tester.enterText(find.byType(TextField), '30');
    await tester.pump();
    await tap(find.text('Save'));
    await waitFor(tester, find.text('970.00'));

    expect(taps, lessThanOrEqualTo(3));
    expect(find.text('970.00'), findsNWidgets(2));
    // Until the server has it.
    while (find.textContaining('Provisional').evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('970.00'), findsNWidgets(2));
    final batch = await other.sync(0, LocalDate(2026, 12, 24), Duration.zero);
    expect(batch.feed!.canSpend.untilPayout.minor, 97000);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
