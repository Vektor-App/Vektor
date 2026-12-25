import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_sync/vektor_sync.dart';

import '../../test/support/test_storage.dart';
import 'support.dart';

final _eur = currencies['EUR']!;

Money _euros(int amount) => Money(amount * 100, _eur);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Not the settings and the keyring of whoever runs the tests.
  late TestStorage storage;
  late String login;
  late http.Client client;

  setUp(() {
    storage = TestStorage();
    login = 'alex-${SecureRandomSource().uuid()}';
    client = http.Client();
  });
  tearDown(() {
    client.close();
    storage.delete();
  });

  CommandId id() => CommandId.random(SecureRandomSource());

  Future<void> addToPlan(ApiClient device, PlanItemData data) => device.command(
    AddPlanItem(id(), data: data, effectiveFrom: todayOfUser()),
  );

  /// Paid to the card, never today: a change of the plan would count at once.
  Future<ApiClient> seedPlan() async {
    final device = await seed(client, login);
    final batch = await device.sync(0, todayOfUser(), Duration.zero);
    final card = batch.changes
        .firstWhere((change) => change.entity == 'accounts')
        .id;
    final day = todayOfUser().day == 15 ? 16 : 15;
    await addToPlan(device, IncomeSchedule(day: day, accountId: card));
    await addToPlan(
      device,
      ExpectedIncome(
        usual: IncomeAmount(_euros(2800)),
        cautious: IncomeAmount(_euros(2400)),
      ),
    );

    return device;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // In a low window it is under the edge.
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder choice(String label) => find.descendant(
    of: find.ancestor(
      of: find.text(label),
      matching: find.byType(MergeSemantics),
    ),
    matching: find.byType(InkWell),
  );

  testWidgets(
    'S-6 the reserve is kept on the chosen account and is not to be spent',
    (tester) async {
      final device = await seedPlan();
      for (final (name, type) in [
        ('Cash', AccountType.everyday),
        ('Bank', AccountType.savings),
      ]) {
        await device.command(
          CreateAccount(
            id(),
            name: name,
            type: type,
            currencyRole: CurrencyRole.primary,
            balance: _euros(500),
          ),
        );
      }

      await openApp(tester, login);
      // 1,000 on the card and 500 in cash.
      await waitFor(tester, find.text('1,500.00 until payout'));
      expect(find.textContaining('most likely overstated'), findsOneWidget);

      await tap(tester, find.text('Plan'));
      await waitFor(tester, find.text('Set the amount'));
      await tap(tester, find.text('Set the amount'));
      await waitFor(tester, find.text('Keep the reserve on'));
      // AC-90: the account of the payouts at first, only everyday ones.
      expect(
        find.descendant(
          of: choice('Keep the reserve on'),
          matching: find.text('Card'),
        ),
        findsOneWidget,
      );
      await tap(tester, choice('Keep the reserve on'));
      expect(find.text('Bank'), findsNothing);
      await tap(tester, find.text('Cash'));
      await tester.enterText(field('For each period'), '300');
      await tester.pump();
      await tap(tester, find.byType(FilledButton));
      await waitFor(
        tester,
        find.textContaining('the rest goes to the reserve'),
      );

      await tap(tester, find.text('Add an event'));
      await waitFor(tester, find.text('New event'));
      await tester.enterText(field('Expected amount'), '420');
      await tester.enterText(field('Name'), 'Car insurance');
      await tester.pump();
      await tap(tester, find.text('A month'));
      await tap(tester, choice('Month'));
      final month = DateTime.utc(todayOfUser().year, todayOfUser().month + 6);
      final name = DateFormat.yMMMM('en').format(month);
      await tester.enterText(field('Search'), name);
      await tester.pumpAndSettle();
      await tap(tester, find.text(name).last);
      await tap(tester, find.byType(FilledButton));
      await waitFor(tester, find.text('Car insurance'));
      expect(find.text('$name, every year'), findsOneWidget);

      // The closing of a period fills it.
      await client.post(
        Uri.parse('$seedAddress/reserve-entries'),
        body: jsonEncode({'login': login, 'amount': 18000}),
      );
      // Wakes the sync of the app.
      await addToPlan(device, EverydaySpending(_euros(0)));
      await waitFor(tester, find.text('Contingency reserve'));
      await tap(tester, find.text('Contingency reserve'));
      await waitFor(tester, find.text('On Cash, not part of “can spend”'));
      expect(find.text('180.00'), findsWidgets);
      await tap(tester, find.byTooltip('Back'));

      await tap(tester, find.text('Feed'));
      await waitFor(tester, find.text('1,320.00 until payout'));
      expect(find.textContaining('most likely overstated'), findsNothing);

      await closeApp(tester);
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );

  testWidgets('S-11, S-11b the history shows a change, an undo, a deletion', (
    tester,
  ) async {
    final device = await seedPlan();
    await addToPlan(device, EverydaySpending(_euros(900)));
    await addToPlan(
      device,
      YearlyEvent(
        name: 'Gift',
        amount: _euros(150),
        month: LocalDate(todayOfUser().year + 1, 3, 1),
        repeats: true,
      ),
    );

    await openApp(tester, login);
    await waitFor(tester, find.text('Plan'));
    await tap(tester, find.text('Plan'));
    await waitFor(tester, find.text('900.00'));
    await tap(tester, find.text('Everyday spending'));
    await waitFor(tester, find.text('What to change?'));
    await tap(tester, find.text('From the next payout'));
    await waitFor(tester, find.text('Change of the plan'));
    await tester.enterText(field('For each period'), '870');
    await tester.pump();
    // AC-23: not without a reason.
    expect(find.text('Write the reason.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
      isFalse,
    );
    expect(find.text('30.00 more with each payout'), findsOneWidget);
    await tester.enterText(field('Reason'), 'Cooking at home');
    await tester.pump();
    await tap(tester, find.byType(FilledButton));
    await waitFor(tester, find.textContaining(': 870.00'));

    await tap(tester, find.text('Plan history'));
    await waitFor(tester, find.text('“Cooking at home”'));
    expect(
      find.text('900.00 \uFFFC 870.00', findRichText: true),
      findsOneWidget,
    );
    // Of the change, and the day from which it counts.
    expect(find.textContaining(RegExp(r'^\w+ \d+, from ')), findsOneWidget);

    await tap(
      tester,
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            widget.semanticsLabel == 'Undo: Everyday spending',
      ),
    );
    await waitFor(tester, find.text('Undo the change?'));
    await tap(tester, find.byType(FilledButton));
    // AC-96: the change stays, its undo is a line of its own.
    await waitFor(tester, find.text('Everyday spending, undone'));
    expect(find.text('“Cooking at home”'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    await waitFor(tester, find.text('900.00'));
    expect(find.textContaining('870.00'), findsNothing);

    await tap(tester, find.text('Gift'));
    await waitFor(tester, find.text('Delete from the plan'));
    await tap(tester, find.text('Delete from the plan'));
    await waitFor(tester, find.text('Delete from the plan?'));
    await tester.enterText(field('Reason'), 'Not this year');
    await tester.pump();
    await tap(tester, find.byType(FilledButton));
    await waitFor(tester, find.text('It is deleted from the plan'));
    expect(find.text('Gift'), findsNothing);
    await tap(tester, find.text('Plan history'));
    await waitFor(tester, find.text('Gift deleted'));
    expect(find.text('“Not this year”'), findsOneWidget);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));
}
