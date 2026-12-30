import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart' hide Split;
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

  testWidgets('UC-25: edit and delete of an assigned transfer updates balances '
      'and savings', (tester) async {
    final client = http.Client();
    addTearDown(client.close);
    final other = await seed(client, login);
    final eur = currencies['EUR']!;
    CommandId id() => CommandId.random(SecureRandomSource());
    Money euros(int amount) => Money(amount * 100, eur);

    Future<List<Map<String, Object?>>> rows(String entity) async => [
      for (final change in (await other.sync(
        0,
        todayOfUser(),
        Duration.zero,
      )).changes)
        if (change.entity == entity) change.row!,
    ];

    await other.command(
      CreateAccount(
        id(),
        name: 'Pillow',
        type: AccountType.savings,
        currencyRole: CurrencyRole.primary,
        balance: euros(0),
      ),
    );
    final accounts = {
      for (final row in await rows('accounts'))
        row['name']! as String: row['id']! as String,
    };
    await other.command(
      AddPlanItem(
        id(),
        data: Goal(
          name: 'Laptop',
          accountId: accounts['Pillow']!,
          kind: GoalKind.asap,
          target: euros(900),
          contribution: euros(100),
        ),
        effectiveFrom: todayOfUser(),
      ),
    );
    final [item] = await rows('plan_versions');
    final goal = SavingsTarget.goal(item['item_id']! as String);

    for (final (account, amount) in [('Card', -300), ('Pillow', 300)]) {
      await other.command(
        RecordTransaction(
          id(),
          accountId: accounts[account]!,
          amount: euros(amount),
          occurredAt: DateTime.now(),
          intent: EntryIntent.review,
        ),
      );
    }
    final debit =
        (await rows('transactions'))
                .firstWhere((row) => row['amount'] == -30000)['id']!
            as String;
    await other.command(
      Assign(
        id(),
        transactionId: debit,
        assignment: ToSavings([Split(goal, euros(300))], from: MoneyOrigin.own),
      ),
    );

    Future<void> expectOnServer(int card, int pillow, int saved) async {
      final feed = (await other.sync(0, todayOfUser(), Duration.zero)).feed!;
      expect(
        {
          for (final balance in feed.current.balances)
            balance.accountId: balance.available,
        },
        {accounts['Card']: euros(card), accounts['Pillow']: euros(pillow)},
      );
      expect(feed.savings.single.accumulated, euros(saved));
    }

    await expectOnServer(700, 300, 300);
    await openApp(tester, login);
    Future<void> tap(Finder finder) async {
      await tester.pumpAndSettle();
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

    await waitFor(tester, find.widgetWithText(AccountLink, '700.00'));
    await tap(find.widgetWithText(AccountLink, 'Card'));
    await waitFor(tester, find.text('-300.00'));
    await tap(find.text('-300.00'));
    await waitFor(tester, find.text('Edit'));
    await tap(find.text('Edit'));
    await waitFor(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), '250');
    await tester.pumpAndSettle();
    // The card, then the savings account and the pot.
    expect(became('700.00', '750.00'), findsOneWidget);
    expect(became('300.00', '250.00'), findsNWidgets(2));
    await tap(find.text('Save'));
    await waitFor(tester, find.text('-250.00'));
    await expectOnServer(750, 250, 250);

    await tap(find.text('Delete'));
    await waitFor(tester, find.text('Delete the transfer?'));
    await waitFor(tester, became('750.00', '1,000.00'));
    expect(became('250.00', '0.00'), findsNWidgets(2));
    await tap(find.widgetWithText(FilledButton, 'Delete'));
    await waitFor(tester, find.text('No transactions yet'));
    await expectOnServer(1000, 0, 0);

    await closeApp(tester);
  }, timeout: const Timeout(Duration(minutes: 5)));

  for (final isSaved in [true, false]) {
    final name = isSaved ? 'the hold, its savings first' : 'the posted side';

    testWidgets('UC-25: of a transfer with a hold only $name goes', (
      tester,
    ) async {
      final client = http.Client();
      addTearDown(client.close);
      final other = await seed(client, login);
      final eur = currencies['EUR']!;
      CommandId id() => CommandId.random(SecureRandomSource());
      Money euros(int amount) => Money(amount * 100, eur);

      Future<List<Map<String, Object?>>> rows(String entity) async {
        final batch = await other.sync(0, todayOfUser(), Duration.zero);

        return [
          for (final change in batch.changes)
            if (change.entity == entity) change.row!,
        ];
      }

      await other.command(
        CreateAccount(
          id(),
          name: 'Pillow',
          type: AccountType.savings,
          currencyRole: CurrencyRole.primary,
          balance: euros(0),
        ),
      );
      final accounts = {
        for (final row in await rows('accounts'))
          row['name']! as String: row['id']! as String,
      };
      await other.command(
        AddPlanItem(
          id(),
          data: Goal(
            name: 'Laptop',
            accountId: accounts['Pillow']!,
            kind: GoalKind.asap,
            target: euros(900),
            contribution: euros(100),
          ),
          effectiveFrom: todayOfUser(),
        ),
      );
      final [item] = await rows('plan_versions');
      final goal = SavingsTarget.goal(item['item_id']! as String);

      await other.command(
        SaveNotificationSource(
          id(),
          package: 'com.example.bank',
          appLabel: 'Bank',
          accountId: accounts['Card'],
          silenceDays: 3,
          warningHidden: false,
        ),
      );
      final now = DateTime.now().toUtc();
      await other.command(
        RecordNotification(
          id(),
          sourceRef: SecureRandomSource().uuid(),
          notificationKey: 'a' * 64,
          package: 'com.example.bank',
          postedAt: now,
          parsed: ParsedNotification(amount: euros(-300), isHold: true),
        ),
      );
      await other.command(
        RecordTransaction(
          id(),
          accountId: accounts['Pillow']!,
          amount: euros(300),
          occurredAt: now,
          intent: EntryIntent.review,
        ),
      );
      final hold = (await rows('transactions'))
          .firstWhere((row) => row['amount'] == -30000);
      expect(hold['status'], 'hold');
      await other.command(
        Assign(
          id(),
          transactionId: hold['id']! as String,
          assignment: isSaved
              ? ToSavings([Split(goal, euros(300))], from: MoneyOrigin.own)
              : const OwnTransfer(),
        ),
      );

      Future<void> expectOnServer(int card, int pillow, int saved) async {
        final feed = (await other.sync(0, todayOfUser(), Duration.zero)).feed!;
        expect(
          {
            for (final balance in feed.current.balances)
              balance.accountId: balance.available,
          },
          {accounts['Card']: euros(card), accounts['Pillow']: euros(pillow)},
        );
        expect(feed.savings.single.accumulated, euros(saved));
      }

      await expectOnServer(700, 300, isSaved ? 300 : 0);
      await openApp(tester, login);
      Future<void> tap(Finder finder) async {
        await tester.pumpAndSettle();
        // In a low window it is under the edge.
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final (account, amount) = isSaved
          ? ('Card', '-300.00')
          : ('Pillow', '+300.00');
      await waitFor(tester, find.widgetWithText(AccountLink, '700.00'));
      await tap(find.widgetWithText(AccountLink, account));
      await waitFor(tester, find.text(amount));
      await tap(find.text(amount));
      await waitFor(tester, find.text('Delete'));
      await tap(find.text('Delete'));
      await waitFor(tester, find.text('Delete the transaction?'));

      if (isSaved) {
        await waitFor(tester, find.text('First cancel the assignment.'));
        await tap(find.text('Cancel assignment'));
        await waitFor(tester, find.text('Cancel the assignment?'));
        await tap(find.widgetWithText(FilledButton, 'Cancel assignment'));
        await waitFor(tester, find.text('Delete the transaction?'));
        await expectOnServer(700, 300, 0);
      }

      await waitFor(tester, find.textContaining('Only this side is deleted'));
      await tap(find.widgetWithText(FilledButton, 'Delete'));
      await waitFor(tester, find.text('No transactions yet'));

      if (isSaved) {
        await expectOnServer(1000, 300, 0);
      } else {
        await expectOnServer(700, 0, 0);
      }
      final [left] = [
        for (final row in await rows('transactions'))
          if (row['deleted_at'] == null && row['status'] != 'cancelled') row,
      ];
      expect(left['amount'], isSaved ? 30000 : -30000);
      expect(left['transfer_id'], isNull);
      expect(
        [
          for (final row in await rows('review_items'))
            if (row['status'] == 'waiting') row['transaction_id'],
        ],
        [left['id']],
      );

      await closeApp(tester);
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
