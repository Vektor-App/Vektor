import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _bank = 'com.example.bank';
const _threshold = 20000;
const _day = '2026-12-24';

typedef Json = Map<String, Object?>;

/// Amounts are in cents, as in the database.
Json _money(int minor) => {'minor': minor, 'currency': 'EUR'};

int _sum(Iterable<int> amounts) => amounts.fold(0, (sum, each) => sum + each);

/// What the money was for, as only the user knows.
enum _Kind { everyday, large, income, payment, transfer }

/// The hour of what does not happen on this day.
const _never = 99;

/// What has really happened. The bank knows all of it, the app only what it was
/// told.
class _Operation {
  _Operation(this.account, this.kind, this.amount, this.hour, this.postedAt);

  final String account;
  final _Kind kind;
  final int amount;
  final int hour;

  /// Later than [hour] for a hold, [_never] when it is still open.
  final int postedAt;

  bool get isHold => postedAt > hour;
}

/// One message or entry about an operation. The user can be wrong.
class _Told {
  _Told(
    this.id,
    this.of,
    this.account,
    this.amount,
    this.hour, {
    this.key,
    this.isSecondPhone = false,
  });

  final String id;
  final _Operation of;
  String account;
  int amount;
  int hour;

  /// Of a notification.
  final String? key;
  final bool isSecondPhone;
  bool isGone = false;
  bool isMerged = false;

  bool get isEntered => key == null;

  bool get isRight =>
      account == of.account && amount == of.amount && hour == of.hour;
}

class _Balance {
  _Balance(this.id, this.account, this.hour, {required this.isPosted});

  final String id;
  final String account;
  final int hour;
  final bool isPosted;

  bool has(_Operation operation) =>
      (isPosted ? operation.postedAt : operation.hour) <= hour;
}

