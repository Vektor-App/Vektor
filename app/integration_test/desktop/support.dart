import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

const serverAddress = String.fromEnvironment('VEKTOR_SERVER_URL');
const seedAddress = String.fromEnvironment('VEKTOR_SEED_URL');

/// Of every user made by [seed].
const seededPassword = '10 letters';

/// In Berlin, like every user of these tests: at night the machine can still
/// have another day.
LocalDate todayOfUser() {
  loadTimeZones();

  return dayOf(inTimeZone(DateTime.now(), 'Europe/Berlin'));
}

/// Pumps until [finder] finds something. After a minute it fails with what is on
/// the screen.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final waited = Stopwatch()..start();

  while (finder.evaluate().isEmpty) {
    if (waited.elapsed > const Duration(minutes: 1)) {
      final shown = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.data ?? text.textSpan?.toPlainText());
      fail('Waited too long: $finder\nOn the screen: ${shown.join(' | ')}');
    }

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
Future<ApiClient> signIn(
  http.Client client,
  String login,
  String password,
) async {
  final server = Uri.parse(serverAddress);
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
Future<ApiClient> seed(http.Client client, String login) async {
  final reply = await client.post(
    Uri.parse('$seedAddress/users'),
    body: jsonEncode({'login': login}),
  );
  final {'temporaryPassword': String temporary} = jsonDecode(reply.body) as Map;
  final other = await signIn(client, login, temporary);
  await other.changePassword(temporary, seededPassword);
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

/// Starts the app in English and signs in to the server at [address].
Future<void> openApp(
  WidgetTester tester,
  String login, {
  String address = serverAddress,
}) async {
  tester.platformDispatcher.localesTestValue = const [Locale('en')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  await app.main();
  await tester.pump();
  await waitFor(tester, find.text('Server address'));
  await tester.enterText(field('Server address'), address);
  await tester.enterText(field('Login'), login);
  await tester.enterText(field('Password'), seededPassword);
  await tester.pump();
  await tester.tap(find.byType(FilledButton));
  await tester.pump();
}

/// As if the app was closed by the system.
Future<void> closeApp(WidgetTester tester) async {
  final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
  await tester.pumpWidget(const SizedBox());

  if (auth.state case SignedIn(:final session)) {
    await session.engine.stop();
    await session.db.close();
  }
}
