import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/main_screen.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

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

  Finder inField(String label, Type type) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(type),
  );

  Future<void> enter(WidgetTester tester, Map<String, String> values) async {
    for (final MapEntry(key: label, :value) in values.entries) {
      await tester.enterText(inField(label, TextField), value);
    }
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    // In a low window it is under the edge.
    await tester.ensureVisible(find.byType(FilledButton));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
  }

  Future<void> choose(
    WidgetTester tester,
    String label,
    String search,
    String value,
  ) async {
    await tester.tap(inField(label, InkWell));
    await waitFor(tester, inField('Search', TextField));
    await enter(tester, {'Search': search});
    await tester.tap(find.text(value));
    await tester.pumpAndSettle();
  }

  Future<void> addAccount(
    WidgetTester tester, {
    required String name,
    required String balance,
    required String type,
    required String shown,
  }) async {
    await tester.tap(find.text('Add an account'));
    await waitFor(tester, find.text('New account'));
    await enter(tester, {'On it right now': balance, 'Name': name});
    await tester.tap(find.text(type));
    await tester.pump();
    await submit(tester);
    await waitFor(tester, find.text(shown));
    await waitFor(tester, find.text('Your accounts'));
  }

  Future<void> start(WidgetTester tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('en')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await app.main();
    await tester.pump();
  }

  /// As if the app was closed by the system.
  Future<void> close(WidgetTester tester) async {
    final auth = AppScope.of(tester.element(find.byType(Navigator))).auth;
    final SignedIn(:session) = auth.state as SignedIn;
    await tester.pumpWidget(const SizedBox());
    await session.engine.stop();
    await session.db.close();
  }

  /// What a new device of the user gets.
  Future<SyncBatch> syncNewDevice(String password) async {
    final client = http.Client();
    addTearDown(client.close);
    final server = Uri.parse(_server);
    final LoginResult(:token) = await ApiClient(server, client).login(
      LoginRequest(
        login: login,
        password: password,
        deviceId: DeviceId.random(SecureRandomSource()),
        deviceName: 'Another device',
      ),
    );

    return ApiClient(
      server,
      client,
      token: token,
    ).sync(0, LocalDate(2026, 12, 24), Duration.zero);
  }

  testWidgets(
    'S-3 every step is saved, the main screen opens in the initial period',
    (tester) async {
      final reply = await http.post(
        Uri.parse('$_seed/users'),
        body: jsonEncode({'login': login}),
      );
      final {'temporaryPassword': String temporary} =
          jsonDecode(reply.body) as Map;
      await start(tester);
      await waitFor(tester, find.text('Server address'));
      await enter(tester, {
        'Server address': _server,
        'Login': login,
        'Password': temporary,
      });
      await submit(tester);
      await waitFor(tester, find.text('Set your own password'));
      await enter(tester, {
        'New password': '10 letters',
        'Repeat it': '10 letters',
      });
      await submit(tester);

      await waitFor(tester, find.text('Start with the basics'));
      // Shown before it is saved.
      await tester.tap(find.text('Русский'));
      await waitFor(tester, find.text('Начнём с основного'));
      await tester.tap(find.text('English'));
      await waitFor(tester, find.text('Start with the basics'));
      await choose(tester, 'Main currency', 'euro', 'EUR €');
      // Not the one of the computer that runs the test.
      await choose(tester, 'Time zone', 'kyiv', 'Europe/Kyiv');
      await submit(tester);

      await waitFor(tester, find.text('Add what you need'));
      await tester.tap(find.text('Debts'));
      await tester.pump();
      await tester.tap(find.text('Shared expenses'));
      await tester.pump();
      await tester.ensureVisible(find.text('Scenarios'));
      await tester.tap(find.text('Scenarios'));
      await tester.pump();
      await tester.tap(find.text('Second currency'));
      await waitFor(tester, find.text('Choose'));
      // In a low window it is under the edge.
      await tester.ensureVisible(find.text('Choose'));
      await tester.pump();
      await tester.tap(find.text('Choose'));
      await waitFor(tester, inField('Search', TextField));
      await enter(tester, {'Search': 'czk'});
      await tester.tap(find.text('CZK Kč'));
      await tester.pumpAndSettle();
      await submit(tester);

      await waitFor(tester, find.text('Your accounts'));
      await addAccount(
        tester,
        name: 'Everyday card',
        balance: '1 684,20',
        type: 'Everyday',
        shown: '1,684.20',
      );
      await addAccount(
        tester,
        name: 'Credit',
        balance: '-45.5',
        type: 'Savings',
        shown: '-45.50',
      );
      // Added by mistake.
      await addAccount(
        tester,
        name: 'Extra',
        balance: '7',
        type: 'Everyday',
        shown: '7.00',
      );
      await tester.tap(find.byTooltip('Delete Extra'));
      await waitFor(tester, find.text('Delete the account?'));
      await submit(tester);
      await waitFor(tester, find.text('Your accounts'));
      while (find.text('Extra').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await submit(tester);
      await waitFor(tester, find.text('What is a large expense for you?'));

      // Interrupted: goes on here, with the accounts.
      await close(tester);
      await start(tester);
      await waitFor(tester, find.text('You stopped here last time'));

      // Back to the first step: with accounts the currency stays.
      await tester.tap(find.byTooltip('Back'));
      await waitFor(tester, find.text('Your accounts'));
      await tester.tap(find.byTooltip('Back'));
      await waitFor(tester, find.text('Add what you need'));
      await tester.tap(find.byTooltip('Back'));
      await waitFor(tester, find.text('Start with the basics'));
      await waitFor(
        tester,
        find.text('It cannot be changed: there is already an account.'),
      );
      await submit(tester);
      await waitFor(tester, find.text('Add what you need'));
      expect(
        [
          for (final module in tester.widgetList<Switch>(find.byType(Switch)))
            module.value,
        ],
        [true, true, true, true],
      );
      await submit(tester);
      await waitFor(tester, find.text('Your accounts'));
      await submit(tester);
      await waitFor(tester, find.text('What is a large expense for you?'));

      await enter(tester, {
        'From this amount': '200',
        'Large in the second currency, CZK': '5000',
      });
      await submit(tester);
      await waitFor(tester, find.text('When and how much?'));
      // In a low window it is under the edge.
      await tester.ensureVisible(find.text('Later'));
      await tester.pump();
      await tester.tap(find.text('Later'));
      await tester.pump();
      await waitFor(tester, find.byType(MainScreen));
      // It is still there after the end of any transition.
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(MainScreen), findsOneWidget);

      final batch = await syncNewDevice('10 letters');
      Iterable<Map<String, Object?>> rows(String entity) => [
        for (final change in batch.changes)
          if (change.entity == entity) ?change.row,
      ];
      expect(
        rows('users').single,
        allOf([
          containsPair('language', 'en'),
          containsPair('primary_currency', 'EUR'),
          containsPair('time_zone', 'Europe/Kyiv'),
          containsPair('threshold_primary', 20000),
          containsPair('second_currency', 'CZK'),
          containsPair('threshold_second', 500000),
          containsPair(
            'modules',
            unorderedEquals([
              'debts',
              'secondCurrency',
              'sharedExpenses',
              'scenarios',
            ]),
          ),
          containsPair('setup_step', 'done'),
        ]),
      );
      expect(
        {for (final row in rows('accounts')) row['name']: row['type']},
        {'Everyday card': 'everyday', 'Credit': 'savings'},
      );
      expect(rows('accounts'), hasLength(2));
      expect(rows('periods'), hasLength(1));
      final current = batch.feed!.current;
      expect(current.kind, PeriodKind.initial);
      expect([
        for (final balance in current.balances) balance.available.minor,
      ], unorderedEquals([168420, -4550]));
      await close(tester);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
