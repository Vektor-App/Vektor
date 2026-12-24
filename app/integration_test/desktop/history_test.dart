import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/src/ui/accounts/account_list.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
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

  testWidgets('UC-25: an edit and a deletion from the history change the '
      'balance', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final other = await seed(client, login);

    await openApp(tester, login);
    await waitFor(tester, find.text('1,000.00'));
    Future<void> tap(Finder finder) async {
      // In a low window it is under the edge.
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder became(String was, String became) => find.byWidgetPredicate(
      (widget) =>
          widget is BecameText && widget.was == was && widget.became == became,
    );

    Future<void> expectOnServer(int minor) async {
      final batch = await other.sync(0, LocalDate(2026, 12, 24), Duration.zero);
      expect(batch.feed!.current.balances.single.available.minor, minor);
    }

    await tap(find.byTooltip('Add an expense or income'));
    await waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '30');
    await tester.pump();
    await tap(find.text('Save'));
    await waitFor(tester, find.widgetWithText(AccountLink, '970.00'));

    await tap(find.byType(AccountLink));
    await waitFor(tester, find.text('-30.00'));
    await tap(find.text('-30.00'));
    await waitFor(tester, find.text('Edit'));
    await tap(find.text('Edit'));
    await waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '25');
    await tester.pump();
    await tap(find.text('Save'));
    await waitFor(tester, became('-30.00', '-25.00'));
    await expectOnServer(97500);

    await tap(find.text('Delete'));
    await waitFor(tester, find.text('Delete the transaction?'));
    await waitFor(tester, became('975.00', '1,000.00'));
    await tap(find.widgetWithText(FilledButton, 'Delete'));
    await waitFor(tester, find.text('No transactions yet'));
    await waitFor(tester, find.text('1,000.00'));
    await expectOnServer(100000);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
