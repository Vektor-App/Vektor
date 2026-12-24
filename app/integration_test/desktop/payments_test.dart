import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/feed/can_spend_block.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'support.dart' show todayOfUser;

const _server = String.fromEnvironment('VEKTOR_SERVER_URL');
const _seed = String.fromEnvironment('VEKTOR_SEED_URL');
const _password = '10 letters';
final eur = currencies['EUR']!;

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

  /// A user whose setup is done, with 1,000 on the card. Without a payout
  /// schedule the payments of the month ahead count.
  Future<(ApiClient, String card)> seed(http.Client client) async {
    final reply = await client.post(
      Uri.parse('$_seed/users'),
      body: jsonEncode({'login': login}),
    );
    final {'temporaryPassword': String temporary} =
        jsonDecode(reply.body) as Map;
    final other = await signIn(client, temporary);
    await other.changePassword(temporary, _password);
    CommandId id() => CommandId.random(SecureRandomSource());

    await other.command(
      UpdateSettings(
        id(),
        language: Language.en,
        primaryCurrency: eur,
        timeZone: 'Europe/Berlin',
        thresholds: Thresholds(primary: Money(20000, eur)),
        setupStep: SetupStep.done,
      ),
    );
    final CommandResult(:result) = await other.command(
      CreateAccount(
        id(),
        name: 'Card',
        type: AccountType.everyday,
        currencyRole: CurrencyRole.primary,
        balance: Money(100000, eur),
      ),
    );
    final card = (result! as Map)['accountId'] as String;

    return (other, card);
  }

  Future<void> start(WidgetTester tester) async {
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
  }

  Future<void> close(WidgetTester tester) async {
    final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
    final SignedIn(:session) = auth.state as SignedIn;
    await tester.pumpWidget(const SizedBox());
    await session.engine.stop();
    await session.db.close();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // In a low window it is under the edge.
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder canSpend(String amount) => find.descendant(
    of: find.byType(CanSpendBlock),
    matching: find.text(amount),
  );

  testWidgets(
    'S-5 a payment is subtracted until it is paid, also with a transaction',
    (tester) async {
      final client = http.Client();
      addTearDown(client.close);
      final (other, card) = await seed(client);

      await start(tester);
      await waitFor(tester, canSpend('1,000.00'));
      await tap(tester, find.text('Plan'));
      await waitFor(tester, find.text('Add a payment'));
      await tap(tester, find.text('Add a payment'));
      await waitFor(tester, find.text('New payment'));
      await tester.enterText(field('Amount'), '300');
      await tester.enterText(field('Name'), 'Rent');
      await tester.pump();
      await tap(tester, find.text('Choose'));
      final LocalDate(:day) = todayOfUser();
      await tester.enterText(field('Search'), '$day');
      await tester.pump();
      await tap(
        tester,
        find.textContaining(RegExp('^the $day(st|nd|rd|th)\$')),
      );
      await tap(tester, find.text('Add the payment'));

      // In the plan and among those of the month.
      await waitFor(tester, find.textContaining('Not paid yet'));
      expect(find.text('Rent'), findsNWidgets(2));
      await tap(tester, find.text('Feed'));
      await waitFor(tester, canSpend('700.00'));

      await tap(tester, find.text('Plan'));
      await waitFor(tester, find.textContaining('Not paid yet'));
      await tap(tester, find.text('Rent').first);
      await waitFor(tester, find.text('Mark as paid'));
      await tap(tester, find.text('Mark as paid'));
      await waitFor(tester, find.textContaining(' · Paid'));
      await tap(tester, find.text('Feed'));
      await waitFor(tester, canSpend('1,000.00'));

      await tap(tester, find.text('Plan'));
      await waitFor(tester, find.textContaining(' · Paid'));
      await tap(tester, find.text('Rent').first);
      await waitFor(tester, find.text('Mark as not paid'));
      await tap(tester, find.text('Mark as not paid'));
      await waitFor(tester, find.textContaining('Not paid yet'));
      await tap(tester, find.text('Feed'));
      await waitFor(tester, canSpend('700.00'));

      // Another device records the expense: it is confirmed with one tap.
      await other.command(
        RecordTransaction(
          CommandId.random(SecureRandomSource()),
          accountId: card,
          amount: Money(-29000, eur),
          occurredAt: DateTime.now().toUtc(),
          intent: EntryIntent.everyday,
        ),
      );
      await waitFor(tester, find.text('Is this the Rent payment?'));
      expect(canSpend('410.00'), findsOneWidget);
      expect(find.text('-290.00'), findsOneWidget);
      await tap(tester, find.text('Yes, paid'));
      await waitFor(tester, canSpend('710.00'));
      expect(find.text('Is this the Rent payment?'), findsNothing);

      await close(tester);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
