import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart' hide Skip;
// What the app shows before a payout is confirmed. It has nothing of Flutter.
// ignore_for_file: depend_on_referenced_packages
import 'package:vektor_app/src/local/account.dart' show Account;
import 'package:vektor_app/src/local/account_transaction.dart';
import 'package:vektor_app/src/local/item_mark.dart';
import 'package:vektor_app/src/local/plan_row.dart';
import 'package:vektor_app/src/local/savings_event.dart';
import 'package:vektor_app/src/local/time_zone.dart';
import 'package:vektor_app/src/local/transfer.dart';
import 'package:vektor_app/src/ui/payout/payout_plan.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/engine/period_closing.dart'
    show PeriodClosing;
import 'package:vektor_server/src/engine/state_loader.dart';
import 'package:vektor_server/src/engine/user_state.dart' show UserState;
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

typedef Json = Map<String, Object?>;

/// The app counts the new period itself before the payout is confirmed. Here it
/// gets the rows and the feed of the real server, sends what the user chose on
/// random plans, and has to come to the same numbers.
void main() {
  final seen = <CanSpendTermKind>{};
  late AuthHarness server;
  late String token;
  final zero = Money(0, currencies['EUR']!);
  Money euros(num amount) => Money((amount * 100).round(), zero.currency);

  Future<Reply> command(String type, Json payload) =>
      server.command(token, type, payload);

  Future<Json> send(String type, Json payload) async {
    final reply = await command(type, payload);
    expect(reply.status, 200, reason: '$type $payload ${reply.json}');

    return (reply.json!['result'] as Json?) ?? const {};
  }

  void go(LocalDate day, int hour) => server.clock.advance(
    DateTime.utc(
      day.year,
      day.month,
      day.day,
      hour,
    ).difference(server.clock.now()),
  );

  LocalDate today() {
    final now = server.clock.now().add(const Duration(hours: 1));

    return LocalDate(now.year, now.month, now.day);
  }

  LocalDate later(LocalDate date, int days) {
    final to = DateTime.utc(date.year, date.month, date.day + days);

    return LocalDate(to.year, to.month, to.day);
  }

  Future<String> account(String type, num balance) async =>
      (await send('createAccount', {
            'name': type,
            'type': type,
            'currencyRole': 'primary',
            'balance': euros(balance).toJson(),
          }))['accountId']!
          as String;

  Future<String> add(PlanItemData data) async =>
      (await send('addPlanItem', {
            'kind': data.type,
            'data': data.toJson(),
            'effectiveFrom': '${today()}',
          }))['itemId']!
          as String;

  Future<UserState> load() async {
    final [[id]] = await server.rows('SELECT id::text FROM users');

    return SyncStore(server.db).snapshot(
      UserId(id! as String),
      (db) async => (await StateLoader.load(db))!,
    );
  }

  /// The replica of a device that has just signed in.
  Future<(FeedView, PayoutPlan Function(LocalDate, LocalDate, String?))>
  read() async {
    final rows = <String, List<Json>>{};
    FeedView? feed;

    for (var since = 0; feed == null;) {
      final reply = await server.sync(
        token,
        since: since,
        feedFor: '${today()}',
      );
      final batch = SyncBatch.fromJson(reply.json);
      since = batch.rev;
      feed = batch.feed;

      for (final Change(:entity, :row) in batch.changes) {
        if (row != null) (rows[entity] ??= []).add(row);
      }
    }
    _expectSum(feed);

    List<T> of<T>(String entity, T Function(Json) read) => [
      for (final row in rows[entity] ?? const <Json>[]) read(row),
    ];

    return (
      feed,
      (LocalDate expected, LocalDate actual, String? inflowId) => PayoutPlan(
        feed: feed!,
        items: planItemsOf(of('plan_versions', readPlanVersion)),
        accounts: [
          for (final account in of('accounts', Account.fromJson))
            if (!account.isArchived) account,
        ],
        inflowId: inflowId,
        marks: of('item_marks', readItemMark),
        transfers: of('transfers', readTransfer),
        savingsEvents: of('savings_events', readSavingsEvent),
        timeZone: 'Europe/Berlin',
        transactions: [
          for (final (:transaction, :mergedInto, :isGone) in of(
            'transactions',
            readTransaction,
          ))
            if (!isGone && mergedInto == null) transaction,
        ],
        expected: expected,
        actual: actual,
      ),
    );
  }

  setUpAll(loadTimeZones);

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'modules': ['debts'],
    });
  });

  for (var seed = 1; seed <= 12; seed++) {
    test('S-10 the app shows what the server will count (seed $seed)', () async {
      final random = Random(seed);
      bool chance(int percent) => random.nextInt(100) < percent;
      T pick<T>(List<T> all) => all[random.nextInt(all.length)];

      final card = await account('everyday', 3000);
      final savings = await account('savings', 9000);
      await add(IncomeSchedule(day: 15, accountId: card));
      await add(
        ExpectedIncome(
          usual: IncomeAmount(euros(2400)),
          cautious: IncomeAmount(euros(1800)),
        ),
      );
      final food = await add(EverydaySpending(euros(500)));
      final hasLine = chance(80);
      if (hasLine) await add(PeopleLine(euros(200)));
      await add(
        Cushion(accountId: savings, size: euros(400), contribution: euros(120)),
      );
      final pots = <SavingsTarget>[
        SavingsTarget.cushion,
        for (final (target, contribution, date) in [
          (5000, 300, null),
          // The last contribution is a part.
          (500, 180, null),
          (900, null, LocalDate(2027, 4, 20)),
        ])
          SavingsTarget.goal(
            await add(
              Goal(
                name: 'Goal $target',
                accountId: savings,
                kind: date == null ? GoalKind.asap : GoalKind.byDate,
                target: euros(target),
                date: date,
                contribution: contribution == null ? null : euros(contribution),
              ),
            ),
          ),
      ];

      for (var i = 0; i < 4; i++) {
        await add(
          MandatoryPayment(
            name: 'Payment $i',
            amount: euros(40 + (1 << i)),
            frequency: EveryPeriod(1 + random.nextInt(31)),
            accountId: card,
          ),
        );
      }

      for (var i = 0; i < 6; i++) {
        await add(
          YearlyEvent(
            name: 'Event $i',
            date: LocalDate(2027, 1 + i, 1 + random.nextInt(28)),
            amount: euros(20 + (1 << i)),
            repeats: false,
          ),
        );
      }

      if (chance(70)) {
        await add(
          Priorities(
            [
              PriorityRef.payments,
              PriorityRef.everyday,
              PriorityRef.events,
              PriorityRef.line,
              for (final SavingsTarget(:itemId) in pots)
                itemId == null ? PriorityRef.cushion : PriorityRef.goal(itemId),
            ]..shuffle(random),
          ),
        );
      }

      final people = [
        for (final name in ['Robin', 'Kim'])
          (await send('saveCounterparty', {'name': name}))['counterpartyId']!
              as String,
      ];

      await send('updateSettings', {'setupStep': 'done'});

      final taken = <String>[];
      final gifts = <(String, List<Split>)>[];

      Future<String> record(num amount, {Assignment? as, String? from}) async {
        server.clock.advance(const Duration(minutes: 1));
        final result = await send('recordTransaction', {
          'accountId': from ?? card,
          'amount': euros(amount).toJson(),
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': as == null ? 'everyday' : 'review',
        });
        final [[id]] = await server.rows(
          'SELECT id::text FROM transactions ORDER BY rev DESC LIMIT 1',
        );
        expect(result, isNotNull);
        if (as != null) {
          await send('assign', {
            'transactionId': id,
            'assignment': as.toJson(),
          });
        }

        return id! as String;
      }

      /// Some of it is refused: the item is settled, or not in the period.
      Future<void> live() async {
        if (chance(60)) await record(-(1 + random.nextInt(120)));

        if (chance(40)) {
          await record(
            -(1 + random.nextInt(250)),
            as: const PeopleUnexpected(),
          );
        }

        if (chance(40)) {
          await send('recordDebt', {
            'counterpartyId': pick(people),
            'kind': pick(DebtKind.values).name,
            'amount': euros(1 + random.nextInt(300)).toJson(),
            'date': '${today()}',
            if (chance(80))
              'expectedDate': '${later(today(), random.nextInt(60))}',
            if (chance(50)) 'accountId': card,
          });
        }

        for (var i = 0; i < 2; i++) {
          if (!chance(50)) continue;

          final amounts = [
            for (final pot in [...pots]..shuffle(random))
              Split(pot, euros(1 + random.nextInt(400))),
          ].take(1 + random.nextInt(2)).toList();
          await record(
            amounts.fold(0, (sum, split) => sum - split.amount.minor ~/ 100),
            as: ToSavings(amounts),
          );
        }

        // A gift, and another answer about one of them. The money of an earlier
        // one can be spent by now.
        if (chance(35)) {
          final pot = Split(pick(pots), euros(1 + random.nextInt(400)));
          final id = await record(
            pot.amount.minor ~/ 100,
            from: savings,
            as: ToSavings([pot], from: MoneyOrigin.outside),
          );
          gifts.add((id, [pot]));
        }

        if (gifts.isNotEmpty && chance(40)) {
          final (id, splits) = pick(gifts);
          await command('assign', {
            'transactionId': id,
            'assignment': ToSavings(
              splits,
              from: pick(MoneyOrigin.values),
            ).toJson(),
          });
        }

        // A purchase takes what is there, the rest is a large expense.
        if (chance(35)) {
          final pot = pick(pots);
          final id = await record(
            -(1 + random.nextInt(500)),
            from: savings,
            as: switch (pot.itemId) {
              final id? => FromGoal(id),
              _ => const FromCushion('A repair'),
            },
          );
          taken.add(id);
        }

        if (taken.isNotEmpty && chance(30)) {
          final id = taken.removeAt(random.nextInt(taken.length));
          await command('cancelWithdrawal', {'transactionId': id});
        }

        if (chance(10)) {
          final view = pick((await read()).$1.savings);

          if (view.target.itemId case final id?) {
            if (view.accumulated.minor > 0) {
              await record(
                -(view.accumulated.minor ~/ 100 + 1),
                from: savings,
                as: FromGoal(id),
              );
            }
            await send('archiveGoal', {'goalId': id});
            pots.remove(view.target);
          }
        }

        final feed = (await read()).$1;
        // Each kind of money that is kept has to be met with.
        seen.addAll(feed.canSpend.terms.map((term) => term.kind));

        for (final PaymentView(:itemId, :occurrence) in feed.current.payments) {
          if (!chance(25)) continue;

          await command('markPayment', {
            'itemId': itemId,
            'occurrence': '$occurrence',
            'mark': pick(['paid', 'skipped', 'outside', 'unpaid']),
          });
        }

        final [[period]] = await server.rows(
          "SELECT id::text FROM periods WHERE status = 'open'",
        );
        final items = [
          ItemRef(food),
          for (final pot in pots)
            if (pot.itemId case final id?) ItemRef(id),
          for (final CanSpendTerm(:items) in feed.canSpend.terms)
            for (final CanSpendItem(:id, :occurrence) in items)
              ItemRef(id, occurrence),
        ];

        for (var i = 0; i < 2; i++) {
          if (!chance(50)) continue;

          await command('setDeviation', {
            'periodId': period,
            'item': pick(items).toJson(),
            'change': pick<DeviationChange>([
              const Skip(),
              SetAmount(euros(random.nextInt(500))),
              ExtraContribution(euros(1 + random.nextInt(100))),
              MoveDate(later(today(), random.nextInt(40))),
            ]).toJson(),
          });
        }
      }

      var expected = LocalDate(2027, 1, 15);

      for (var i = 0; i < 6; i++) {
        final isMissed = chance(15);
        final start = (await load()).openPeriod!.start;
        final day = isMissed
            ? expected
            : later(expected, random.nextInt(17) - 7);
        final actual = day.compareTo(start) < 0 ? start : day;

        if (later(today(), 4) case final middle
            when middle.compareTo(actual) < 0) {
          go(middle, 8);
          await live();
        }

        if (today().compareTo(actual) < 0) go(actual, 9);

        final received = isMissed ? 0 : 200 + random.nextInt(3000);
        final inflow = isMissed ? null : await record(received);
        // On the day of the salary, before it is confirmed.
        await live();

        if (chance(50)) {
          go(later(actual, 1 + random.nextInt(4)), 9);
          await live();
        }

        final when = 'payout of $expected, seed $seed';
        final (feed, planOf) = await read();
        final plan = planOf(expected, actual, inflow);
        final closing = PeriodClosing(await load(), (
          expected: expected,
          actual: actual,
        ));
        String open(ItemRef ref, Money amount, bool canBeCarried) =>
            '${ref.itemId} ${ref.occurrence} ${amount.minor} $canBeCarried';
        expect(
          [
            for (final item in plan.openItems)
              open(item.ref, item.amount, item.canBeCarried),
          ],
          unorderedEquals([
            if (feed.current.kind == PeriodKind.regular)
              for (final item in closing.openItems())
                open(item.ref, item.amount, item.canBeCarried),
          ]),
          reason: 'open items, $when',
        );
        expect(
          plan.toReserve,
          feed.current.kind == PeriodKind.regular
              ? closing.reserve?.lineLeft ?? zero
              : zero,
          reason: 'to the reserve, $when',
        );

        final marks = {
          for (final item in plan.openItems)
            if (chance(70))
              item.ref: pick([
                ClosingMarkKind.skipped,
                if (item.canBeCarried) ClosingMarkKind.carried,
                if (item.ref.occurrence != null) ClosingMarkKind.outside,
              ]),
        };
        AllocationView count(Map<ItemRef, Money> edited) => plan.allocation(
          euros(received),
          carried: {
            for (final MapEntry(key: ref, value: mark) in marks.entries)
              if (mark == ClosingMarkKind.carried) ref,
          },
          edited: edited,
        )!;
        final isEdited = chance(60);
        final edited = {
          for (final PayoutDeduction(:items) in count(const {}).deductions)
            for (final CanSpendItem(:id, :occurrence, :amount) in items)
              if (isEdited && chance(35))
                ItemRef(id, occurrence): Money(
                  random.nextInt(2 - 2 * amount.minor),
                  zero.currency,
                ),
        };
        final shown = count(edited);
        final cuts = chance(50) ? shown.cuts : const <AllocationCut>[];
        final rooms = {
          if (shown.free.minor > 0)
            for (final view in feed.savings)
              if (view.target == SavingsTarget.cushion
                      ? shown.free
                      : plan.roomOf(view, shown)
                  case final room when room.minor > 0)
                view.target: room.minor < shown.free.minor ? room : shown.free,
        };
        final target = rooms.isEmpty || chance(25)
            ? null
            : pick([...rooms.keys]);

        Future<Reply> confirm(Money? surplus) => command('confirmPayout', {
          'expectedDate': '$expected',
          'actualDate': '$actual',
          'amount': euros(received).toJson(),
          'noPayout': isMissed,
          'transactionId': ?inflow,
          'closingMarks': [
            for (final MapEntry(key: ref, value: mark) in marks.entries)
              ClosingMark(ref, mark).toJson(),
          ],
          'deviations': [
            for (final MapEntry(key: ref, value: amount) in {
              ...edited,
              for (final AllocationCut(:item, :to) in cuts) item: to,
            }.entries)
              {'item': ref.toJson(), 'change': SetAmount(amount).toJson()},
          ],
          if (surplus != null) 'surplusTo': Split(target!, surplus).toJson(),
        });

        final surplus = target == null
            ? null
            : chance(60)
            ? rooms[target]!
            : Money(1 + random.nextInt(rooms[target]!.minor), zero.currency);

        if (target != null) {
          // The most that it can take is not less than the server takes.
          final more = await confirm(
            Money(rooms[target]!.minor + 1, zero.currency),
          );
          expect(
            more.json?['params'],
            {'field': 'payload.surplusTo.amount'},
            reason:
                'too much for ${target.itemId}, $when ${more.json}\n${jsonEncode(shown)}\n${jsonEncode([for (final v in feed.savings) v.toJson()])}',
          );
        }

        final reply = await confirm(surplus);
        expect(
          reply.status,
          200,
          reason: '$when, $target $surplus ${reply.json}',
        );

        final (opened, _) = await read();
        final counted = opened.current.allocation!;
        final after = cuts.isEmpty
            ? shown
            : count({
                ...edited,
                for (final AllocationCut(:item, :to) in cuts) item: to,
              });
        num roomOf(SavingsView view) =>
            max(0, (view.size - view.accumulated - view.left).minor);
        for (final view in feed.savings) {
          if (view.target == SavingsTarget.cushion || view.target == target) {
            continue;
          }

          expect(
            max(0, plan.roomOf(view, after).minor),
            roomOf(opened.savings.singleWhere((v) => v.target == view.target)),
            reason: 'room of ${view.itemId}, $when',
          );
        }

        String cutsOf(AllocationView view) =>
            jsonEncode([for (final cut in view.cuts) cut.toJson()]);
        // The app does not offer to cut what the user has entered.
        if (edited.isEmpty && cuts.isEmpty && surplus == null) {
          expect(cutsOf(counted), cutsOf(after), reason: 'cuts, $when');
        }
        expect(
          counted.free,
          after.free - (surplus ?? zero),
          reason:
              'not allocated, $when\nthe app: ${jsonEncode(after)}'
              '\nthe server: ${jsonEncode(counted)}',
        );

        expected = LocalDate(
          expected.year + expected.month ~/ 12,
          expected.month % 12 + 1,
          15,
        );
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  test('S-9 all the terms of "can spend" were met with', () {
    expect(seen, CanSpendTermKind.values.toSet());
  });
}

/// What the user can check on the screen: the lines add up to the terms, the
/// terms to "can spend", and each line is what the other screens show.
void _expectSum(FeedView feed) {
  final FeedView(:current, :canSpend, :savings) = feed;
  Map<String, int> itemsOf(CanSpendTermKind kind) => {
    for (final term in canSpend.terms)
      if (term.kind == kind)
        for (final CanSpendItem(:id, :occurrence, :amount) in term.items)
          '$id $occurrence': amount.minor,
  };
  var total = 0;

  for (final CanSpendTerm(:kind, :amount, :items) in canSpend.terms) {
    expect(
      items.fold(0, (sum, item) => sum + item.amount.minor),
      amount.minor,
      reason: '$kind',
    );
    total += amount.minor;
  }

  expect(canSpend.untilPayout.minor, total);
  expect(
    canSpend.terms.map((term) => term.kind).toSet(),
    hasLength(canSpend.terms.length),
  );
  final balances = {
    for (final balance in current.balances)
      '${balance.accountId} null': balance.available.minor,
  };

  for (final MapEntry(key: id, value: amount) in itemsOf(
    CanSpendTermKind.balances,
  ).entries) {
    expect(amount, balances[id]);
  }

  expect(itemsOf(CanSpendTermKind.contributions), {
    for (final view in savings)
      if (view.left.minor > 0) '${view.itemId} null': -view.left.minor,
  });
  expect(itemsOf(CanSpendTermKind.reserve).values, [
    if (current.reserve case ReserveView(:final amount) when amount.minor > 0)
      -amount.minor,
  ]);
  expect(itemsOf(CanSpendTermKind.line).values, [
    if (current.reserve case ReserveView(line: _?, :final lineLeft))
      -lineLeft.minor,
  ]);
  final owed = itemsOf(CanSpendTermKind.debts);

  for (final DebtView(:counterpartyId, :parts) in feed.debts) {
    final open = {
      for (final DebtPart(:expectedDate, :amount) in parts)
        '$counterpartyId $expectedDate': amount.minor,
    };
    owed.removeWhere((ref, amount) => open[ref] == amount && amount < 0);
  }

  expect(owed, isEmpty);
  final unpaid = {
    for (final PaymentView(:itemId, :occurrence, :amount, :mark)
        in current.payments)
      if (mark == PaymentMark.unpaid) '$itemId $occurrence': -amount.minor,
  };

  for (final MapEntry(key: ref, value: amount) in itemsOf(
    CanSpendTermKind.payments,
  ).entries) {
    expect(amount, unpaid[ref]);
  }
}
