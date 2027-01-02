@Tags(['harness'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_app/l10n/app_localizations.dart';
import 'package:vektor_app/main.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/transfer.dart';
import 'package:vektor_app/src/ui/amount_field.dart';
import 'package:vektor_app/src/ui/command_form.dart';
import 'package:vektor_app/src/ui/feed/can_spend.dart';
import 'package:vektor_app/src/ui/history/became_text.dart';
import 'package:vektor_app/src/ui/history/cancel_assignment_screen.dart';
import 'package:vektor_app/src/ui/history/delete_transaction_screen.dart';
import 'package:vektor_app/src/ui/history/edit_transaction_screen.dart';
import 'package:vektor_app/src/ui/money_text.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/capture_harness.dart';

const _seed = String.fromEnvironment('VEKTOR_SEED_URL');
const _timeZone = 'Europe/Berlin';

enum _Kind {
  everyday,

  /// Two expenses, for one line and one reserve.
  people,
  event,
  purchase,
  saving,

  /// Shared out between two pots.
  savings,

  /// It is spent at once, and cannot be taken back then.
  gift,

  /// With both sides.
  transfer,
}

/// What the screens show before a transaction is corrected or deleted, or its
/// assignment is cancelled, is what the server says then (D-2).
void main() {
  LiveTestWidgetsFlutterBinding.ensureInitialized();
  // The server is a real one.
  HttpOverrides.global = null;
  final texts = lookupAppLocalizations(const Locale('en'));
  final everyday = texts.effectEveryday('');
  final checked = <String>{};

  // Together they have every case of the last test.
  for (final seed in [2, 5, 7]) {
    testWidgets('S-26f the screens say what the server will count '
        '(seed $seed)', (tester) async {
      final random = Random(seed);
      final log = <String>[];
      bool chance(int percent) => random.nextInt(100) < percent;
      T pick<T>(List<T> all) => all[random.nextInt(all.length)];
      Money euros(int amount) => Money(amount * 100, eur);

      final phone = await CaptureHarness.start();
      addTearDown(() => tester.pumpWidget(const SizedBox()));
      final data = phone.session.data;
      final card = await phone.card;
      // Of the user: in UTC it can still be yesterday.
      final today = dayOf(inTimeZone(phone.now, _timeZone));
      LocalDate day(int ago) {
        final date = DateTime.utc(today.year, today.month, today.day - ago);

        return LocalDate(date.year, date.month, date.day);
      }

      Future<void> prepare(String path, Map<String, Object?> body) async {
        final reply = await http.post(
          Uri.parse('$_seed/$path'),
          body: jsonEncode({'login': phone.login, ...body}),
        );
        expect(reply.statusCode, 200);
      }

      Future<Map<String, Object?>> send(Command command) async =>
          (await data.submit(command))?.result as Map<String, Object?>? ??
          const {};

      // The initial period, a closed one and the open one.
      final start = day(3);
      await prepare('payouts', {'date': '${day(6)}'});
      await prepare('payouts', {'date': '$start'});
      // It is enough for everything, or it is not.
      final isRich = seed.isOdd;
      await prepare('reserve-entries', {'amount': isRich ? 1000000 : 6000});
      final savings =
          (await send(
                CreateAccount(
                  data.newCommandId(),
                  name: 'Pillow',
                  type: AccountType.savings,
                  currencyRole: CurrencyRole.primary,
                  balance: euros(5000),
                ),
              ))['accountId']!
              as String;

      Future<String> add(PlanItemData item, {int? opening}) async =>
          (await send(
                AddPlanItem(
                  data.newCommandId(),
                  data: item,
                  effectiveFrom: opening == null ? start : today,
                  opening: opening == null ? null : euros(opening),
                ),
              ))['itemId']!
              as String;
      Goal goal(String name) => Goal(
        name: name,
        accountId: savings,
        kind: GoalKind.asap,
        target: euros(900),
        contribution: euros(100),
      );
      await add(EverydaySpending(euros(500)));
      await add(PeopleLine(euros(100)));
      final trip = SavingsTarget.goal(await add(goal('Trip'), opening: 40));
      final bike = SavingsTarget.goal(await add(goal('Bike'), opening: 20));
      final cushion = SavingsTarget.cushion;
      await add(
        Cushion(
          accountId: savings,
          size: euros(1000),
          contribution: euros(120),
        ),
        opening: 50,
      );
      final event = await add(
        YearlyEvent(
          name: 'Birthday',
          date: day(-20),
          amount: euros(300),
          repeats: false,
        ),
      );

      /// The numbers that the screens can name, by their names there.
      Future<Map<String, int>> numbers() async {
        final feed = (await data.feed.first).view!;
        final accounts = {
          for (final account in await data.accounts.first)
            account.id: account.name,
        };

        return {
          for (final balance in feed.current.balances)
            accounts[balance.accountId]!: balance.available.minor,
          for (final view in feed.savings)
            switch (view.target) {
              final target when target == trip => 'Trip',
              final target when target == bike => 'Bike',
              _ => texts.savingsCushion,
            }: view.accumulated.minor,
          if (feed.current.reserve case final reserve?) ...{
            texts.breakdownReserve: reserve.amount.minor,
            texts.effectLineLeft: reserve.lineLeft.minor,
          },
          for (final term in feed.canSpend.terms)
            if (term.kind == CanSpendTermKind.events)
              texts.effectSpent('Birthday'): term.items.single.spent!.minor,
          everyday: feed.current.everydaySpent!.minor,
        };
      }

      // In the order of [random]: that of the replica is by their random ids.
      final made = <String>[];

      /// So many days before the first balance. 0: now, after it.
      Future<void> record(_Kind kind, int daysAgo) async {
        final amount = euros(1 + random.nextInt(260));
        final minus = Money(-amount.minor, eur);
        final half = Money(amount.minor ~/ 2, eur);
        final pot = pick([trip, bike, cushion]);
        final at = daysAgo == 0
            ? DateTime.now().toUtc()
            : phone.now.subtract(Duration(days: daysAgo));

        Future<String> make(
          String accountId,
          Money amount, [
          Assignment? assignment,
        ]) async {
          log.add('${amount.minor} ${assignment?.toJson()} $at');
          final result = await send(
            RecordTransaction(
              data.newCommandId(),
              accountId: accountId,
              amount: amount,
              occurredAt: at,
              intent: assignment == null
                  ? EntryIntent.everyday
                  : EntryIntent.review,
              assignment: assignment,
            ),
          );
          final id = result['transactionId']! as String;
          made.add(id);

          return id;
        }

        Assignment spendOf(SavingsTarget pot) => switch (pot.itemId) {
          final id? => FromGoal(id),
          _ => const FromCushion('Repair'),
        };

        switch (kind) {
          case _Kind.everyday:
            await make(card, minus);
          case _Kind.people:
            await make(card, minus, const PeopleUnexpected());
            await make(card, Money(-half.minor, eur), const PeopleUnexpected());
          case _Kind.event:
            await make(card, minus, EventSpend(event));
          case _Kind.purchase:
            await make(savings, minus, spendOf(pot));
          case _Kind.saving:
            await make(
              savings,
              amount,
              ToSavings([Split(pot, amount)], from: pick(MoneyOrigin.values)),
            );
          case _Kind.savings:
            await make(
              savings,
              amount,
              ToSavings([
                Split(trip, half),
                Split(cushion, amount - half),
              ], from: MoneyOrigin.outside),
            );
          case _Kind.gift:
            await make(
              savings,
              amount,
              ToSavings([Split(pot, amount)], from: MoneyOrigin.outside),
            );
            await make(savings, euros(-2000), spendOf(pot));
          case _Kind.transfer:
            await make(card, minus);
            final credit = await make(savings, amount);

            try {
              await send(
                Assign(
                  data.newCommandId(),
                  transactionId: credit,
                  assignment: ToSavings([
                    Split(pot, amount),
                  ], from: MoneyOrigin.own),
                ),
              );
            } on DomainError catch (error) {
              log.add('  not for savings: ${error.code}');
            }
        }
      }

      /// The balance that is there, seen again: it has everything before it.
      Future<void> look() async {
        final balance = (await data.balances.first)[pick([card, savings])]!;
        log.add('balance ${balance.available.minor}');
        await send(
          RecordBalance(
            data.newCommandId(),
            accountId: balance.accountId,
            amount: balance.available,
            kind: BalanceKind.available,
            at: DateTime.now().toUtc(),
          ),
        );
      }

      Future<void> open(Widget screen) async {
        await tester.pumpWidget(
          VektorApp(
            key: UniqueKey(),
            locale: const Locale('en'),
            themeMode: ThemeMode.light,
            home: screen,
          ),
        );
        final waited = Stopwatch()..start();
        while (find.byType(CommandForm).evaluate().isEmpty) {
          if (waited.elapsed > const Duration(seconds: 20)) {
            fail('Nothing is shown\n${log.join('\n')}');
          }
          await tester.pump(const Duration(milliseconds: 10));
        }
      }

      // Each kind in the open period, twice after the first balance, before it, in
      // the closed period and in the initial one.
      final all = [
        for (final kind in _Kind.values)
          for (final daysAgo in [0, 0, 1, 4, 7]) (kind, daysAgo),
      ]..shuffle(random);

      for (final (kind, daysAgo) in all) {
        if (chance(20)) await look();
        await record(kind, daysAgo);
        if (made.length < 6) continue;

        final transactions = await data.transactions.first;
        final transfers = await data.transfers.first;
        final left = [
          for (final id in made)
            for (final one in transactions)
              if (one.id == id)
                (one, transferOf(transfers, one)?.assignment ?? one.assignment),
        ];
        // Often what has just been made.
        final (transaction, purpose) = pick(
          chance(50) ? left : left.sublist(max(0, left.length - 2)),
        );
        final otherSide = transaction.otherSideIn(transactions);
        final amount = Money(
          (1 + random.nextInt(400)) * 100 * transaction.minor.sign,
          eur,
        );
        final (Widget screen, Command command) = switch (random.nextInt(3)) {
          // Only the user knows which part is another one.
          0
              when amount.minor != transaction.minor &&
                  !(purpose is ToSavings && purpose.splits.length > 1) =>
            (
              EditTransactionScreen(
                data: data,
                currency: eur,
                timeZone: _timeZone,
                transaction: transaction,
                otherSide: otherSide,
              ),
              EditTransaction(
                data.newCommandId(),
                transactionId: transaction.id,
                otherSideId: otherSide?.id,
                amount: amount,
              ),
            ),
          1 when purpose != null && purpose is! Everyday => (
            CancelAssignmentScreen(
              data: data,
              currency: eur,
              timeZone: _timeZone,
              transaction: transaction,
              assignment: purpose,
            ),
            Unassign(
              data.newCommandId(),
              transactionId: transaction.id,
              assignment: purpose,
            ),
          ),
          _ => (
            DeleteTransactionScreen(
              data: data,
              currency: eur,
              timeZone: _timeZone,
              transaction: transaction,
              otherSide: otherSide,
            ),
            DeleteTransaction(
              data.newCommandId(),
              transactionId: transaction.id,
              otherSideId: otherSide?.id,
            ),
          ),
        };
        log.add(
          '${command.runtimeType} ${purpose?.toJson()} ${transaction.minor} '
          '${command is EditTransaction ? '-> ${amount.minor}' : ''}',
        );
        await open(screen);

        if (command is EditTransaction) {
          await tester.enterText(
            find.descendant(
              of: find.byType(AmountField),
              matching: find.byType(EditableText),
            ),
            '${amount.minor.abs() ~/ 100}',
          );
          await tester.pump();
        }

        final context = tester.element(find.byType(CommandForm));
        String text(int minor) => moneyText(context, Money(minor, eur));
        bool says(String text) => find.text(text).evaluate().isNotEmpty;
        final shown = {
          for (final line in tester.widgetList<EndLine>(find.byType(EndLine)))
            if (line.end case final BecameText end) line.label: end,
        };
        final saysUsed = says(texts.savingsUsedFirst);
        final saysReserve = says(texts.entryClosedReserve);
        final said = [
          ...log,
          for (final MapEntry(key: label, value: line) in shown.entries)
            '  says $label ${line.was} -> ${line.became}',
          if (saysReserve) '  says that the reserve is corrected',
        ].join('\n');
        final saidEveryday = tester
            .widgetList<Text>(find.textContaining(everyday))
            .firstOrNull
            ?.data;
        final was = await numbers();

        try {
          await send(command);
        } on DomainError catch (error) {
          expect(
            (error.code, saysUsed),
            (DomainErrorCode.savingsUsed, true),
            reason: said,
          );
          checked.add(texts.savingsUsedFirst);
          continue;
        }

        expect(saysUsed, isFalse, reason: 'It is not refused\n$said');
        final became = await numbers();

        for (final MapEntry(key: label, value: line) in shown.entries) {
          expect(
            (line.was, line.became),
            (text(was[label]!), text(became[label]!)),
            reason: '$label\n$said',
          );
          checked.add(label);
        }

        final more = became.remove(everyday)! - was.remove(everyday)!;
        final onCard = [
          transaction,
          ?otherSide,
        ].where((side) => side.accountId == card).firstOrNull;
        // What was before the first balance of its account is in no spending.
        final isCounted =
            onCard != null && onCard.occurredAt!.isAfter(phone.now);
        final isInBalance = was['Card'] == became['Card'];
        final old = onCard?.minor.abs() ?? 0;
        // A transfer never is.
        final isEveryday =
            otherSide == null && (purpose == null || purpose is Everyday);

        switch (command) {
          // The screen has no words for it. So it is only what UC-4 says: the
          // difference, when the expense has no purpose or the balance has it.
          case EditTransaction():
            final difference = amount.minor.abs() - old;
            final expected = switch (isEveryday) {
              _ when !isCounted => 0,
              true => isInBalance ? 0 : difference,
              false => isInBalance ? -difference : 0,
            };
            expect(more, expected, reason: 'everyday\n$said');
            if (more != 0) checked.add('everyday, edited $isInBalance');

          // Without a number. A transfer stays one.
          case Unassign():
            final stays = says(texts.assignCancelStays);
            expect(stays, otherSide == null, reason: said);
            expect(
              more,
              stays && isCounted ? old : 0,
              reason: 'everyday\n$said',
            );
            if (more != 0) checked.add('everyday, cancelled');

          // It was everyday spending already. Out of the balance it is none.
          case _ when isEveryday:
            expect(
              more,
              isCounted && !isInBalance ? -old : 0,
              reason: 'everyday\n$said',
            );
            if (more != 0) checked.add('everyday, deleted');

          case _:
            expect(
              saidEveryday,
              more == 0 ? null : texts.effectEveryday(text(more)),
              reason: said,
            );
            if (more != 0) checked.add(everyday);
            if (onCard != null &&
                !isCounted &&
                transaction.occurredOn.compareTo(start) >= 0) {
              checked.add('everyday, before the first balance');
            }
        }

        final unsaid = {
          for (final label in became.keys)
            if (was[label] != became[label] && !shown.containsKey(label)) label,
        };

        // Without a number. Of a small reserve the period may have got nothing.
        if (saysReserve && (isRich || unsaid.isNotEmpty)) {
          expect(unsaid, {texts.breakdownReserve}, reason: said);
          checked.add(texts.entryClosedReserve);
        } else {
          expect(unsaid, isEmpty, reason: '$was\n$became\n$said');
        }
      }
    });
  }

  testWidgets('#129 an earlier balance from another device makes an old '
      'expense count', (tester) async {
    final phone = await CaptureHarness.start();
    addTearDown(() => tester.pumpWidget(const SizedBox()));
    final data = phone.session.data;
    final card = await phone.card;
    Future<int> spent() async =>
        (await data.feed.first).view!.current.everydaySpent!.minor;

    await data.submit(
      RecordTransaction(
        data.newCommandId(),
        accountId: card,
        amount: Money(-3000, eur),
        occurredAt: phone.now.subtract(const Duration(days: 1)),
        intent: EntryIntent.review,
        assignment: const LargeOther(),
      ),
    );
    final transaction = (await data.transactions.first).single;
    await tester.pumpWidget(
      VektorApp(
        locale: const Locale('en'),
        themeMode: ThemeMode.light,
        home: DeleteTransactionScreen(
          data: data,
          currency: eur,
          timeZone: _timeZone,
          transaction: transaction,
        ),
      ),
    );

    Future<void> waitFor(Finder finder) => until(() async {
      await tester.pump(const Duration(milliseconds: 10));

      return finder.evaluate().isNotEmpty;
    });
    await waitFor(find.text(texts.transactionEffect));
    expect(find.textContaining(everyday), findsNothing);

    await phone.other.command(
      RecordBalance(
        data.newCommandId(),
        accountId: card,
        amount: Money(110000, eur),
        kind: BalanceKind.available,
        at: phone.now.subtract(const Duration(days: 2)),
      ),
    );
    await waitFor(find.textContaining(everyday));

    final was = await spent();
    await data.submit(
      DeleteTransaction(data.newCommandId(), transactionId: transaction.id),
    );
    expect(await spent() - was, 3000);
  });

  test('S-26f each of the numbers was compared, and a refusal', () {
    expect(checked, {
      'Card',
      'Pillow',
      'Trip',
      'Bike',
      texts.savingsCushion,
      texts.breakdownReserve,
      texts.effectLineLeft,
      texts.effectSpent('Birthday'),
      texts.entryClosedReserve,
      texts.savingsUsedFirst,
      everyday,
      'everyday, edited true',
      'everyday, edited false',
      'everyday, cancelled',
      'everyday, deleted',
      'everyday, before the first balance',
    });
  });
}
