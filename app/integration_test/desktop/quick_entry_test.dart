import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';

const _server = String.fromEnvironment('VEKTOR_SERVER_URL');
const _seed = String.fromEnvironment('VEKTOR_SEED_URL');
const _password = '10 letters';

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

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    while (finder.evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(TextField),
  );

  /// Another device of the user.
  Future<ApiClient> signIn(http.Client client, String password) async {
    final server = Uri.parse(_server);
    final LoginResult(:token) = await ApiClient(server, client).login(
      LoginRequest(
        login: login,
        password: password,
        deviceId: DeviceId.random(SecureRandomSource()),
        deviceName: 'Another device',
      ),
    );

    return ApiClient(server, client, token: token);
  }

  /// A user whose setup is done, with 1,000 on the card.
  Future<ApiClient> seed(http.Client client) async {
    final reply = await client.post(
      Uri.parse('$_seed/users'),
      body: jsonEncode({'login': login}),
    );
    final {'temporaryPassword': String temporary} =
        jsonDecode(reply.body) as Map;
    final other = await signIn(client, temporary);
    await other.changePassword(temporary, _password);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());

    for (final command in [
      UpdateSettings(
        id(),
        language: Language.en,
        primaryCurrency: eur,
        timeZone: 'Europe/Berlin',
        thresholds: Thresholds(primary: Money(20000, eur)),
        setupStep: SetupStep.done,
      ),
      CreateAccount(
        id(),
        name: 'Card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(100000, eur),
      ),
    ]) {
      await other.command(command);
    }

    return other;
  }

  testWidgets('S-16 an expense is saved in 3 taps, the feed is updated', (
    tester,
  ) async {
    final client = http.Client();
    addTearDown(client.close);
    final other = await seed(client);

    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await app.main();
    await tester.pump();
    await waitFor(tester, find.text('Server address'));
    await tester.enterText(field('Server address'), _server);
    await tester.enterText(field('Login'), login);
    await tester.enterText(field('Password'), _password);
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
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

    final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
    final SignedIn(:session) = auth.state as SignedIn;
    await tester.pumpWidget(const SizedBox());
    await session.engine.stop();
    await session.db.close();
  }, timeout: const Timeout(Duration(minutes: 5)));
}