/// What the balance of an account does not explain is always what is left of the
/// difference after everything that came late, see UC-18 and the spec "Account
/// balance", item 7.
void main() {
  late AuthHarness server;
  late String token;
  late String secondPhone;

  /// What has been done, for a test that fails.
  final steps = <String>[];

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(
      reply.status,
      200,
      reason: '$type $payload ${reply.json}\n${steps.join('\n')}',
    );

    return reply.json!['result'];
  }

  Future<String> createAccount(String name, {String type = 'everyday'}) async {
    final result = await send('createAccount', {
      'name': name,
      'type': type,
      'currencyRole': 'primary',
      'balance': _money(100000),
    });

    return (result! as Json)['accountId']! as String;
  }

  setUp(() async {
    steps.clear();
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    secondPhone = await server.token('anna', _password, deviceId: deviceB);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Etc/UTC',
      'thresholds': {'primary': _money(_threshold)},
    });
  });

  String moment(int hour) => '${_day}T${'$hour'.padLeft(2, '0')}:00:00.000Z';

  Future<String> enter(
    String account,
    int amount,
    int hour, {
    Json? assignment,
    String? other,
  }) async {
    final result = await send('recordTransaction', {
      'accountId': account,
      'amount': _money(amount),
      'occurredAt': moment(hour),
      'intent': 'everyday',
      'assignment': ?assignment,
      'otherAccountId': ?other,
    });

    return (result! as Json)['transactionId']! as String;
  }

  Future<String> notify(
    int amount,
    int hour, {
    required String key,
    bool isHold = false,
    String? by,
  }) async {
    final ref = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': key,
      'package': _bank,
      'postedAt': moment(hour),
      'parsed': {
        'amount': _money(amount),
        'isHold': isHold,
        'balanceKind': 'available',
      },
    }, by: by);
    final [[id]] = await server.rows(
      "SELECT id::text FROM transactions WHERE source_ref = '$ref'",
    );

    return id! as String;
  }

  /// Returns the id of the balance.
  Future<String> balance(
    String account,
    int amount,
    int hour, {
    bool isPosted = false,
  }) async {
    await send('recordBalance', {
      'accountId': account,
      'amount': _money(amount),
      'kind': isPosted ? 'posted' : 'available',
      'at': moment(hour),
    });
    final [[id]] = await server.rows(
      "SELECT id::text FROM balance_snapshots WHERE account_id = '$account' "
      'ORDER BY rev DESC LIMIT 1',
    );

    return id! as String;
  }

  /// What is left of the unknown ones of the balance, in the order they came.
  Future<List<(String, int)>> unknownOf(String balanceId) async => [
    for (final [id, left] in await server.rows('''
      SELECT id::text, remaining FROM transactions
      WHERE discrepancy_of_snapshot = '$balanceId' ORDER BY recorded_rev
    '''))
      (id! as String, left! as int),
  ];

  for (var seed = 0; seed < 60; seed++) {
    test('all that was told and answered is what happened, seed $seed', () async {
      final random = Random(seed);
      T pick<T>(List<T> of) => of[random.nextInt(of.length)];
      bool isOnceIn(int times) => random.nextInt(times) == 0;

      final card = await createAccount('Card');
      final second = await createAccount('Second');
      final savings = await createAccount('Savings', type: 'savings');
      await send('updateSettings', {'setupStep': 'done'});
      await send('addPlanItem', {
        'kind': 'incomeSchedule',
        'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
        'effectiveFrom': _day,
      });
      final item = await send('addPlanItem', {
        'kind': 'mandatoryPayment',
        'data': {
          'type': 'mandatoryPayment',
          'name': 'Rent',
          'amount': _money(30000),
          'frequency': {'type': 'everyPeriod', 'day': 26},
          'accountId': card,
        },
        'effectiveFrom': _day,
      });

      for (final phone in [token, secondPhone]) {
        await send('saveNotificationSource', {
          'package': _bank,
          'appLabel': 'Bank',
          'accountId': card,
          'silenceDays': 3,
          'warningHidden': false,
        }, by: phone);
      }

      server.clock.advance(const Duration(hours: 22));

      // The unknown one is explained in parts, with more than one answer.
      final isInParts = seed % 4 == 3;

      // What happened. No two amounts are equal.
      _Operation happened(int i, _Kind kind, String account) {
        final minor = switch (kind) {
          _Kind.everyday => -(4000 + random.nextInt(9) * 4000 + 101 * i),
          _Kind.large ||
          _Kind.transfer => -(21000 + random.nextInt(4) * 5000 + 103 * i),
          _Kind.income => 21000 + random.nextInt(4) * 5000 + 107 * i,
          _Kind.payment => -30000,
        };
        final isMissed = isInParts && [0, 1, 2, 4].contains(i);
        final hour = isInParts && account == card
            ? isMissed
                  ? 8 + random.nextInt(6)
                  : 15 + random.nextInt(4)
            : 8 + random.nextInt(11);
        final isHold = account == card && !isMissed && isOnceIn(3);

        return _Operation(
          account,
          kind,
          minor,
          hour,
          isHold
              ? isOnceIn(3)
                    ? _never
                    : hour + 1 + random.nextInt(3)
              : hour,
        );
      }

      final operations = [
        for (final (i, kind) in [
          _Kind.everyday,
          _Kind.everyday,
          _Kind.large,
          pick([_Kind.large, _Kind.income]),
          _Kind.payment,
          _Kind.transfer,
        ].indexed)
          happened(i, kind, card),
        happened(6, _Kind.everyday, second),
        happened(7, _Kind.large, second),
      ];
      final told = <_Told>[];
      final balances = <_Balance>[];

      /// The unknown ones that the user has called an operation, or a part of
      /// several ones when it is null.
      final confirmed = <String, _Operation?>{};

      Iterable<_Told> toldOf(_Operation operation) =>
          told.where((each) => !each.isGone && each.of == operation);
      int atBank(String account, int hour, {bool isPosted = false}) =>
          100000 +
          _sum([
            for (final operation in operations)
              if (operation.account == account &&
                  (isPosted ? operation.postedAt : operation.hour) <= hour)
                operation.amount,
          ]);

      /// The balance that has shown [operation] to the app.
      _Balance? shownBy(_Operation operation) => balances
          .where((b) => b.account == operation.account && b.has(operation))
          .firstOrNull;

      Future<FeedView> feed() async {
        final today = '${server.clock.now()}'.substring(0, 10);

        return SyncBatch.fromJson(
          (await server.sync(token, feedFor: today)).json,
        ).feed!;
      }

      Future<int> inApp(String account) async => (await feed()).current.balances
          .firstWhere((balance) => balance.accountId == account)
          .available
          .minor;

      Future<List<(String, String, String)>> pairs() async => [
        for (final [id, later, first] in await server.rows('''
          SELECT id::text, transaction_id::text, other_transaction_id::text
          FROM review_items WHERE kind = 'duplicate' AND status = 'waiting'
          ORDER BY rev
        '''))
          (id! as String, later! as String, first! as String),
      ];

      Future<List<_Told>> notCounted() async => [
        for (final (_, later, _) in await pairs())
          told.firstWhere((each) => each.id == later),
      ];

      /// The entries of the user that can be corrected.
      Future<List<_Told>> correctable() async {
        final waiting = await notCounted();
        final joined = {
          for (final row in await server.rows(
            'SELECT merged_into::text FROM transactions '
            'WHERE merged_into IS NOT NULL',
          ))
            row.single,
        };

        return [
          for (final each in told)
            if (each.isEntered &&
                !each.isGone &&
                !each.isMerged &&
                each.of.kind != _Kind.payment &&
                each.of.kind != _Kind.transfer &&
                !waiting.contains(each) &&
                !joined.contains(each.id))
              each,
        ];
      }

      Future<void> markEveryday(String id) async {
        final [[itemId]] = await server.rows(
          "SELECT id::text FROM review_items WHERE transaction_id = '$id' "
          "AND status = 'waiting' AND kind <> 'duplicate'",
        );
        await send('markEveryday', {'reviewItemId': itemId});
      }

      Future<void> label(String id, _Kind kind) => switch (kind) {
        _Kind.payment => send('markPayment', {
          'itemId': (item! as Json)['itemId'],
          'occurrence': '2026-12-26',
          'mark': 'paid',
          'transactionId': id,
        }),
        _ => send('assign', {
          'transactionId': id,
          'assignment': {
            'type': switch (kind) {
              _Kind.large => 'largeOther',
              _Kind.income => 'otherIncome',
              _ => 'ownTransfer',
            },
          },
          'otherAccountId': ?(kind == _Kind.transfer ? savings : null),
        }),
      };

      Future<void> post(_Told hold) async {
        final id = await notify(
          hold.amount,
          hold.of.postedAt,
          key: hold.key!,
          by: hold.isSecondPhone ? secondPhone : null,
        );
        final [[isMerged]] = await server.rows(
          "SELECT merged_into IS NOT NULL FROM transactions WHERE id = '$id'",
        );
        told.add(
          _Told(
            id,
            hold.of,
            card,
            hold.amount,
            hold.hour,
            key: hold.key,
            isSecondPhone: hold.isSecondPhone,
          )..isMerged = isMerged! as bool,
        );
        steps.add('posting $id of ${hold.id} at ${hold.of.postedAt}');
      }

      bool hasPosting(_Told hold) => told.any(
        (each) => each != hold && each.key == hold.key && !each.isGone,
      );

      Future<void> catchIt(
        _Operation operation, {
        required bool isSecond,
      }) async {
        final key = server.random.uuid().replaceAll('-', '') * 2;
        final id = await notify(
          operation.amount,
          operation.hour,
          key: key,
          isHold: operation.isHold,
          by: isSecond ? secondPhone : null,
        );
        final hold = _Told(
          id,
          operation,
          card,
          operation.amount,
          operation.hour,
          key: key,
          isSecondPhone: isSecond,
        );
        told.add(hold);
        steps.add(
          'notified $id ${operation.amount} at ${operation.hour} '
          'hold ${operation.isHold} second $isSecond',
        );

        // STATE.md, after phase 54: a posting must not come after a posted balance
        // that has it.
        if (operation.isHold &&
            balances.any((b) => b.isPosted && b.hour >= operation.postedAt)) {
          await post(hold);
        }
      }

      Future<void> enterIt(
        _Operation operation, {
        bool canBeWrong = true,
      }) async {
        var (account, minor, hour) = (
          operation.account,
          operation.amount,
          operation.hour,
        );
        final isWrong =
            canBeWrong &&
            isOnceIn(2) &&
            operation.kind != _Kind.payment &&
            operation.kind != _Kind.transfer &&
            !confirmed.containsValue(operation);

        if (isWrong) {
          switch (random.nextInt(3)) {
            case 0:
              account = account == card ? second : card;
            case 1:
              hour = 8 + random.nextInt(11);
            default:
              // As if it was with another one, or was the other one.
              final other = pick(operations).amount;
              minor = other.sign == minor.sign
                  ? pick([minor + other, other])
                  : minor + minor.sign * 7000;
          }
        }

        final id = await enter(
          account,
          minor,
          hour,
          assignment: switch (operation.kind) {
            _Kind.large => {'type': 'largeOther'},
            _Kind.income => {'type': 'otherIncome'},
            _Kind.transfer => {'type': 'ownTransfer'},
            _ => null,
          },
          other: operation.kind == _Kind.transfer ? savings : null,
        );
        told.add(_Told(id, operation, account, minor, hour));
        steps.add(
          'entered $id $minor at $hour on ${account == card ? 'card' : 'second'}'
          ' of ${operation.kind.name} ${operation.amount} at ${operation.hour}',
        );

        // STATE.md, after phase 54: that it was a hold must not come after a balance
        // that follows a posted one without it.
        if (operation.isHold &&
            toldOf(operation).every((each) => each.isEntered) &&
            balances.any((b) => b.isPosted && b.hour >= operation.hour)) {
          await catchIt(operation, isSecond: false);
        }
      }

      Future<void> tell(_Operation operation, {bool canBeWrong = true}) =>
          operation.account == card &&
              random.nextBool() &&
              toldOf(operation).every((each) => each.isEntered)
          ? catchIt(operation, isSecond: random.nextBool())
          : enterIt(operation, canBeWrong: canBeWrong);

      Future<void> edit(
        _Told each, {
        String? account,
        int? minor,
        int? hour,
      }) async {
        each
          ..account = account ?? each.account
          ..amount = minor ?? each.amount
          ..hour = hour ?? each.hour;
        await send('editTransaction', {
          'transactionId': each.id,
          'accountId': each.account,
          'amount': _money(each.amount),
          'time': '${'${each.hour}'.padLeft(2, '0')}:00',
        });
        steps.add(
          'corrected ${each.id} ${each.amount} at ${each.hour} on '
          '${each.account == card ? 'card' : 'second'}',
        );
      }

      Future<void> remove(_Told each) async {
        await send('deleteTransaction', {'transactionId': each.id});
        each.isGone = true;
        steps.add('deleted ${each.id}');
      }

      /// Entered while a phone has caught it too.
      bool isTwice(_Told each) =>
          toldOf(each.of).any((other) => other != each && !other.isEntered);

      Future<void> correct(_Told each) => isTwice(each)
          ? remove(each)
          : edit(
              each,
              account: each.of.account,
              minor: each.of.amount,
              hour: each.of.hour,
            );

      Future<void> answer((String, String, String) pair) async {
        final (itemId, laterId, firstId) = pair;
        final later = told.firstWhere((each) => each.id == laterId);
        final first = told.where((each) => each.id == firstId).firstOrNull;
        final bool isSame;

        if (first != null) {
          isSame = first.of == later.of;
        } else {
          // An unknown one of a balance.
          final [[balanceId]] = await server.rows(
            'SELECT discrepancy_of_snapshot::text FROM transactions '
            "WHERE id = '$firstId'",
          );
          isSame =
              confirmed[firstId] == later.of ||
              later.isRight && shownBy(later.of)?.id == balanceId;

          if (isSame) confirmed[firstId] = later.of;
        }

        await send('resolveDuplicate', {
          'reviewItemId': itemId,
          'decision': isSame ? 'merge' : 'different',
        });
        steps.add('$laterId is $firstId: $isSame');
        later.isMerged = isSame;
      }

      /// The unknown ones that wait, with their balance.
      Future<List<(String, int, String)>> unknown() async => [
        for (final [id, left, balanceId] in await server.rows('''
          SELECT t.id::text, t.remaining, t.discrepancy_of_snapshot::text
          FROM transactions t JOIN review_items r ON r.transaction_id = t.id
          WHERE r.kind = 'discrepancy' AND r.status = 'waiting' ORDER BY r.rev
        '''))
          (id! as String, left! as int, balanceId! as String),
      ];

      Future<void> confirm((String, int, String) one) async {
        final (id, left, balanceId) = one;
        final operation = operations
            .where(
              (each) =>
                  toldOf(each).isEmpty &&
                  !confirmed.containsValue(each) &&
                  each.amount == left &&
                  shownBy(each)?.id == balanceId,
            )
            .firstOrNull;
        final kind = operation?.kind ?? (left < 0 ? _Kind.large : _Kind.income);
        await (kind == _Kind.everyday ? markEveryday(id) : label(id, kind));
        confirmed[id] = operation;
        steps.add('unknown $id $left is ${kind.name} ${operation?.amount}');
      }

      Future<void> say(String account, int hour, {bool? asPosted}) async {
        final isPosted = asPosted ?? (account == card && isOnceIn(3));

        // STATE.md, after phase 54: that it was a hold must not come after a posted
        // balance that has it.
        for (final operation in operations) {
          if (isPosted &&
              operation.account == account &&
              operation.isHold &&
              operation.hour <= hour &&
              toldOf(operation).isNotEmpty &&
              toldOf(operation).every((each) => each.isEntered)) {
            await catchIt(operation, isSecond: false);
          }
        }

        // What a balance has calculated with is not calculated again. One that
        // waits as a possible duplicate counts once.
        final inPairs = {for (final (_, _, first) in await pairs()) first};

        for (final each in await correctable()) {
          if (each.account == account &&
              (!each.isRight || isTwice(each) && !inPairs.contains(each.id))) {
            await correct(each);
          }
        }

        for (final each in [...told]) {
          if (!each.isEntered &&
              each.of.isHold &&
              each.of.postedAt <= hour &&
              !hasPosting(each)) {
            await post(each);
          }
        }

        final last = balances.where((b) => b.account == account).lastOrNull;
        final minor = atBank(account, hour, isPosted: isPosted);
        final id = await balance(account, minor, hour, isPosted: isPosted);
        steps.add(
          'balance $id $minor at $hour on '
          '${account == card ? 'card' : 'second'} posted $isPosted',
        );
        if (last != null && last.hour > hour) return;

        balances.add(_Balance(id, account, hour, isPosted: isPosted));
      }

      Future<void> step() async {
        final untold = operations
            .where((each) => toldOf(each).isEmpty)
            .toList();
        final toldOnce = operations
            .where((each) => each.account == card && toldOf(each).length == 1)
            .toList();
        final canCorrect = await correctable();
        final wrong = canCorrect
            .where((each) => !each.isRight || isTwice(each))
            .toList();
        final right = canCorrect
            .where((each) => each.isRight && !confirmed.containsValue(each.of))
            .toList();
        final toAnswer = await pairs();
        final open = await unknown();
        final undoable = [
          for (final row in await server.rows('''
            SELECT id::text, assignment->>'type' FROM transactions
            WHERE discrepancy_of_snapshot IS NOT NULL
              AND assignment->>'type' IN ('largeOther', 'otherIncome')
          '''))
            (row[0]! as String, row[1]! as String),
        ];

        switch (random.nextInt(12)) {
          case 0 || 1 || 2 when untold.isNotEmpty:
            await tell(pick(untold));
          case 3 || 4 when toldOnce.isNotEmpty:
            final operation = pick(toldOnce);
            final one = toldOf(operation).single;
            await (one.isEntered
                ? catchIt(operation, isSecond: isOnceIn(2))
                : isOnceIn(2)
                ? enterIt(operation)
                : catchIt(operation, isSecond: !one.isSecondPhone));
          case 5 || 6 when toAnswer.isNotEmpty:
            await answer(pick(toAnswer));
          case 7 when wrong.isNotEmpty:
            await correct(pick(wrong));
          case 8 when right.isNotEmpty:
            await switch ((pick(right), random.nextInt(3))) {
              (final each, 0) => edit(
                each,
                account: each.account == card ? second : card,
              ),
              (final each, 1) => edit(each, hour: 8 + random.nextInt(11)),
              (final each, _) => edit(
                each,
                minor: each.amount + each.amount.sign * 9000,
              ),
            };
          case 9 || 10 when open.isNotEmpty:
            await confirm(pick(open));
          case 11 when undoable.isNotEmpty:
            final (id, type) = pick(undoable);
            await send('unassign', {
              'transactionId': id,
              'assignment': {'type': type},
            });
            confirmed.remove(id);
            steps.add('unassigned $id');
          default:
            if (untold.isNotEmpty) await tell(pick(untold));
        }
      }

      for (final (account, hour, isLater) in [
        (card, 11, false),
        (second, 13, false),
        (card, 14, false),
        (card, 12, true),
        (card, 17, false),
        (second, 16, false),
      ]) {
        if (hour == 11 && (isInParts || isOnceIn(2))) continue;

        for (var i = 0; i < 3 && (!isInParts || hour > 14 || isLater); i++) {
          await step();
        }

        await say(
          account,
          hour,
          asPosted: isInParts && hour == 14 ? false : null,
        );

        if (isInParts && hour == 14 && !isLater) {
          // One entry has the amount of three, so what is left is the payment.
          final [one, two, three, _, payment, ...] = operations;
          final minor = one.amount + two.amount + three.amount;
          final id = await enter(card, minor, one.hour);
          told.add(_Told(id, one, card, minor, one.hour));
          steps.add('entered $id $minor at ${one.hour} of ${one.amount}');
          Future<(String, int, String)> ofCard() async => (await unknown())
              .singleWhere((one) => one.$3 == balances.last.id);
          await confirm(await ofCard());
          expect(confirmed.values.last, payment, reason: steps.join('\n'));
          await correct(told.last);
          await confirm(await ofCard());
        }

        if (!isLater && !balances.last.isPosted) {
          expect(
            await inApp(account) -
                _sum([
                  for (final each in told)
                    if (!each.isGone &&
                        !each.isMerged &&
                        each.account == account &&
                        // The bank knows better when it was.
                        (isTwice(each) ? each.of.hour : each.hour) > hour &&
                        !(await notCounted()).contains(each))
                      each.amount,
                ]),
            atBank(account, hour),
            reason: steps.join('\n'),
          );
        }
      }

      for (var i = 0; i < 10; i++) {
        await step();
      }

      // The rest is told and answered.
      while (true) {
        final untold = operations
            .where(
              (each) => toldOf(each).isEmpty && !confirmed.containsValue(each),
            )
            .firstOrNull;
        final wrong = (await correctable())
            .where((each) => !each.isRight || isTwice(each))
            .firstOrNull;
        final hold = told
            .where(
              (e) =>
                  !e.isEntered &&
                  e.of.isHold &&
                  e.of.postedAt != _never &&
                  !hasPosting(e),
            )
            .firstOrNull;
        final pair = (await pairs()).firstOrNull;

        if (untold != null) {
          await tell(untold, canBeWrong: false);
        } else if (wrong != null) {
          await correct(wrong);
        } else if (hold != null) {
          await post(hold);
        } else if (pair != null) {
          await answer(pair);
        } else {
          break;
        }
      }

      final reason = steps.join('\n');
      final counted = {
        for (final [id, minor, into] in await server.rows('''
          SELECT id::text, coalesce(remaining, amount),
            merged_into::text
          FROM transactions
          WHERE deleted_at IS NULL AND account_id IN ('$card', '$second')
        '''))
          if (into == null) id! as String: minor! as int,
      };
      final mergedInto = {
        for (final [id, into] in await server.rows(
          'SELECT id::text, merged_into::text FROM transactions '
          'WHERE merged_into IS NOT NULL',
        ))
          id! as String: into! as String,
      };
      // Each one is there once and nothing else is.
      final found = <String, _Operation>{};

      for (final each in told.where((each) => !each.isGone)) {
        var id = each.id;
        while (mergedInto[id] != null) {
          id = mergedInto[id]!;
        }
        found[id] = each.of;
      }

      for (final MapEntry(key: id, value: operation) in confirmed.entries) {
        if (operation != null && toldOf(operation).isEmpty) {
          found[id] = operation;
        }
      }

      String said(String id, int minor) => '$minor $id';
      expect(
        {
          for (final MapEntry(key: id, value: minor) in counted.entries)
            if (minor != 0) said(id, minor),
        },
        {
          for (final MapEntry(key: id, value: operation) in found.entries)
            said(id, operation.amount),
        },
        reason: reason,
      );
      expect(
        [for (final operation in found.values) operation.amount]..sort(),
        [for (final operation in operations) operation.amount]..sort(),
        reason: reason,
      );

      for (final MapEntry(key: id, value: operation) in found.entries) {
        final [[type, isAsked]] = await server.rows('''
          SELECT coalesce(t.assignment, f.assignment)->>'type', EXISTS (
            SELECT 1 FROM review_items
            WHERE transaction_id = t.id AND status = 'waiting'
          )
          FROM transactions t
          LEFT JOIN transfers f ON t.id IN (f.debit_tx, f.credit_tx)
          WHERE t.id = '$id'
        ''');
        final isLabelled = switch (operation.kind) {
          _Kind.everyday =>
            type == null && isAsked == false || type == 'everyday',
          _Kind.large => type == 'largeOther',
          _Kind.income => type == 'otherIncome',
          _Kind.payment => type == 'paymentPaid',
          _Kind.transfer => type == 'ownTransfer',
        };

        if (!isLabelled) {
          if (type != null) {
            await send('unassign', {
              'transactionId': id,
              'assignment': {'type': type},
            });
          }

          await (operation.kind == _Kind.everyday
              ? markEveryday(id)
              : label(id, operation.kind));
        }
      }

      for (final account in [card, second]) {
        expect(await inApp(account), atBank(account, 24), reason: reason);
      }

      expect(
        (await feed()).current.everydaySpent!.minor,
        -_sum([
          for (final operation in operations)
            if (operation.kind == _Kind.everyday) operation.amount,
        ]),
        reason: reason,
      );
      expect(await unknown(), isEmpty, reason: reason);
    }, timeout: const Timeout(Duration(minutes: 3)));
  }

  for (var seed = 0; seed < 15; seed++) {
    test('the order of the same events does not matter, seed $seed', () async {
      final random = Random(seed);
      final isConfirmedFirst = random.nextBool();
      final label = ['largeOther', 'everyday', null][random.nextInt(3)];
      // All of different amounts: nothing is offered as the same.
      final late = [
        for (var i = 0; i < 6; i++)
          (
            amount: -(8000 + 3000 * i + 100 * random.nextInt(20)),
            hour: 8 + random.nextInt(9),
            becomes: random.nextInt(3) == 0
                ? 0
                : random.nextInt(3) == 0
                ? -(50000 + 1000 * i)
                : null,
          ),
      ];
      final results = <Object>{};
      final accounts = [
        for (final name in ['First', 'Second', 'Third'])
          await createAccount(name),
      ];
      await send('updateSettings', {'setupStep': 'done'});
      server.clock.advance(const Duration(hours: 22));

      for (final account in accounts) {
        final unknown = await balance(account, 30000, 14);
        final ids = <int, String>{};
        Future<void> decide() async {
          // Nothing is left to decide about.
          final [(id, left), ...] = await unknownOf(unknown);
          if (label == null || left == 0) return;

          final [[item]] = await server.rows('''
            SELECT id::text FROM review_items
            WHERE transaction_id = '$id'
              AND status = 'waiting'
          ''');
          await (label == 'everyday'
              ? send('markEveryday', {'reviewItemId': item})
              : send('assign', {
                  'transactionId': id,
                  'assignment': {'type': label},
                }));
        }

        // A change of a record is after the record.
        final events = [
          for (var i = 0; i < late.length; i++) ...[
            i,
            if (late[i].becomes != null) i,
          ],
        ]..shuffle(random);
        if (isConfirmedFirst) await decide();

        for (final i in events) {
          final (:amount, :hour, :becomes) = late[i];
          final id = ids[i];

          if (id == null) {
            ids[i] = await enter(account, amount, hour);
          } else if (becomes == 0) {
            await send('deleteTransaction', {'transactionId': id});
          } else {
            await send('editTransaction', {
              'transactionId': id,
              'amount': _money(becomes!),
            });
          }
        }

        if (!isConfirmedFirst) await decide();
        final [(_, left), ...others] = await unknownOf(unknown);
        results.add(
          '$left ${[for (final (_, minor) in others)
            if (minor != 0) minor]}',
        );
      }

      expect(results, hasLength(1));
    });
  }
}
