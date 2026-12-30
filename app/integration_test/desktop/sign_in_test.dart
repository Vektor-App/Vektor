import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_app/src/ui/setup/setup_screen.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../test/support/test_storage.dart';

const _server = String.fromEnvironment('VEKTOR_SERVER_URL');
const _seed = String.fromEnvironment('VEKTOR_SEED_URL');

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

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pump();
  }

  Finder field(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(TextField),
  );

  String textOf(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  Future<void> start(WidgetTester tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await app.main();
    await tester.pumpAndSettle();
  }

  /// As if the app was closed by the system.
  Future<void> close(WidgetTester tester) async {
    final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
    await tester.pumpWidget(const SizedBox());

    if (auth.state
        case SignedIn(:final session) || PasswordChangeNeeded(:final session)) {
      await session.engine.stop();
      await session.db.close();
    }
  }

  Future<void> signIn(
    WidgetTester tester, {
    required String address,
    required String password,
  }) async {
    await tester.enterText(field('Server address'), address);
    await tester.enterText(field('Login'), login);
    await tester.enterText(field('Password'), password);
    await tester.pump();
    await tap(tester, 'Sign in');
  }

  Future<void> setPassword(WidgetTester tester, String password) async {
    await tester.enterText(field('New password'), password);
    await tester.enterText(field('Repeat it'), password);
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
  }

  /// As from another device.
  Future<void> finishSetup(WidgetTester tester) async {
    final auth = AppScope.of(tester.element(find.byType(SetupScreen))).auth;
    final currency = currencies['EUR']!;

    await (auth.state as SignedIn).session.engine.submit(
      UpdateSettings(
        CommandId.random(SecureRandomSource()),
        language: Language.en,
        primaryCurrency: currency,
        timeZone: 'Europe/Berlin',
        thresholds: Thresholds(primary: Money(20000, currency)),
        setupStep: SetupStep.done,
      ),
    );
  }

  testWidgets('S-2 a temporary password, a new one, the device is listed', (
    tester,
  ) async {
    final reply = await http.post(
      Uri.parse('$_seed/users'),
      body: jsonEncode({'login': login}),
    );
    final {'temporaryPassword': String temporary} =
        jsonDecode(reply.body) as Map;
    await start(tester);

    // Only the change of the password is possible, also after a restart.
    await signIn(tester, address: _server, password: temporary);
    await waitFor(tester, find.text('Change the password first'));
    await close(tester);
    await start(tester);
    await waitFor(tester, find.text('Temporary password'));
    expect(find.byType(MainScreen), findsNothing);

    await tester.enterText(field('Temporary password'), temporary);
    await setPassword(tester, '9 letters');
    await waitFor(
      tester,
      find.text('Too short: 9 characters, at least 10 are needed.'),
    );
    expect(find.byType(MainScreen), findsNothing);

    await setPassword(tester, '10 letters');
    // The setup has its own test (S-3).
    await waitFor(tester, find.byType(SetupScreen));
    await finishSetup(tester);
    await waitFor(tester, find.byType(MainScreen));

    await tap(tester, 'More');
    await waitFor(tester, find.text('1 device'));
    await tap(tester, 'Devices');
    await waitFor(tester, find.text('this device'));
    await tester.pageBack();
    await tester.pumpAndSettle();

    // The new password is the one that counts now.
    await tap(tester, 'Data and account');
    await tester.pumpAndSettle();
    await tap(tester, 'Sign out');
    await waitFor(tester, field('Server address'));
    expect(textOf(tester, 'Server address'), _server);
    expect(textOf(tester, 'Login'), login);
    await signIn(tester, address: _server, password: temporary);
    await waitFor(tester, find.text('Wrong login or password'));
    await signIn(tester, address: _server, password: '10 letters');
    await waitFor(tester, find.byType(MainScreen));
    await close(tester);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('S-2b a wrong address', (tester) async {
    // Nothing listens on this port.
    const address = 'http://localhost:1';
    await start(tester);

    await signIn(tester, address: address, password: 'any password');
    await waitFor(tester, find.text('Server unavailable'));
    expect(storage.databases, isEmpty);

    await close(tester);
    await start(tester);
    expect(textOf(tester, 'Server address'), address);
    expect(textOf(tester, 'Login'), login);
    expect(textOf(tester, 'Password'), isEmpty);
    await close(tester);
  }, timeout: const Timeout(Duration(seconds: 30)));
}
