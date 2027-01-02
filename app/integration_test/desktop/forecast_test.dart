import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_app/main.dart' as app;
import 'package:vektor_app/src/local/auth.dart';
import 'package:vektor_app/src/ui/app_scope.dart';
import 'package:vektor_app/src/ui/day_grid.dart';
import 'package:vektor_app/src/ui/feed/payout_road.dart';
import 'package:vektor_app/src/ui/payout/corridor_line.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'support.dart' show todayOfUser;

const _server = String.fromEnvironment('VEKTOR_SERVER_URL');
const _seed = String.fromEnvironment('VEKTOR_SEED_URL');
const _password = '10 letters';
final eur = currencies['EUR']!;

List<PlanItemData> _nothing(String card, String savings) => const [];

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

  /// A user whose setup is done, with 1,000 on the card, an empty savings
  /// account and [plan].
  Future<ApiClient> seed(
    http.Client client, {
    List<PlanItemData> Function(String card, String savings) plan = _nothing,
  }) async {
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
    Future<String> account(String name, AccountType type, int balance) async {
      final CommandResult(:result) = await other.command(
        CreateAccount(
          id(),
          name: name,
          type: type,
          currencyRole: CurrencyRole.primary,
          balance: Money(balance, eur),
        ),
      );

      return (result! as Map)['accountId'] as String;
    }

    final card = await account('Card', AccountType.everyday, 100000);
    final savings = await account('Savings', AccountType.savings, 0);

    for (final data in plan(card, savings)) {
      await other.command(
        AddPlanItem(id(), data: data, effectiveFrom: todayOfUser()),
      );
    }

    return other;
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

  List<PayoutView> shown(WidgetTester tester) =>
      tester.widget<PayoutRoad>(find.byType(PayoutRoad)).payouts;

  testWidgets(
    'S-4 the payout day and the income, then every payout has the corridor',
    (tester) async {
      final client = http.Client();
      addTearDown(client.close);
      final other = await seed(client);

      await start(tester);
      await waitFor(tester, find.text('Set up payouts'));
      await tap(tester, find.text('Set up payouts'));
      await waitFor(tester, find.text('Payout day'));
      await tap(tester, find.text('Choose'));
      await tap(
        tester,
        find.descendant(of: find.byType(DayGrid), matching: find.text('15')),
      );
      await tester.enterText(field('Usual income'), '2400');
      await tester.enterText(field('Cautious income'), '1800');
      await tester.pump();
      await tap(tester, find.text('Save'));

      await waitFor(tester, find.byType(PayoutRoad));
      expect(find.text('1,800.00 to 2,400.00'), findsOneWidget);
      final payouts = shown(tester);
      expect(payouts, hasLength(12));
      for (final PayoutView(:expectedDate, :income) in payouts) {
        expect(expectedDate.day, 15);
        expect(income.cautious.minor, 180000);
        expect(income.usual.minor, 240000);
      }
      final batch = await other.sync(0, todayOfUser(), Duration.zero);
      expect(
        batch.changes.where((change) => change.entity == 'plan_items'),
        hasLength(2),
      );

      await close(tester);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets(
    'S-8 the feed has 12 payouts with corridors, deductions and what is free',
    (tester) async {
      final client = http.Client();
      addTearDown(client.close);
      // After the first payout and before the last one.
      final today = todayOfUser();
      final day = DateTime.utc(today.year, today.month, today.day + 60);
      final trip = LocalDate(day.year, day.month, day.day);
      await seed(
        client,
        plan: (card, savings) => [
          IncomeSchedule(day: 15, accountId: card),
          ExpectedIncome(
            usual: IncomeAmount(Money(280000, eur)),
            cautious: IncomeAmount(Money(240000, eur)),
          ),
          EverydaySpending(Money(90000, eur)),
          PeopleLine(Money(30000, eur)),
          YearlyEvent(
            name: 'Trip',
            date: trip,
            amount: Money(120000, eur),
            repeats: false,
          ),
          // On the day of the payout, so each has one.
          MandatoryPayment(
            name: 'Rent',
            amount: Money(78000, eur),
            frequency: const EveryPeriod(15),
            accountId: card,
          ),
          Cushion(
            accountId: savings,
            size: Money(50000, eur),
            contribution: Money(25000, eur),
          ),
        ],
      );

      await start(tester);
      await waitFor(tester, find.byType(PayoutRoad));

      final payouts = shown(tester);
      expect(payouts, hasLength(12));
      // 1,000 less the 900 that are still to be spent.
      var usual = 10000;
      var cautious = 10000;
      for (final (i, PayoutView(:deductions, :freeBalance))
          in payouts.indexed) {
        final hasTrip =
            payouts[i].expectedDate.compareTo(trip) <= 0 &&
            i + 1 < payouts.length &&
            payouts[i + 1].expectedDate.compareTo(trip) > 0;
        final out = 90000 + 78000 + 30000 + 25000 + (hasTrip ? 120000 : 0);
        usual += 280000 - out;
        cautious += 240000 - out;
        expect(
          {
            for (final PayoutDeduction(:kind, :amount) in deductions)
              kind: amount.minor,
          },
          {
            PayoutDeductionKind.payments: -78000,
            PayoutDeductionKind.everyday: -90000,
            PayoutDeductionKind.line: -30000,
            PayoutDeductionKind.contributions: -25000,
            if (hasTrip) PayoutDeductionKind.events: -120000,
          },
        );
        expect(freeBalance.usual.minor, usual);
        expect(freeBalance.cautious.minor, cautious);
      }
      List<(int, int)> lines() => [
        for (final line in tester.widgetList<CorridorLine>(
          find.descendant(
            of: find.byType(PayoutRoad),
            matching: find.byType(CorridorLine),
          ),
        ))
          (line.corridor.cautious.minor, line.corridor.usual.minor),
      ];
      expect(lines(), hasLength(3));
      await tap(tester, find.text('Show all\u00A012'));
      expect(lines(), [
        for (final PayoutView(:freeBalance) in payouts)
          (freeBalance.cautious.minor, freeBalance.usual.minor),
      ]);
      // The first one is open.
      expect(find.text('2,400.00 to 2,800.00'), findsOneWidget);
      expect(find.text('Mandatory payments'), findsOneWidget);
      expect(find.text('-780.00'), findsOneWidget);
      expect(find.text('-900.00'), findsOneWidget);
      expect(find.text('-300.00'), findsOneWidget);
      expect(find.textContaining('most likely overstated'), findsNothing);

      await tap(tester, find.text('What it is made of').last);
      await waitFor(tester, find.text('Free after'));
      expect(find.text('Everyday spending before it'), findsOneWidget);
      expect(find.textContaining('Rent, '), findsOneWidget);
      expect(find.text('Emergency cushion'), findsOneWidget);

      await close(tester);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
