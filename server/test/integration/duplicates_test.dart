import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _bank = 'com.example.bank';
final _key = 'a1' * 32;
final _otherKey = 'b2' * 32;

typedef Json = Map<String, Object?>;

const _largeOther = {'type': 'largeOther'};
const _ownTransfer = {'type': 'ownTransfer'};

/// Amounts in the tests are in cents: 20000 is 200.00.
Json _money(int minor) => {'minor': minor, 'currency': 'EUR'};

/// 1000.00 is on the card since 2026-12-24 00:00, the threshold is 200.00, and
/// two phones read the app of the bank for the card. It is 18:00.
void main() {
  late AuthHarness server;
  late String token;
  late String secondPhone;
  late String card;
  late String savings;

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> createAccount(String type) async {
    final result = await send('createAccount', {
      'name': type,
      'type': type,
      'currencyRole': 'primary',
      'balance': _money(100000),
    });

    return (result! as Json)['accountId']! as String;
  }

  Future<void> start() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    secondPhone = await server.token('anna', _password, deviceId: deviceB);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Etc/UTC',
      'thresholds': {'primary': _money(20000)},
    });
    card = await createAccount('everyday');
    savings = await createAccount('savings');
    await send('updateSettings', {'setupStep': 'done'});

    for (final phone in [token, secondPhone]) {
      await send('saveNotificationSource', {
        'package': _bank,
        'appLabel': 'Bank',
        'accountId': card,
        'silenceDays': 3,
        'warningHidden': false,
      }, by: phone);
    }

    server.clock.advance(const Duration(hours: 18));
  }

  setUp(start);

  String moment(String at) {
    final full = switch (at.length) {
      5 => '2026-12-24 $at',
      11 => '2026-$at',
      _ => at,
    };

    return '${full.replaceFirst(' ', 'T')}:00.000Z';
  }

  Future<String> last() async =>
      (await server.rows(
            'SELECT id::text FROM transactions WHERE discrepancy_of_snapshot IS NULL '
            'ORDER BY rev DESC LIMIT 1',
          )).single.single!
          as String;

  /// Returns the id of the transaction.
  Future<String> notify(
    int amount, {
    String at = '12:00',
    bool isHold = false,
    int? balance,
    String kind = 'available',
    String? key,
    String? sourceRef,
    String? by,
  }) async {
    final ref = sourceRef ?? server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': key ?? _key,
      'package': _bank,
      'postedAt': moment(at),
      'parsed': {
        'amount': _money(amount),
        'isHold': isHold,
        if (balance != null) 'balance': _money(balance),
        'balanceKind': kind,
      },
    }, by: by);

    return (await server.rows(
          "SELECT id::text FROM transactions WHERE source_ref = '$ref'",
        )).single.single!
        as String;
  }

  Json entry(
    int amount, {
    String at = '12:00',
    String intent = 'everyday',
    Json? assignment,
    String? other,
    String? replaces,
    String? account,
  }) => {
    'accountId': account ?? card,
    'amount': _money(amount),
    'occurredAt': moment(at),
    'intent': intent,
    'assignment': ?assignment,
    'otherAccountId': ?other,
    'replacesReviewItemId': ?replaces,
  };

  Future<String> enter(
    int amount, {
    String at = '12:00',
    String intent = 'everyday',
    Json? assignment,
    String? other,
    String? replaces,
    String? account,
  }) async {
    final result = await send(
      'recordTransaction',
      entry(
        amount,
        at: at,
        intent: intent,
        assignment: assignment,
        other: other,
        replaces: replaces,
        account: account,
      ),
    );

    return (result! as Json)['transactionId']! as String;
  }

  /// The pairs that wait for the user: the later one and the first one.
  Future<List<(String, String)>> pairs() async => [
    for (final [later, first] in await server.rows('''
      SELECT transaction_id::text, other_transaction_id::text FROM review_items
      WHERE kind = 'duplicate' AND status = 'waiting' ORDER BY rev
    '''))
      (later! as String, first! as String),
  ];

  Future<String> itemOf(String later) async =>
      (await server.rows('''
    SELECT id::text FROM review_items WHERE kind = 'duplicate'
      AND transaction_id = '$later' ORDER BY rev DESC LIMIT 1
  ''')).single.single!
          as String;

  Future<void> resolve(String later, String decision) async => send(
    'resolveDuplicate',
    {'reviewItemId': await itemOf(later), 'decision': decision},
  );

  Future<FeedView> feed() async {
    final today = '${server.clock.now()}'.substring(0, 10);

    return SyncBatch.fromJson((await server.sync(token, feedFor: today)).json)
        .feed!;
  }

  /// The balance of the card, "can spend", the everyday spending and the number
  /// of items to review.
  Future<(int, int, int, int)> numbers() async {
    final view = await feed();

    return (
      view.current.balances
          .firstWhere((balance) => balance.accountId == card)
          .available
          .minor,
      view.canSpend.untilPayout.minor,
      view.current.everydaySpent!.minor,
      view.current.reviewCount,
    );
  }

  Future<List<Object?>> row(String id, String columns) async =>
      (await server.rows("SELECT $columns FROM transactions WHERE id = '$id'"))
          .single;

  /// The large ones and the differences that wait.
  Future<List<Object?>> large() async => [
    for (final row in await server.rows('''
      SELECT transaction_id::text FROM review_items
      WHERE kind IN ('large', 'discrepancy') AND status = 'waiting'
      ORDER BY rev
    '''))
      row.single,
  ];

  Future<void> refuses(
    String type,
    Json payload,
    String code, [
    Object params = isEmpty,
    String? by,
  ]) async {
    await server.sync(by ?? token);
    final before = await server.dump();
    expect(
      await server.command(by ?? token, type, payload),
      isError(422, code, params),
      reason: type,
    );
    expect(await server.dump(), before);
  }

  group('a possible duplicate', () {
    for (final isManualFirst in [true, false]) {
      final name = isManualFirst ? 'an entry by hand' : 'a notification';

      test('S-19a: $name counts first; merged, they are one', () async {
        final first = await (isManualFirst ? enter(-4500) : notify(-4500));
        final later = await (isManualFirst ? notify(-4500) : enter(-4500));

        expect(await pairs(), [(later, first)]);
        expect(await numbers(), (95500, 95500, 4500, 1));
        expect((await feed()).warnings, [
          isA<DuplicatesWaiting>().having((w) => w.reviewItemIds, 'ids', [
            await itemOf(later),
          ]),
          ...(await feed()).warnings.skip(1),
        ]);

        await resolve(later, 'merge');
        expect(await numbers(), (95500, 95500, 4500, 0));
        expect(await row(later, 'merged_into::text'), [first]);
        expect((await feed()).warnings.whereType<DuplicatesWaiting>(), isEmpty);
      });
    }

    test(
      'S-19a: called different, both count and are not asked again',
      () async {
        await enter(-4500);
        final later = await notify(-4500);

        await resolve(later, 'different');

        expect(await numbers(), (91000, 91000, 9000, 0));
        expect(await pairs(), isEmpty);
      },
    );

    test('S-19a: unmerged, both are back and are not asked again', () async {
      final first = await enter(-25000, intent: 'review');
      final later = await notify(-25000);
      await send('assign', {'transactionId': first, 'assignment': _largeOther});
      await resolve(later, 'merge');
      expect(await numbers(), (75000, 75000, 0, 0));

      await send('unmerge', {'transactionId': later});

      expect(await row(first, 'merged_into, assignment'), [null, _largeOther]);
      expect(await row(later, 'merged_into, assignment'), [null, null]);
      expect(await pairs(), isEmpty);
      // The second one is large and nobody has said what it was.
      expect(await large(), [later]);
      expect(await numbers(), (50000, 50000, 25000, 1));
      await refuses('unmerge', {'transactionId': later}, 'alreadyReviewed');
    });

    test('two equal purchases are never merged by themselves', () async {
      final coffees = [await enter(-350, at: '09:00'), await enter(-350)];
      final notified = [await notify(-350, at: '09:00'), await notify(-350)];

      final found = await pairs();
      expect([for (final (later, _) in found) later], notified);
      expect({for (final (_, first) in found) first}, coffees.toSet());
      expect(await numbers(), (99300, 99300, 700, 2));

      await resolve(notified[0], 'merge');
      await resolve(notified[1], 'merge');
      expect(await numbers(), (99300, 99300, 700, 0));
    });

    test('one called different can be the same as another one', () async {
      final a = await enter(-350, at: '09:00');
      final b = await enter(-350, at: '09:01');
      final later = await notify(-350, at: '09:01');
      final [(_, first)] = await pairs();

      await resolve(later, 'different');

      expect(await pairs(), [(later, first == a ? b : a)]);
      expect(await numbers(), (99300, 99300, 700, 1));
      await resolve(later, 'different');
      expect(await pairs(), isEmpty);
      expect(await numbers(), (98950, 98950, 1050, 0));
    });

    test('is not large and not in a transfer until it is decided', () async {
      await enter(-30000, assignment: _largeOther);
      final later = await notify(-30000);
      await enter(30000, account: savings);

      expect(await pairs(), hasLength(1));
      expect(await large(), isEmpty);

      await resolve(later, 'different');
      expect(await row(later, 'transfer_id IS NOT NULL'), [true]);
      // The transfer to the savings waits for its goal.
      expect(await large(), hasLength(1));
      expect(await numbers(), (40000, 40000, 0, 1));
    });

    for (final isMergedFirst in [true, false]) {
      final name = isMergedFirst ? 'before' : 'after';

      test('has its own ones merged into it $name it is found', () async {
        final entered = await enter(-350);
        // Another purchase takes the place of the hold.
        final other = await notify(-350, isHold: true, key: _otherKey);
        final hold = await notify(-350, isHold: true);
        final posting = await notify(-350, at: '13:00');
        expect(await pairs(), [(other, entered), (posting, hold)]);

        if (isMergedFirst) await resolve(posting, 'merge');
        await resolve(other, 'different');
        if (!isMergedFirst) await resolve(posting, 'merge');
        // Any of the two can be the one that waits.
        final [(later, first)] = await pairs();
        expect([later, first], unorderedEquals([hold, entered]));
        expect(await numbers(), (99300, 99300, 700, 1));

        // The phone has shown both: the next one is another purchase.
        final next = await notify(-350, at: '14:00', key: 'c3' * 32);
        expect(await pairs(), hasLength(1));
        expect(await row(next, 'merged_into'), [null]);
        await send('resolveDuplicate', {
          'reviewItemId': await itemOf(later),
          'decision': 'merge',
        });
        expect(await numbers(), (98950, 98950, 1050, 0));

        expect(await row(posting, 'merged_into::text'), [first]);
        if (later != hold) return;

        await send('unmerge', {'transactionId': hold});
        expect(await row(hold, 'status, merged_into'), ['hold', null]);
        expect(await numbers(), (98600, 98600, 1400, 0));
      });
    }

    test('is found when nothing waits for it any more', () async {
      final entered = await enter(-350);
      final other = await notify(-350, isHold: true, key: _otherKey);
      final onSecond = await notify(-350, by: secondPhone);
      final hold = await notify(-350, isHold: true);
      final posting = await notify(-350, at: '13:00');
      await resolve(other, 'different');
      // Both of them have one that waits.
      expect(await pairs(), [(onSecond, entered), (posting, hold)]);

      await resolve(posting, 'merge');

      expect(await pairs(), [(onSecond, entered), (hold, entered)]);
    });

    for (final (assignment, other) in [
      (_largeOther, false),
      (_ownTransfer, true),
    ]) {
      test('that has a purpose counts first: $assignment', () async {
        final notified = await notify(-30000);
        final wrong = await enter(-30000);
        final entered = await enter(
          -30000,
          assignment: assignment,
          other: other ? savings : null,
        );
        expect(await pairs(), [(wrong, notified)]);
        expect(await large(), [notified]);

        await resolve(wrong, 'different');

        expect(await pairs(), [(notified, entered)]);
        expect(await large(), isEmpty);
        expect(await numbers(), (40000, 40000, 30000, 1));
      });
    }

    test('is not the unknown difference of a balance', () async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(70000),
        'kind': 'available',
        'at': moment('14:00'),
      });
      final [unknown] = await large();
      final notified = await notify(-30000, at: '15:00');
      final entered = await enter(-30000, at: '15:00');
      expect(await pairs(), [(entered, notified)]);

      await resolve(entered, 'different');

      expect(await pairs(), isEmpty);
      expect(await large(), [unknown, notified]);
    });

    test('takes no decision of its own', () async {
      await enter(-25000, intent: 'review');
      final later = await notify(-25000);

      await refuses(
        'assign',
        {'transactionId': later, 'assignment': _largeOther},
        'invalidPayload',
        {'field': 'payload.transactionId'},
      );
      await refuses(
        'unassign',
        {'transactionId': later, 'assignment': _largeOther},
        'invalidPayload',
        {'field': 'payload.transactionId'},
      );
    });

    test('merged, the large one still waits for its purpose', () async {
      final first = await enter(-25000, intent: 'review');
      final later = await notify(-25000);
      await resolve(later, 'merge');
      expect(await large(), [first]);

      await send('assign', {
        'transactionId': first,
        'assignment': _largeOther,
        'expectStatus': 'waiting',
      });

      expect(await numbers(), (75000, 75000, 0, 0));
    });

    test(
      'merged with what the user calls everyday, it does not wait',
      () async {
        final first = await notify(-25000);
        final entered = await enter(-25000);
        expect(await large(), [first]);
        await resolve(entered, 'merge');

        expect(await large(), isEmpty);
        expect(await row(first, 'assignment'), [
          {'type': 'everyday'},
        ]);
        expect(await numbers(), (75000, 75000, 25000, 0));
      },
    );

    test(
      'merged with what has such an entry in it, it does not wait',
      () async {
        final first = await notify(-25000, at: '10:00');
        final second = await notify(-25000, at: '11:00', by: secondPhone);
        await resolve(second, 'different');
        final entered = await enter(-25000, at: '11:00');
        await resolve(entered, 'merge');

        final left = await large();
        expect(left, hasLength(1));
        expect(await numbers(), (50000, 50000, 50000, 1));
        expect([first, second], contains(left.single));
      },
    );

    test('is decided once', () async {
      await enter(-4500);
      final later = await notify(-4500);
      final id = server.random.uuid();
      final payload = {
        'reviewItemId': await itemOf(later),
        'decision': 'merge',
      };
      final first = await server.command(
        token,
        'resolveDuplicate',
        payload,
        id: id,
      );
      final second = await server.command(
        token,
        'resolveDuplicate',
        payload,
        id: id,
      );
      expect(first.status, 200);
      expect(second.json, first.json);

      for (final decision in ['merge', 'different']) {
        await refuses('resolveDuplicate', {
          ...payload,
          'decision': decision,
        }, 'alreadyReviewed');
      }
      expect(await numbers(), (95500, 95500, 4500, 0));
    });

    test('of another user is not found', () async {
      final first = await enter(-4500);
      final later = await notify(-4500);
      final hold = await notify(-100, isHold: true, key: _otherKey);
      await server.createUser('boris', _password);
      final boris = await server.token('boris', _password);

      for (final (type, payload) in [
        (
          'resolveDuplicate',
          {'reviewItemId': await itemOf(later), 'decision': 'merge'},
        ),
        ('unmerge', {'transactionId': first}),
        ('resolveHold', {'transactionId': hold, 'decision': 'keep'}),
      ]) {
        await refuses(type, payload, 'notFound', isEmpty, boris);
      }
    });
  });

  group('the balance', () {
    test('of the notification has the entry by hand in it', () async {
      // The user was faster than the bank, but looked at the clock later.
      await enter(-4500, at: '12:05');
      final later = await notify(-4500, balance: 95500);
      expect(await numbers(), (95500, 95500, 4500, 1));

      await resolve(later, 'merge');
      expect(await numbers(), (95500, 95500, 4500, 0));

      await send('unmerge', {'transactionId': later});
      expect(await numbers(), (91000, 91000, 9000, 0));
    });

    test('shows no unknown difference while it is not decided', () async {
      await enter(-30000, at: '12:05', assignment: _largeOther);
      await notify(-30000, balance: 70000);

      expect(await large(), isEmpty);
      expect(await numbers(), (70000, 70000, 0, 1));
    });

    test('a posted one does not have the hold before its posting', () async {
      final hold = await notify(-4500, at: '10:00', isHold: true);
      // Without the hold.
      await notify(
        -1000,
        at: '11:00',
        balance: 99000,
        kind: 'posted',
        key: _otherKey,
      );
      expect(await numbers(), (94500, 94500, 5500, 0));

      final posting = await notify(-4500);
      expect(await pairs(), [(posting, hold)]);
      expect(await numbers(), (94500, 94500, 5500, 1));

      await resolve(posting, 'merge');
      expect(await numbers(), (94500, 94500, 5500, 0));
      expect(await row(hold, 'status'), ['posted']);

      // The next posted balance has it.
      await notify(
        -1000,
        at: '13:00',
        balance: 93500,
        kind: 'posted',
        key: _otherKey,
      );
      expect(await numbers(), (93500, 93500, 6500, 0));
      expect(await large(), isEmpty);
    });

    test('a posted one of before the posting has no difference', () async {
      final hold = await notify(-25000, at: '10:00', isHold: true);
      await resolve(await notify(-25000), 'merge');

      // It comes late.
      await notify(
        -1000,
        at: '11:00',
        balance: 99000,
        kind: 'posted',
        key: _otherKey,
      );

      expect(await large(), [hold]);
      expect(await numbers(), (74000, 74000, 26000, 1));
    });

    test('has what was at its moment, from the user or before it', () async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(95500),
        'kind': 'available',
        'at': moment('12:00'),
      });
      await notify(-4500);
      expect((await numbers()).$1, 95500);

      await notify(-1000, at: '13:00', balance: 94500, key: _otherKey);
      await enter(-2000, at: '13:00');
      expect((await numbers()).$1, 94500);
    });

    test('two of the same millisecond are one after another', () async {
      await notify(-5000, balance: 95000);
      await notify(-30000, balance: 65000);
      final third = await notify(-1000);

      expect(await numbers(), (64000, 64000, 36000, 1));
      expect(await large(), hasLength(1));
      expect(third, await last());
    });
  });

  group('a hold and its posting', () {
    for (final isHoldFirst in [true, false]) {
      final name = isHoldFirst ? 'the hold' : 'the posting';

      test('S-19a: count once, $name first, and are apart again', () async {
        Future<String> hold() => notify(-4500, at: '10:00', isHold: true);
        Future<String> posting() => notify(-4500, at: '11:00');
        final first = await (isHoldFirst ? hold() : posting());
        final later = await (isHoldFirst ? posting() : hold());
        expect(await pairs(), [(later, first)]);
        expect(await numbers(), (95500, 95500, 4500, 1));
        Future<int> holds() async =>
            (await feed()).current.balances.first.holds.minor;
        expect(await holds(), 0);

        await resolve(later, 'merge');
        expect(await holds(), 0);
        expect(await row(first, 'status'), ['posted']);
        expect(await numbers(), (95500, 95500, 4500, 0));

        await send('unmerge', {'transactionId': later});
        expect(await row(first, 'status'), [isHoldFirst ? 'hold' : 'posted']);
        expect(await numbers(), (91000, 91000, 9000, 0));
      });
    }

    test('are found when the hold is with an entry by hand', () async {
      final entered = await enter(-4500);
      final hold = await notify(-4500, isHold: true);
      await resolve(hold, 'merge');
      expect(await row(entered, 'status'), ['hold']);

      final posting = await notify(-4500, at: '15:00');

      expect(await pairs(), [(posting, entered)]);
      await resolve(posting, 'merge');
      expect(await row(entered, 'status'), ['posted']);
      expect(await numbers(), (95500, 95500, 4500, 0));

      // Without the posting it is a hold again.
      await send('unmerge', {'transactionId': posting});
      expect(await row(entered, 'status'), ['hold']);
      expect(await numbers(), (91000, 91000, 9000, 0));
    });

    test('a posting that waits changes nothing by another answer', () async {
      final hold = await notify(-4500, isHold: true);
      final other = await notify(-4500, isHold: true, by: secondPhone);
      final posting = await notify(-4500, at: '13:00');
      expect(await pairs(), [(other, hold), (posting, hold)]);

      await resolve(other, 'merge');
      expect(await row(hold, 'status, own_status'), ['hold', null]);

      await resolve(posting, 'different');
      expect(await row(hold, 'status, own_status'), ['hold', null]);
    });

    test('taken out of one that waits itself, it changes that one', () async {
      final hold = await notify(-4500, isHold: true, at: '13:00');
      final posting = await notify(-4500, at: '14:00');
      await resolve(posting, 'merge');
      expect(await row(hold, 'status, own_status'), ['posted', 'hold']);
      final entered = await enter(-4500, at: '12:00');
      await server.rows('''
        UPDATE review_items SET transaction_id = '$hold',
          other_transaction_id = '$entered'
        WHERE transaction_id = '$entered'
      ''');

      await send('unmerge', {'transactionId': posting});

      expect(await row(hold, 'status, own_status'), ['hold', null]);
    });

    test('the next hold of the same key is another purchase', () async {
      final hold = await notify(-4500, at: '10:00', isHold: true);
      final posting = await notify(-4500, at: '11:00');
      await resolve(posting, 'merge');

      await notify(-4500, at: '12:00', isHold: true);
      expect(await pairs(), isEmpty);
      final second = await last();
      final next = await notify(-4500, at: '13:00');

      expect(await pairs(), [(next, second)]);
      expect(second, isNot(hold));
      expect(await numbers(), (91000, 91000, 9000, 1));
    });
  });

  group('S-19d:', () {
    test('a hold without a posting for long is marked and kept', () async {
      final hold = await notify(-4500, isHold: true);
      Future<bool> isStale(int day) async {
        final change = SyncBatch.fromJson((await server.sync(token)).json)
            .changes
            .singleWhere((change) => change.id == hold);
        final keptAt = change.row!['hold_kept_at'] as String?;

        return isStaleHold(
          madeOn: LocalDate.parse(change.row!['occurred_on']! as String),
          today: LocalDate(2027, 1, day),
          keptAt: keptAt == null ? null : DateTime.parse(keptAt),
        );
      }

      // From December 24 on: 14 and 15 days.
      expect(await isStale(7), isFalse);
      expect(await isStale(8), isTrue);

      final before = await numbers();
      await send('resolveHold', {'transactionId': hold, 'decision': 'keep'});
      expect(await isStale(8), isFalse);
      expect(await numbers(), before);

      // It can still be merged and cancelled.
      await send('resolveHold', {'transactionId': hold, 'decision': 'keep'});
      final posting = await notify(-4500, at: '15:00');
      expect(await pairs(), [(posting, hold)]);
      await resolve(posting, 'different');
      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });
      expect(await numbers(), (95500, 95500, 4500, 0));
    });

    test('cancelled by the bank, its money is back', () async {
      final hold = await notify(-25000, isHold: true);
      expect(await numbers(), (75000, 75000, 25000, 1));

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await row(hold, 'status'), ['cancelled']);
      expect(await numbers(), (100000, 100000, 0, 0));
      for (final decision in ['keep', 'cancelled']) {
        await refuses('resolveHold', {
          'transactionId': hold,
          'decision': decision,
        }, 'alreadyReviewed');
      }
    });

    test('cancelled, it leaves its possible posting alone', () async {
      final hold = await notify(-25000, isHold: true);
      final posting = await notify(-25000, at: '15:00');

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await pairs(), isEmpty);
      expect(await large(), [posting]);
      expect(await numbers(), (75000, 75000, 25000, 1));
    });

    test('cancelled, it pays nothing and is no transfer', () async {
      final hold = await notify(-25000, isHold: true);
      await send('assign', {
        'transactionId': hold,
        'assignment': _ownTransfer,
        'otherAccountId': savings,
      });

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await row(hold, 'transfer_id'), [null]);
      expect(await server.rows('SELECT id FROM transfers'), isEmpty);
      expect(await numbers(), (100000, 100000, 0, 0));
    });

    test('is not cancelled while its money counts elsewhere', () async {
      await enter(-4500);
      final waiting = await notify(-4500, isHold: true);
      final moved = await notify(-7000, isHold: true, key: _otherKey);
      await enter(7000, account: savings);
      expect(await row(moved, 'transfer_id IS NOT NULL'), [true]);

      for (final hold in [waiting, moved]) {
        await refuses(
          'resolveHold',
          {'transactionId': hold, 'decision': 'cancelled'},
          'invalidPayload',
          {'field': 'payload.transactionId'},
        );
      }
    });

    test('with what it was for in other records is not cancelled', () async {
      final hold = await notify(-4500, isHold: true);
      await server.rows(
        """UPDATE transactions SET assignment = '{"type": "debt",
          "recordId": "${server.random.uuid()}"}'""",
      );

      await refuses(
        'resolveHold',
        {'transactionId': hold, 'decision': 'cancelled'},
        'invalidPayload',
        {'field': 'payload.transactionId'},
      );
    });

    test('is cancelled with what it was for', () async {
      final hold = await notify(-4500, isHold: true);
      await send('assign', {
        'transactionId': hold,
        'assignment': {'type': 'peopleUnexpected'},
      });

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await numbers(), (100000, 100000, 0, 0));
    });

    test('cancelled, what was merged into it can still be taken out', () async {
      final hold = await notify(-4500, isHold: true);
      final second = await notify(-4500, isHold: true, by: secondPhone);
      await resolve(second, 'merge');
      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });
      expect(await numbers(), (100000, 100000, 0, 0));

      await send('unmerge', {'transactionId': second});

      expect(await row(second, 'status'), ['hold']);
      expect(await numbers(), (95500, 95500, 4500, 0));
    });

    for (final hasTwo in [false, true]) {
      test('cancelled, it stays so when it is taken out of '
          '${hasTwo ? 'one with another hold' : 'an entry by hand'}', () async {
        final entered = await enter(-4500);
        final hold = await notify(-4500, isHold: true);
        await resolve(hold, 'merge');
        final second = hasTwo
            ? await notify(-4500, isHold: true, by: secondPhone)
            : null;
        if (second != null) await resolve(second, 'merge');
        await send('resolveHold', {
          'transactionId': entered,
          'decision': 'cancelled',
        });
        expect(await numbers(), (100000, 100000, 0, 0));

        await send('unmerge', {'transactionId': hold});
        expect(await row(hold, 'status'), ['cancelled']);

        if (second != null) {
          expect(await row(entered, 'status'), ['cancelled']);
          expect(await numbers(), (100000, 100000, 0, 0));
          await send('unmerge', {'transactionId': second});
          expect(await row(second, 'status'), ['cancelled']);
        }

        expect(await row(entered, 'status, own_status'), ['posted', null]);
        expect(await pairs(), isEmpty);
        expect(await numbers(), (95500, 95500, 4500, 0));
      });
    }

    test('only a hold can be cancelled', () async {
      final posted = await notify(-4500);

      await refuses('resolveHold', {
        'transactionId': posted,
        'decision': 'cancelled',
      }, 'alreadyReviewed');
    });
  });

  group('a posting of', () {
    /// A line of a statement, as if it was imported.
    Future<void> line(int amount) async {
      final id = await enter(amount, at: '12:30');
      await server.rows(
        "UPDATE transactions SET source = 'statement' WHERE id = '$id'",
      );
    }

    test('more than 10% above the hold is another transaction', () async {
      // Such as a tip of 15%: the hold waits for the answer of the user.
      final hold = await notify(-10000, isHold: true);
      await notify(-11500, at: '13:00');

      expect(await pairs(), isEmpty);
      expect(await numbers(), (78500, 78500, 21500, 0));

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });
      expect(await numbers(), (88500, 88500, 11500, 0));
    });

    test('a refund is never the same as the expense', () async {
      await notify(-10000);
      await notify(-10000, at: '12:30', isHold: true, key: _otherKey);
      await enter(10000, at: '13:00');

      expect(await pairs(), isEmpty);
      expect(await numbers(), (90000, 90000, 10000, 0));
    });

    // Of 111.11 the hold of 100.00 is 10% less, of 111.12 more than that.
    for (final (posting, isSame) in [
      (-11111, true),
      (-11112, false),
      (-11500, false),
      (-10100, true),
      (-9091, true),
      (-9090, false),
      (10000, false),
    ]) {
      test('$posting in a statement, hold first: $isSame', () async {
        await line(posting);
        final hold = await notify(-10000, isHold: true);

        expect((await pairs()).map((pair) => pair.$1), [if (isSame) hold]);
        final counted = 100000 + posting - (isSame ? 0 : 10000);
        expect((await numbers()).$1, counted);

        if (isSame) {
          await resolve(hold, 'merge');
          expect((await numbers()).$1, counted);
        }
      });
    }
  });

  group('two phones', () {
    test('one purchase is offered as the same', () async {
      final first = await notify(-4500, balance: 95500);
      final second = await notify(-4500, balance: 95500, by: secondPhone);

      expect(await pairs(), [(second, first)]);
      expect(await numbers(), (95500, 95500, 4500, 1));
      expect(await row(first, 'device_id::text'), [deviceA]);
      expect(await row(second, 'device_id::text'), [deviceB]);
      // The second message says nothing new.
      expect(
        await server.rows(
          "SELECT 1 FROM balance_snapshots WHERE source = 'notification'",
        ),
        hasLength(1),
      );

      await resolve(second, 'merge');
      expect(await numbers(), (95500, 95500, 4500, 0));
    });

    test('a balance that says something new is recorded', () async {
      Future<int> count() async => (await server.rows(
        "SELECT 1 FROM balance_snapshots WHERE source = 'notification'",
      )).length;
      await notify(-4500, at: '10:00', isHold: true, balance: 95500);
      expect(await count(), 1);

      // Another amount or kind on the second phone, a posting on the first.
      await notify(-4500, isHold: true, balance: 90000, by: secondPhone);
      expect(await count(), 2);
      await notify(
        -4500,
        balance: 95500,
        kind: 'posted',
        by: secondPhone,
        at: '13:00',
      );
      expect(await count(), 3);
      await notify(-4500, balance: 95500, at: '14:00');
      expect(await count(), 4);
    });

    test('the second one comes after other purchases', () async {
      await notify(-4500, at: '10:00', balance: 95500);
      await notify(-30000, at: '11:00', balance: 65500);
      // It was off, and the bank gives the time when it is shown.
      final late = await notify(
        -4500,
        at: '15:00',
        balance: 95500,
        by: secondPhone,
      );

      expect(await numbers(), (65500, 65500, 34500, 2));
      await resolve(late, 'merge');
      expect(await numbers(), (65500, 65500, 34500, 1));
    });

    test('two on one phone are two purchases', () async {
      await notify(-4500, at: '10:00');
      await notify(-4500, at: '11:00', key: _otherKey);
      expect(await pairs(), isEmpty);

      // The other phone has both too.
      await notify(-4500, at: '10:00', by: secondPhone);
      await notify(-4500, at: '11:00', by: secondPhone, key: _otherKey);
      final found = await pairs();
      expect(found, hasLength(2));
      expect({for (final (_, first) in found) first}, hasLength(2));
      expect(await numbers(), (91000, 91000, 9000, 2));
    });
  });

  test('a re-run is compared with what was entered instead', () async {
    final sourceRef = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': sourceRef,
      'notificationKey': _key,
      'package': _bank,
      'postedAt': moment('12:00'),
    });
    final [[item]] = await server.rows('SELECT id::text FROM review_items');
    // Rounded, and a week after it.
    server.clock.advance(const Duration(days: 7));
    final entered = await enter(
      -4600,
      at: '12-31 12:00',
      replaces: item! as String,
    );

    final late = await notify(-4500, sourceRef: sourceRef);

    expect(await pairs(), [(late, entered)]);
    expect(await numbers(), (95400, 95400, 4600, 1));
    await resolve(late, 'merge');
    // The bank knows better.
    expect(await numbers(), (95500, 95500, 4500, 0));
    expect(
      await server.rows(
        'SELECT transaction_id::text, field, was, became '
        'FROM transaction_history',
      ),
      [
        [entered, 'amount', _money(-4600), _money(-4500)],
      ],
    );
    await send('unmerge', {'transactionId': late});
    expect(await numbers(), (90900, 90900, 9100, 0));
  });

  group('S-16e:', () {
    /// An unknown 300.00 that the user has called large. Returns its id.
    Future<String> unknown({
      Json assignment = _largeOther,
      String? other,
    }) async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(70000),
        'kind': 'available',
        'at': moment('14:00'),
      });
      final id = (await large()).single! as String;
      await send('assign', {
        'transactionId': id,
        'assignment': assignment,
        'otherAccountId': ?other,
      });
      expect(await numbers(), (70000, 70000, 0, 0));

      return id;
    }

    test('a late expense is offered as the unknown one', () async {
      final id = await unknown();
      final late = await enter(-30000, intent: 'review');

      expect(await pairs(), [(late, id)]);
      expect(await row(id, 'remaining'), [-30000]);
      expect(await numbers(), (70000, 70000, 0, 1));

      await resolve(late, 'merge');
      expect(await numbers(), (70000, 70000, 0, 0));
    });

    test('also when it is entered as everyday', () async {
      final id = await unknown();
      final late = await enter(-30000);
      expect(await pairs(), [(late, id)]);

      await resolve(late, 'different');

      expect(await pairs(), isEmpty);
      expect(await row(id, 'remaining'), [-30000]);
    });

    for (final isEntered in [true, false]) {
      final name = isEntered ? 'an entry by hand' : 'a notification';

      test('$name of a smaller amount is a part of it', () async {
        final id = await unknown();
        final late = await (isEntered
            ? enter(-25000, intent: 'review')
            : notify(-25000));

        expect(await pairs(), isEmpty);
        expect(await row(id, 'remaining'), [-5000]);
        expect(await large(), [late]);
        expect(await numbers(), (70000, 70000, 25000, 1));

        await send('assign', {
          'transactionId': late,
          'assignment': _largeOther,
        });
        expect(await numbers(), (70000, 70000, 0, 0));
      });
    }

    test('one of a smaller amount with a purpose counts once', () async {
      final id = await unknown();
      await enter(-25000, assignment: _largeOther);

      expect(await pairs(), isEmpty);
      expect(await numbers(), (70000, 70000, 0, 0));
      expect(
        await server.rows(
          'SELECT was, became FROM transaction_history '
          "WHERE transaction_id = '$id' AND field = 'amount'",
        ),
        [
          [_money(-30000), _money(-5000)],
        ],
      );
    });

    test('one of a larger amount explains all of it', () async {
      final id = await unknown();
      final late = await enter(-35000, assignment: _largeOther);

      expect(await pairs(), isEmpty);
      expect(await row(id, 'remaining'), [0]);
      expect(await row(late, 'merged_into'), [null]);
      // The balance has 50.00 more than the expense leaves: a small inflow.
      expect(await numbers(), (70000, 70000, -5000, 0));
    });

    test('two in a row are both parts of it', () async {
      final id = await unknown();
      await enter(-25000, assignment: _largeOther);
      await enter(-4000, assignment: _largeOther, at: '13:00');

      expect(await pairs(), isEmpty);
      expect(await row(id, 'remaining'), [-1000]);
      expect(await numbers(), (70000, 70000, 0, 0));
    });

    test('a small one is everyday, also when that is changed', () async {
      final id = await unknown();
      final late = await notify(-4500);

      expect(await pairs(), isEmpty);
      expect(await row(id, 'remaining'), [-25500]);
      expect(await numbers(), (70000, 70000, 4500, 0));

      await send('assign', {'transactionId': late, 'assignment': _largeOther});
      expect(await numbers(), (70000, 70000, 0, 0));
    });

    test('one of another amount than a transfer waits', () async {
      final id = await unknown(assignment: _ownTransfer, other: savings);
      final late = await enter(-25000, assignment: _largeOther);

      expect(await pairs(), [(late, id)]);
      expect(await numbers(), (70000, 70000, 0, 1));
      await refuses('resolveDuplicate', {
        'reviewItemId': await itemOf(late),
        'decision': 'merge',
      }, 'splitMismatch');
    });

    for (var seed = 0; seed < 10; seed++) {
      test('late ones never make the spending negative, seed $seed', () async {
        final random = Random(seed);
        final amounts = [
          for (var i = 0; i < 5; i++) 1000 + 500 * random.nextInt(40),
          20000,
        ];
        final total = amounts.fold(0, (sum, amount) => sum + amount);
        final left = 100000 - total;
        await send('recordBalance', {
          'accountId': card,
          'amount': _money(left),
          'kind': 'available',
          'at': moment('17:00'),
        });
        await send('assign', {
          'transactionId': (await large()).single,
          'assignment': _largeOther,
        });
        var everyday = 0;

        for (final (i, amount) in (amounts..shuffle(random)).indexed) {
          final isLabelled = random.nextBool();
          final late = await enter(
            -amount,
            at: '1$i:00',
            assignment: isLabelled ? _largeOther : null,
          );

          if ((await pairs()).isNotEmpty) {
            await resolve(late, 'merge');
          } else if (!isLabelled) {
            everyday += amount;
          }

          expect(await pairs(), isEmpty);
          expect(await numbers(), (left, left, everyday, 0));
        }
      });
    }

    test('the next one is not the same any more', () async {
      final id = await unknown();
      final late = await enter(-30000, intent: 'review');
      await resolve(late, 'merge');

      final next = await enter(-30000, intent: 'review', at: '13:00');

      expect(await pairs(), isEmpty);
      // The balance has only one of them.
      final [waiting, difference] = await large();
      expect(waiting, next);
      expect(await row(difference! as String, 'remaining'), [30000]);
      expect(id, isNot(next));
    });
  });

  group('a transaction that is moved to another account', () {
    Future<void> say(int amount, String account, {String at = '14:00'}) =>
        send('recordBalance', {
          'accountId': account,
          'amount': _money(amount),
          'kind': 'available',
          'at': moment(at),
        });

    Future<void> move(String id, String to) =>
        send('editTransaction', {'transactionId': id, 'accountId': to});

    /// What is left of the unknown ones.
    Future<List<Object?>> unknown() async => [
      for (final row in await server.rows('''
        SELECT remaining FROM transactions
        WHERE discrepancy_of_snapshot IS NOT NULL ORDER BY recorded_rev
      '''))
        row.single,
    ];

    test('was not known to the balances there', () async {
      final id = await enter(-25000, at: '11:00', account: savings);
      await say(70000, card);
      expect(await unknown(), [-30000]);

      await move(id, card);

      expect(await unknown(), [-5000]);
      expect(await numbers(), (70000, 70000, 30000, 1));

      await move(id, savings);
      expect(await unknown(), [-30000]);
      await move(id, card);
      expect(await unknown(), [-5000]);
    });

    test('is known again when it is back', () async {
      final id = await enter(-25000, at: '11:00');
      await say(45000, card);
      await say(70000, savings);
      expect(await unknown(), [-30000, -30000]);
      final before = await numbers();

      await move(id, savings);
      expect(await unknown(), [-30000, -5000]);
      await move(id, card);

      expect(await unknown(), [-30000, -30000]);
      expect(await numbers(), before);
    });

    test('was away when the next balance came', () async {
      final id = await enter(-25000, at: '11:00');
      await say(75000, card, at: '10:00');
      await move(id, savings);
      await say(45000, card);
      expect(await unknown(), [-25000, -30000]);

      await move(id, card);

      expect(await unknown(), [-25000, -5000]);
    });

    test('does not keep its old account', () async {
      final id = await enter(-25000, at: '15:00', account: savings);
      await say(100000, savings);
      await move(id, card);

      await send('deleteAccount', {'accountId': savings});

      expect(await server.rows('SELECT name FROM accounts'), [
        ['everyday'],
      ]);
    });
  });

  group('with the purposes of the review', () {
    late String rent;
    late String trip;
    late Json toTrip;

    Future<void> addPlan() async {
      Future<String> add(Json data) async {
        final result = await send('addPlanItem', {
          'kind': data['type'],
          'data': data,
          'effectiveFrom': '2026-12-24',
        });

        return (result! as Json)['itemId']! as String;
      }

      await add({'type': 'incomeSchedule', 'day': 15, 'accountId': card});
      rent = await add({
        'type': 'mandatoryPayment',
        'name': 'Rent',
        'amount': _money(30000),
        'frequency': {'type': 'everyPeriod', 'day': 26},
        'accountId': card,
      });
      trip = await add({
        'type': 'goal',
        'name': 'Trip',
        'accountId': savings,
        'target': _money(200000),
        'kind': 'asap',
        'contribution': _money(1000),
      });
      toTrip = {
        'type': 'toSavings',
        'splits': [
          {
            'target': {'type': 'goal', 'itemId': trip},
            'amount': _money(5000),
          },
        ],
      };
    }

    setUp(addPlan);

    Future<void> assign(String id, Json assignment) =>
        send('assign', {'transactionId': id, 'assignment': assignment});

    Json payment() => {
      'type': 'paymentPaid',
      'itemId': rent,
      'occurrence': '2026-12-26',
    };

    Future<List<Object?>> paidBy() async => [
      for (final row in await server.rows(
        'SELECT transaction_id::text FROM item_marks',
      ))
        row.single,
    ];

    test('a merged payment that is replaced is asked about once', () async {
      // It has never waited.
      final first = await enter(-30000, assignment: _largeOther);
      final later = await notify(-30000);
      await resolve(later, 'merge');
      await assign(first, payment());
      expect(await paidBy(), [first]);
      expect(await large(), isEmpty);

      final other = await enter(-31000, intent: 'review');
      await assign(other, payment());

      expect(await paidBy(), [other]);
      expect(await large(), [first]);
      expect((await numbers()).$1, 39000);
    });

    test('a payment stays when a duplicate is taken out of it', () async {
      final first = await enter(-30000, intent: 'review');
      final later = await notify(-30000);
      await resolve(later, 'merge');
      await assign(first, _largeOther);
      await assign(first, payment());

      await send('unmerge', {'transactionId': later});

      expect(await paidBy(), [first]);
      expect(await row(first, "assignment->>'type'"), ['paymentPaid']);
      expect(await large(), [later]);
      expect((await numbers()).$1, 40000);

      await send('unassign', {'transactionId': first, 'assignment': payment()});
      expect(await paidBy(), isEmpty);
      expect(await large(), unorderedEquals([later, first]));
    });

    group('taken apart, both are for what they were before', () {
      Future<Object?> purposeOf(String id) async => (await server.rows("""
            SELECT coalesce(r.assignment, t.assignment)->>'type'
            FROM transactions t LEFT JOIN transfers r ON r.id = t.transfer_id
            WHERE t.id = '$id'
          """)).single.single;

      Future<void> undo(String id) => send('unmerge', {'transactionId': id});

      Future<void> archiveTrip() => send('archiveGoal', {'goalId': trip});

      Future<void> delete(String item, {String from = '2026-12-24'}) => send(
        'deletePlanItem',
        {'itemId': item, 'effectiveFrom': from, 'reason': 'Not any more'},
      );

      Json fromTrip() => {'type': 'fromGoal', 'goalId': trip};

      test('the purpose of an entry by hand goes back to it', () async {
        final first = await notify(-25000);
        final later = await enter(-25000, assignment: _largeOther);
        await resolve(later, 'merge');
        expect(await purposeOf(first), 'largeOther');

        await undo(later);

        expect(await purposeOf(first), null);
        expect(await purposeOf(later), 'largeOther');
        expect(await large(), [first]);
        expect((await numbers()).$1, 50000);
      });

      test('a payment goes back with its mark', () async {
        final first = await notify(-30000);
        final later = await enter(-30000, assignment: payment());
        await resolve(later, 'merge');
        expect(await paidBy(), [first]);

        await undo(later);

        expect(await paidBy(), [later]);
        expect(await purposeOf(later), 'paymentPaid');
        expect(await large(), [first]);
      });

      test('money for a goal is there once', () async {
        final first = await notify(-5000);
        final later = await enter(-5000, assignment: toTrip);
        await resolve(later, 'merge');
        expect((await feed()).savings.single.accumulated.minor, 5000);

        await undo(later);

        expect((await feed()).savings.single.accumulated.minor, 5000);
        expect(await purposeOf(later), 'toSavings');
        expect(await row(first, 'assignment, transfer_id'), [null, null]);
      });

      test('a large one that was everyday only by the entry waits', () async {
        final first = await notify(-25000);
        final later = await enter(-25000);
        await resolve(later, 'merge');
        expect(await large(), isEmpty);

        await undo(later);

        expect(await large(), [first]);
        expect(await purposeOf(first), null);
        expect((await numbers()).$3, 50000);
      });

      test('the first one keeps its own, the entry has its own back', () async {
        final first = await notify(-25000);
        await assign(first, _largeOther);
        final later = await enter(
          -25000,
          assignment: {'type': 'peopleUnexpected'},
        );
        await resolve(later, 'merge');

        await undo(later);

        expect(await purposeOf(first), 'largeOther');
        expect(await purposeOf(later), 'peopleUnexpected');
        expect(await large(), isEmpty);
      });

      test('what was chosen after the merge stays, the entry waits', () async {
        final first = await notify(-25000);
        final later = await enter(-25000, assignment: _largeOther);
        await resolve(later, 'merge');
        await assign(first, {'type': 'peopleUnexpected'});

        await undo(later);

        expect(await purposeOf(first), 'peopleUnexpected');
        expect(await purposeOf(later), null);
        expect(await large(), [later]);
      });

      test('a payment with another expense stays with it', () async {
        final first = await notify(-30000);
        final later = await enter(-30000, assignment: payment());
        await resolve(later, 'merge');
        final other = await enter(-31000, assignment: payment());
        expect(await paidBy(), [other]);

        await undo(later);

        expect(await paidBy(), [other]);
        expect(await purposeOf(later), null);
        expect(await large(), unorderedEquals([first, later]));
      });

      test('so does one that the first one has never paid', () async {
        final first = await notify(-30000);
        await assign(first, _largeOther);
        final later = await enter(-30000, assignment: payment());
        await resolve(later, 'merge');
        final other = await enter(-31000, assignment: payment());

        await undo(later);

        expect(await paidBy(), [other]);
        expect(await purposeOf(first), 'largeOther');
        expect(await large(), [later]);
      });

      for (final (name, remove) in [
        ('archived', archiveTrip),
        ('deleted', () => delete(trip)),
      ]) {
        test(
          'a goal that is $name gets nothing, a small entry waits',
          () async {
            final first = await notify(-5000);
            await assign(first, _largeOther);
            final later = await enter(-5000, assignment: toTrip);
            await resolve(later, 'merge');
            await remove();
            // No rule takes it instead.
            await send('addPlanItem', {
              'kind': 'cushion',
              'data': {
                'type': 'cushion',
                'accountId': savings,
                'size': _money(300000),
                'contribution': _money(1000),
              },
              'effectiveFrom': '2026-12-24',
            });
            await send('saveTransferRule', {
              'toAccountId': savings,
              'fromAccountId': card,
              'amount': _money(5000),
              'target': {'type': 'cushion'},
            });

            await undo(later);

            expect(await purposeOf(first), 'largeOther');
            expect(await purposeOf(later), null);
            expect(await large(), [later]);
          },
        );
      }

      Future<String> addGift([String date = '2026-12-30']) async {
        final added = await send('addPlanItem', {
          'kind': 'yearlyEvent',
          'data': {
            'type': 'yearlyEvent',
            'name': 'Gift',
            'amount': _money(30000),
            'date': date,
            'repeats': true,
          },
          'effectiveFrom': '2026-12-24',
        });

        return (added! as Json)['itemId']! as String;
      }

      for (final isEvent in [true, false]) {
        final name = isEvent ? 'an event' : 'a payment';
        final type = isEvent ? 'eventSpend' : 'paymentPaid';

        Future<(String, Json)> addItem() async {
          final item = isEvent ? await addGift() : rent;

          return (
            item,
            isEvent
                ? <String, Object?>{'type': type, 'itemId': item}
                : payment(),
          );
        }

        for (final decision in ['merge', 'different']) {
          test('$name that is deleted stays with the first one that has its '
              'own, the entry waits: $decision', () async {
            final (item, purpose) = await addItem();
            final first = await notify(-30000);
            await assign(first, _largeOther);
            final later = await enter(-30000, assignment: purpose);
            if (decision == 'merge') await resolve(later, 'merge');

            await delete(item);
            await (decision == 'merge'
                ? undo(later)
                : resolve(later, 'different'));

            expect(await purposeOf(first), 'largeOther');
            expect(await purposeOf(later), null);
            expect(await large(), [later]);
            final (balance, _, everyday, _) = await numbers();
            // What waits is spent, but once.
            expect((balance, everyday), (40000, 30000));
          });
        }

        test('$name that is deleted stays with the first one that has got it, '
            'as with any other expense', () async {
          /// The feed, but the ids and the rev.
          Future<(String, List<Object?>)> play({required bool isMerged}) async {
            final (item, purpose) = await addItem();
            final first = await notify(-30000);
            final String later;

            if (isMerged) {
              later = await enter(-30000, assignment: purpose);
              await resolve(later, 'merge');
              await delete(item);
              final before = await row(first, 'assignment::text');
              await undo(later);
              expect(await row(first, 'assignment::text'), before);
            } else {
              await assign(first, purpose);
              await delete(item);
              later = await enter(-30000, intent: 'review');
              await resolve(later, 'different');
            }

            expect(await purposeOf(first), type);
            expect(await purposeOf(later), null);
            expect(await large(), [later]);

            final today = '${server.clock.now()}'.substring(0, 10);
            final json = (await server.sync(token, feedFor: today)).json!;
            final feed = {...json['feed']! as Json}..remove('rev');

            return (
              jsonEncode(feed).replaceAll(
                RegExp('[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}'),
                'id',
              ),
              [await numbers()],
            );
          }

          final (merged, [numbersOf]) = await play(isMerged: true);
          final (balance, _, everyday, waiting) =
              numbersOf! as (int, int, int, int);
          // What waits is spent, but once.
          expect((balance, everyday, waiting), (40000, 30000, 1));
          await start();
          await addPlan();
          final (usual, [usualNumbers]) = await play(isMerged: false);

          expect(numbersOf, usualNumbers);
          expect(merged, usual);
        });
      }

      test('a payment that is deleted stays with the first one when the entry '
          'can be another one too', () async {
        final first = await notify(-30000);
        final later = await enter(-30000, assignment: payment());
        await resolve(later, 'merge');
        final other = await notify(-30000);
        await delete(rent);

        await undo(later);

        expect(await purposeOf(first), 'paymentPaid');
        expect(await pairs(), [(later, other)]);

        await resolve(later, 'different');

        expect(await purposeOf(first), 'paymentPaid');
        expect(await purposeOf(later), null);
        expect(await large(), unorderedEquals([other, later]));
      });

      test('money that a goal has not any more stays with the first '
          'one', () async {
        final first = await notify(-5000);
        final later = await enter(-5000, assignment: toTrip);
        await resolve(later, 'merge');
        await enter(-4000, account: savings, assignment: fromTrip());
        expect((await feed()).savings.single.accumulated.minor, 1000);

        await undo(later);

        expect((await feed()).savings.single.accumulated.minor, 1000);
        expect(await purposeOf(first), 'toSavings');
        expect(await large(), [later]);
      });

      for (final (name, amount, purpose) in [
        ('a payment', -30000, null),
        ('another purpose', -25000, _largeOther),
      ]) {
        test('$name of a closed period stays, the entry waits', () async {
          final first = await notify(amount);
          final later = await enter(amount, assignment: purpose ?? payment());
          await resolve(later, 'merge');
          server.clock.advance(const Duration(days: 22));
          await send('confirmPayout', {
            'expectedDate': '2027-01-15',
            'amount': _money(100000),
            'actualDate': '2027-01-15',
            'closingMarks': <Object>[],
          });
          final was = await purposeOf(first);
          final periods = await server.rows(
            'SELECT allocation FROM periods ORDER BY start_date',
          );

          await undo(later);

          expect(was, isNotNull);
          expect(await purposeOf(first), was);
          expect(await purposeOf(later), null);
          expect(await large(), [later]);
          expect(
            await server.rows(
              'SELECT allocation FROM periods ORDER BY start_date',
            ),
            periods,
          );
        });
      }

      test('the purpose stays when only the first one is of a closed '
          'period', () async {
        server.clock.advance(const Duration(days: 22));
        final first = await notify(-25000, at: '2027-01-14 23:00');
        final later = await enter(
          -25000,
          at: '2027-01-15 09:00',
          assignment: _largeOther,
        );
        await resolve(later, 'merge');
        await send('confirmPayout', {
          'expectedDate': '2027-01-15',
          'amount': _money(100000),
          'actualDate': '2027-01-15',
          'closingMarks': <Object>[],
        });

        await undo(later);

        expect(await purposeOf(first), 'largeOther');
        expect(await purposeOf(later), null);
        expect(await large(), [later]);
      });

      test('without a word of the merge nothing changes for the first '
          'one', () async {
        final first = await notify(-25000);
        final later = await enter(-25000, assignment: _largeOther);
        await resolve(later, 'merge');
        // As if the server had not kept them.
        await server.rows('DELETE FROM applied_commands');
        await server.rows("DELETE FROM review_items WHERE kind = 'duplicate'");

        await undo(later);

        expect(await purposeOf(first), 'largeOther');
        expect(await purposeOf(later), null);
        expect(await large(), isEmpty);
      });

      for (var seed = 0; seed < 20; seed++) {
        test('the numbers are as if they were never merged, seed '
            '$seed', () async {
          /// The feed after the same records and answers, but the ids. What the
          /// merge gives to the first one and cannot take back is given to it by
          /// the user, when it is not merged.
          Future<List<Object?>> play({required bool isMerged}) async {
            final random = Random(seed);
            const at = '2027-01-16 12:00';
            final gift = await addGift('2027-01-28');
            server.clock.advance(const Duration(days: 23));
            await send('confirmPayout', {
              'expectedDate': '2027-01-15',
              'amount': _money(100000),
              'actualDate': '2027-01-15',
              'closingMarks': <Object>[],
            });
            final deleted = [
              for (final item in [rent, gift])
                if (random.nextBool()) item,
            ];

            final purposes = [
              _largeOther,
              {'type': 'peopleUnexpected'},
              {...payment(), 'occurrence': '2027-01-26'},
              {'type': 'eventSpend', 'itemId': gift},
              null,
              null,
            ]..shuffle(random);
            final laters = <String>[];
            final similar = <int>[];

            for (final (i, purpose) in purposes.indexed) {
              final amount = -(1 + i) * [100, 9000][random.nextInt(2)];
              final intent = random.nextBool() ? 'review' : 'everyday';
              final isFirstByHand = random.nextInt(4) == 0;
              final hasOwn = random.nextInt(4) == 0;
              final isLost = deleted.contains(purpose?['itemId']);
              if (random.nextBool() && !isFirstByHand) similar.add(amount);

              if (isFirstByHand) {
                await enter(
                  amount,
                  at: at,
                  intent: intent,
                  assignment: purpose,
                );
                laters.add(await notify(amount, at: at));
                continue;
              }

              final first = await notify(amount, at: at);
              if (hasOwn) await assign(first, _largeOther);

              if (isLost && !isMerged) {
                if (!hasOwn) await assign(first, purpose!);

                laters.add(await enter(amount, at: at, intent: 'review'));
              } else {
                laters.add(
                  await enter(
                    amount,
                    at: at,
                    intent: intent,
                    assignment: purpose,
                  ),
                );
              }
            }

            final byHand = await enter(-5000, at: at, assignment: toTrip);
            laters.add(await notify(-5000, at: at));
            expect((await pairs()).last, (laters.last, byHand));

            if (isMerged) {
              for (final later in [...laters]..shuffle(random)) {
                await resolve(later, 'merge');
              }
            }

            for (final amount in similar) {
              await notify(amount, at: at);
            }

            for (final item in deleted) {
              await delete(item, from: '2027-01-16');
            }

            for (final later in laters) {
              await (isMerged ? undo(later) : resolve(later, 'different'));
            }

            // Those that can be the third one too.
            expect(await pairs(), hasLength(similar.length));

            for (final (later, _) in await pairs()) {
              await resolve(later, 'different');
            }

            final view = await feed();

            return [
              await numbers(),
              view.current.allocation!.free.minor,
              view.savings.single.accumulated.minor,
              for (final row in await server.rows("""
                SELECT t.source, t.amount, t.kind,
                  coalesce(r.assignment, t.assignment)->>'type'
                FROM transactions t
                LEFT JOIN transfers r ON r.id = t.transfer_id
                ORDER BY 1, 2, 3, 4
              """))
                '$row',
              for (final row in await server.rows("""
                SELECT t.amount, t.source FROM review_items i
                JOIN transactions t ON t.id = i.transaction_id
                WHERE i.status = 'waiting' ORDER BY 1, 2
              """))
                '$row',
            ];
          }

          final merged = await play(isMerged: true);
          await start();
          await addPlan();

          expect(merged, await play(isMerged: false));
        });
      }
    });

    test('a cancelled hold that has paid waits for nothing', () async {
      final hold = await notify(-30000, isHold: true);
      await assign(hold, _largeOther);
      await assign(hold, payment());

      await send('resolveHold', {
        'transactionId': hold,
        'decision': 'cancelled',
      });

      expect(await paidBy(), isEmpty);
      expect(await large(), isEmpty);
      expect((await numbers()).$1, 100000);
    });

    test('a payment that was entered goes to the notification', () async {
      final first = await notify(-30000);
      final later = await enter(-30000, assignment: payment());
      expect(await pairs(), [(later, first)]);
      expect(await paidBy(), isEmpty);

      await resolve(later, 'merge');

      expect(await paidBy(), [first]);
      expect(await large(), isEmpty);
    });

    test('money from outside stays so with its duplicate', () async {
      await send('saveNotificationSource', {
        'package': _bank,
        'appLabel': 'Bank',
        'accountId': savings,
        'silenceDays': 3,
        'warningHidden': false,
      });
      final gift = await enter(5000, account: savings, intent: 'review');
      await assign(gift, {...toTrip, 'from': 'outside'});
      Future<Object?> stored() async =>
          (await server.rows("SELECT assignment->>'from' FROM transfers"))
              .map((row) => row.single)
              .toList();

      final later = await notify(5000);
      expect(await pairs(), [(later, gift)]);
      await resolve(later, 'merge');

      expect(await stored(), ['outside']);
      expect((await feed()).savings.single.accumulated.minor, 5000);
      // An expense of the same amount is not its other side.
      final spent = await enter(-5000);
      expect(await stored(), ['outside']);
      expect(await row(spent, 'transfer_id'), [null]);

      await send('unmerge', {'transactionId': later});
      expect(await stored(), contains('outside'));
      expect((await feed()).savings.single.accumulated.minor, 5000);
    });

    test('a debit that was a possible duplicate and fits only money from '
        'outside is asked about, no rule takes it', () async {
      server.clock.advance(const Duration(days: 6));
      await send('saveTransferRule', {
        'toAccountId': savings,
        'amount': _money(5000),
        'target': {'type': 'goal', 'itemId': trip},
      });
      final first = await enter(-5000, assignment: _largeOther);
      final later = await notify(-5000, at: '12-26 12:00');
      expect(await pairs(), [(later, first)]);
      final gift = await enter(
        5000,
        account: savings,
        assignment: {...toTrip, 'from': 'outside'},
        at: '12-29 12:00',
      );

      await resolve(later, 'different');

      expect(await large(), [later]);
      expect(await row(later, 'transfer_id'), [null]);
      expect(await row(gift, 'transfer_id IS NOT NULL'), [true]);
    });

    test(
      'what was for people stays, a late expense counts by itself',
      () async {
        await send('recordBalance', {
          'accountId': card,
          'amount': _money(70000),
          'kind': 'available',
          'at': moment('14:00'),
        });
        final [unknown] = await large();
        await assign(unknown! as String, {'type': 'peopleUnexpected'});

        await enter(-25000);

        expect(await row(unknown as String, 'remaining'), [-30000]);
        expect(await large(), hasLength(1));
        expect((await numbers()).$1, 70000);
      },
    );
  });

  group('a difference that the user has confirmed', () {
    late String rent;

    setUp(() async {
      await send('addPlanItem', {
        'kind': 'incomeSchedule',
        'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
        'effectiveFrom': '2026-12-24',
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
        'effectiveFrom': '2026-12-24',
      });
      rent = (item! as Json)['itemId']! as String;
    });

    Future<String> unknown(int left, {String at = '14:00'}) async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(left),
        'kind': 'available',
        'at': moment(at),
      });

      return (await large()).last! as String;
    }

    Future<String> paid() async {
      final id = await unknown(70000);
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-26',
        'mark': 'paid',
        'transactionId': id,
      });

      return id;
    }

    /// What it is and what it is worth, with its mark and its history.
    Future<Object> stored(String id) async => [
      await server.rows(
        'SELECT amount, remaining, assignment::text, transfer_id::text '
        "FROM transactions WHERE id = '$id'",
      ),
      await server.rows(
        "SELECT m::text FROM item_marks m WHERE transaction_id = '$id'",
      ),
      await server.rows(
        "SELECT h::text FROM transaction_history h WHERE transaction_id = '$id' "
        'ORDER BY rev',
      ),
      await server.rows('SELECT p::text FROM payouts p ORDER BY id'),
      await server.rows(
        "SELECT p::text FROM periods p WHERE status = 'closed' ORDER BY id",
      ),
    ];

    /// The unknown differences that wait.
    Future<List<Object?>> differences() async => [
      for (final row in await server.rows('''
        SELECT t.remaining FROM review_items r
        JOIN transactions t ON t.id = r.transaction_id
        WHERE r.kind = 'discrepancy' AND r.status = 'waiting' ORDER BY r.rev
      '''))
        row.single,
    ];

    for (final isEntered in [true, false]) {
      final name = isEntered ? 'an entry by hand' : 'a notification';

      test('as a payment stays, $name counts by itself', () async {
        final payment = await paid();
        final before = await stored(payment);
        final (balance, canSpend, everyday, waiting) = await numbers();

        await (isEntered ? enter(-25000) : notify(-25000));

        expect(await stored(payment), before);
        expect(await pairs(), isEmpty);
        expect(await differences(), [25000]);
        expect(await numbers(), (
          balance,
          canSpend,
          everyday,
          waiting + (isEntered ? 1 : 2),
        ));

        // The rent itself is still the same as the unknown one.
        final real = await notify(-30000, at: '13:00');
        expect(await pairs(), [(real, payment)]);
        await resolve(real, 'merge');
        expect(await differences(), [25000]);
      });
    }

    test('stays without a question for a small one', () async {
      final payment = await paid();
      final before = await stored(payment);
      final numbersBefore = await numbers();

      await notify(-300);

      expect(await stored(payment), before);
      expect(await differences(), isEmpty);
      expect(await numbers(), numbersBefore);
    });

    test('as a payout stays what the payout was', () async {
      server.clock.advance(const Duration(days: 22));
      final inflow = await unknown(300000, at: '2027-01-15 14:00');
      await send('confirmPayout', {
        'expectedDate': '2027-01-15',
        'amount': _money(200000),
        'actualDate': '2027-01-15',
        'transactionId': inflow,
        'closingMarks': <Object>[],
      });
      final before = await stored(inflow);
      final (balance, canSpend, everyday, _) = await numbers();

      await notify(199900, at: '2027-01-15 12:00');

      expect(await stored(inflow), before);
      expect(await differences(), [-199900]);
      expect(await numbers(), (balance, canSpend, everyday, 2));
    });

    for (final (name, assignment) in [
      ('as a payment', null),
      ('as large', _largeOther),
    ]) {
      test('$name stays in a closed period', () async {
        final String id;

        if (assignment == null) {
          id = await paid();
        } else {
          id = await unknown(70000);
          await send('assign', {'transactionId': id, 'assignment': assignment});
        }

        server.clock.advance(const Duration(days: 22));
        await send('confirmPayout', {
          'expectedDate': '2027-01-15',
          'amount': _money(100000),
          'actualDate': '2027-01-15',
          'closingMarks': <Object>[],
        });
        final before = await stored(id);
        final (balance, canSpend, everyday, _) = await numbers();

        final late = await enter(-25000, at: '12-24 12:00');

        expect(await stored(id), before);
        expect(await differences(), [25000]);
        expect(await numbers(), (balance, canSpend, everyday, 1));

        await send('deleteTransaction', {'transactionId': late});
        expect(await stored(id), before);
        expect(await differences(), isEmpty);
      });
    }

    for (final isPaid in [true, false]) {
      final name = isPaid ? 'as a payment' : 'as large';

      test('$name, different from one of the same amount, stays', () async {
        final String id;

        if (isPaid) {
          id = await paid();
        } else {
          id = await unknown(70000);
          await send('assign', {
            'transactionId': id,
            'assignment': _largeOther,
          });
        }

        final before = await stored(id);
        final late = await enter(-30000, intent: 'review');
        await resolve(late, 'different');

        expect(await stored(id), before);
        expect(await differences(), [30000]);

        await send('deleteTransaction', {'transactionId': late});
        expect(await differences(), isEmpty);
      });
    }

    test('makes a difference as soon as it is confirmed', () async {
      final id = await unknown(70000);
      // Not of the same sign, so it is no part of the unknown expense.
      await enter(25000);
      expect(await differences(), [-30000]);

      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-26',
        'mark': 'paid',
        'transactionId': id,
      });

      expect(await row(id, 'remaining'), [-30000]);
      expect(await differences(), [-25000]);
    });

    test('makes one difference of all late ones', () async {
      await paid();
      await enter(-25000);
      await enter(-21000, at: '13:00');
      expect(await differences(), [46000]);

      final [difference] = await large();
      await send('assign', {
        'transactionId': difference,
        'assignment': {'type': 'otherIncome'},
      });

      expect(await row(difference! as String, 'remaining'), [46000]);
      expect(await differences(), isEmpty);
    });

    test('makes a difference that is never of the other sign', () async {
      await paid();
      final expense = await enter(-25000);
      final [difference] = await large();
      await send('assign', {
        'transactionId': difference,
        'assignment': {'type': 'otherIncome'},
      });
      await enter(20000, at: '13:00');
      expect(await row(difference! as String, 'remaining'), [5000]);

      await send('deleteTransaction', {'transactionId': expense});

      // -300.00 is the rent and 200.00 came, so 200.00 more is gone.
      expect(await row(difference as String, 'remaining'), [0]);
      expect(await differences(), [-20000]);
    });

    group('has its amount back', () {
      late String id;

      setUp(() async => id = await unknown(70000));

      Future<void> confirmAsLarge() =>
          send('assign', {'transactionId': id, 'assignment': _largeOther});

      for (final isWaiting in [true, false]) {
        final name = isWaiting ? 'while it waits' : 'once it is large';

        test('when the late one is deleted $name', () async {
          if (!isWaiting) await confirmAsLarge();
          final before = await numbers();
          final late = await enter(-35000);
          expect(await row(id, 'remaining'), [0]);

          await send('deleteTransaction', {'transactionId': late});

          expect(await row(id, 'remaining'), [-30000]);
          expect(await numbers(), before);
          expect(await differences(), [if (isWaiting) -30000]);
        });

        test('when the late hold is cancelled $name', () async {
          if (!isWaiting) await confirmAsLarge();
          final before = await numbers();
          final late = await notify(-4500, isHold: true);
          expect(await row(id, 'remaining'), [-25500]);

          await send('resolveHold', {
            'transactionId': late,
            'decision': 'cancelled',
          });

          expect(await row(id, 'remaining'), [-30000]);
          expect(await numbers(), before);
        });
      }

      test('as far as the corrected late one leaves', () async {
        final late = await enter(-4500);
        await send('editTransaction', {
          'transactionId': late,
          'amount': _money(-5500),
        });
        expect(await row(id, 'remaining'), [-24500]);

        // It was after the balance.
        await send('editTransaction', {'transactionId': late, 'time': '15:00'});
        expect(await row(id, 'remaining'), [-30000]);
      });

      test('not when it was confirmed as less', () async {
        final late = await enter(-25000);
        await send('markPayment', {
          'itemId': rent,
          'occurrence': '2026-12-26',
          'mark': 'paid',
          'transactionId': id,
        });
        final before = await stored(id);

        await send('deleteTransaction', {'transactionId': late});

        expect(await stored(id), before);
        expect(await differences(), [-25000]);
      });

      test('as far as the bank corrects the late one', () async {
        final sourceRef = server.random.uuid();
        await send('recordNotification', {
          'sourceRef': sourceRef,
          'notificationKey': _key,
          'package': _bank,
          'postedAt': moment('12:00'),
        });
        final [[item]] = await server.rows(
          "SELECT id::text FROM review_items WHERE kind = 'unrecognized'",
        );
        await enter(-4500, replaces: item! as String);
        expect(await row(id, 'remaining'), [-25500]);

        final known = await notify(-5500, sourceRef: sourceRef);
        expect(await row(id, 'remaining'), [-25500]);
        await resolve(known, 'merge');
        expect(await row(id, 'remaining'), [-24500]);

        await send('unmerge', {'transactionId': known});
        expect(await row(id, 'remaining'), [-20000]);
      });

      test('whatever came and went, and in any order', () async {
        await confirmAsLarge();
        final first = await enter(-25000);
        await enter(-10000, at: '13:00');
        expect(await row(id, 'remaining'), [0]);
        await send('deleteTransaction', {'transactionId': first});
        expect(await row(id, 'remaining'), [-20000]);

        final larger = await enter(-35000);
        expect(await row(id, 'remaining'), [0]);
        await send('deleteTransaction', {'transactionId': larger});
        expect(await row(id, 'remaining'), [-20000]);
      });

      test('for one of two that may be the same', () async {
        await enter(-4500);
        final same = await notify(-4500);
        await resolve(same, 'merge');
        final next = await notify(-4500, key: _otherKey);
        expect(await pairs(), isEmpty);
        expect(await row(id, 'remaining'), [-21000]);

        await send('unmerge', {'transactionId': same});
        // Now it is the next one that can be the entry by hand.
        expect([for (final (later, _) in await pairs()) later], [next]);
        expect(await row(id, 'remaining'), [-21000]);

        await resolve(next, 'different');
        expect(await row(id, 'remaining'), [-16500]);
      });
    });

    test('of a posted balance does not have a late hold in it', () async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(70000),
        'kind': 'posted',
        'at': moment('14:00'),
      });
      final [id] = await large();

      await notify(-10000, isHold: true);

      expect(await row(id! as String, 'remaining'), [-30000]);
      expect((await numbers()).$1, 60000);
    });

    test('stays when a balance of before comes after it', () async {
      final id = await unknown(70000);
      await enter(-10000, at: '10:00');
      expect(await row(id, 'remaining'), [-20000]);

      await send('recordBalance', {
        'accountId': card,
        'amount': _money(90000),
        'kind': 'available',
        'at': moment('12:00'),
      });

      expect(await row(id, 'remaining'), [-20000]);
    });

    // Whichever of the two has the lower id.
    for (final skipped in [0, 6]) {
      test('has both phones in place of a deleted entry, $skipped', () async {
        final entered = await enter(-10000);
        for (var i = 0; i < skipped; i++) {
          server.random.uuid();
        }
        await notify(-10000);
        await notify(-10000, by: secondPhone);
        final id = await unknown(60000);

        await send('deleteTransaction', {'transactionId': entered});

        expect(await row(id, 'remaining'), [-30000]);
        expect((await numbers()).$1, 60000);
      });
    }

    for (final isMerged in [true, false]) {
      final name = isMerged ? 'is' : 'may be';

      test('has the second phone too when the first $name it', () async {
        final payment = await paid();
        final first = await notify(-30000);
        expect(await pairs(), [(first, payment)]);
        if (isMerged) await resolve(first, 'merge');

        final second = await notify(-30000, by: secondPhone);

        expect(await pairs(), [
          if (!isMerged) (first, payment),
          (second, payment),
        ]);
        expect((await numbers()).$1, 70000);
        if (!isMerged) await resolve(first, 'merge');
        await resolve(second, 'merge');
        expect(await pairs(), isEmpty);
        expect(await differences(), isEmpty);
      });

      test('has the posting too when the hold $name it', () async {
        final payment = await paid();
        final hold = await notify(-30000, at: '11:00', isHold: true);
        if (isMerged) await resolve(hold, 'merge');

        final posting = await notify(-30000, at: '13:00');

        expect((await pairs()).last, (posting, payment));
        if (!isMerged) await resolve(hold, 'merge');
        await resolve(posting, 'merge');
        expect(await differences(), isEmpty);
        expect((await numbers()).$1, 70000);
      });
    }

    test(
      'knows a purchase that the phone shows instead of the entry',
      () async {
        final entered = await enter(-10000);
        final id = await unknown(60000);
        await notify(-10000);

        await send('deleteTransaction', {'transactionId': entered});

        expect(await row(id, 'remaining'), [-30000]);
        expect((await numbers()).$1, 60000);
      },
    );

    test('has the phone too in place of an entry it did not know', () async {
      final entered = await enter(-10000, at: '15:00');
      final id = await unknown(60000);
      await send('editTransaction', {
        'transactionId': entered,
        'time': '12:00',
      });
      expect(await row(id, 'remaining'), [-30000]);
      await notify(-10000);

      await send('deleteTransaction', {'transactionId': entered});

      expect(await row(id, 'remaining'), [-30000]);
      expect((await numbers()).$1, 60000);
    });

    test('is explained as far as a balance before it says', () async {
      final id = await unknown(70000);
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(90000),
        'kind': 'available',
        'at': moment('12:00'),
      });

      // 100.00 were missing by noon.
      await enter(-25000, at: '11:00');
      expect(await row(id, 'remaining'), [-20000]);
      await enter(-15000, at: '13:00');
      expect(await row(id, 'remaining'), [-5000]);
    });

    test('stays apart from what was called different when undone', () async {
      final id = await unknown(70000);
      await send('assign', {'transactionId': id, 'assignment': _largeOther});
      final other = await notify(-30000);
      expect(await pairs(), [(other, id)]);
      await resolve(other, 'different');

      await send('unassign', {'transactionId': id, 'assignment': _largeOther});

      expect(await differences(), unorderedEquals([-30000, 30000]));
      expect((await numbers()).$1, 70000);
    });

    test('keeps the second answer when the first one is undone', () async {
      final id = await unknown(70000);
      await send('assign', {'transactionId': id, 'assignment': _largeOther});
      await enter(-55000);
      final [inflow] = await large();
      await send('assign', {
        'transactionId': inflow,
        'assignment': {'type': 'otherIncome'},
      });

      await send('unassign', {'transactionId': id, 'assignment': _largeOther});

      expect(await row(id, 'remaining'), [0]);
      expect(await row(inflow! as String, 'remaining'), [25000]);
      expect((await numbers()).$1, 70000);
    });

    test('is not offered again to one that was called different', () async {
      final payment = await paid();
      await resolve(await notify(-30000), 'merge');
      final other = await notify(-30000, by: secondPhone);
      expect(await pairs(), [(other, payment)]);

      await resolve(other, 'different');

      expect(await pairs(), isEmpty);
      expect((await numbers()).$1, 70000);
    });

    test('does not wait again when nothing is left of it', () async {
      final id = await unknown(70000);
      await send('assign', {'transactionId': id, 'assignment': _largeOther});
      await enter(-40000);
      expect(await row(id, 'remaining'), [0]);

      await send('unassign', {'transactionId': id, 'assignment': _largeOther});

      expect(await differences(), isEmpty);
      expect((await numbers()).$4, 0);
    });

    test('is not in a balance that was not compared', () async {
      final id = await unknown(70000);
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(75000),
        'kind': 'available',
        'at': moment('12:00'),
      });

      await enter(-25000, at: '11:00');

      expect(await row(id, 'remaining'), [-5000]);
      expect((await numbers()).$1, 70000);
    });

    test('knows the records that were there before it', () async {
      final entered = await enter(-10000);
      final waiting = await notify(-10000);
      expect(await pairs(), [(waiting, entered)]);
      // 100.00 of 700.00 are known.
      final id = await unknown(30000);
      expect(await row(id, 'remaining'), [-60000]);
      await send('assign', {'transactionId': id, 'assignment': _largeOther});

      final late = await notify(-10000, at: '13:00', key: _otherKey);
      expect(await row(id, 'remaining'), [-50000]);

      await resolve(waiting, 'different');
      expect(await pairs(), [(late, entered)]);
      await resolve(late, 'different');

      expect(await row(id, 'remaining'), [-40000]);
      expect(await numbers(), (30000, 0, 30000, 0));
    });

    for (final isDifferent in [true, false]) {
      final name = isDifferent ? 'not one that is different' : 'one';

      test('knows $name that waited for a deleted one', () async {
        final entered = await enter(-10000);
        final waiting = await notify(-10000);
        final id = await unknown(30000);
        await send('assign', {'transactionId': id, 'assignment': _largeOther});
        if (isDifferent) await resolve(waiting, 'different');

        await send('deleteTransaction', {'transactionId': entered});

        expect(await row(id, 'remaining'), [isDifferent ? -50000 : -60000]);
      });
    }

    test('does not know one that was after it and is moved', () async {
      final late = await enter(-10000, at: '15:00');
      final id = await unknown(70000);
      expect(await row(id, 'remaining'), [-30000]);

      await send('editTransaction', {'transactionId': late, 'time': '13:00'});

      expect(await row(id, 'remaining'), [-20000]);
      expect(await numbers(), (70000, 40000, 30000, 1));
    });

    for (var seed = 0; seed < 20; seed++) {
      test('stays with any late ones, seed $seed', () async {
        final random = Random(seed);
        final isPayout = seed.isOdd;
        final String confirmed;
        final sign = isPayout ? 1 : -1;
        final day = isPayout ? '2027-01-15' : '2026-12-24';

        if (isPayout) {
          server.clock.advance(const Duration(days: 22));
          confirmed = await unknown(300000, at: '$day 14:00');
          await send('confirmPayout', {
            'expectedDate': '2027-01-15',
            'amount': _money(200000),
            'actualDate': '2027-01-15',
            'transactionId': confirmed,
            'closingMarks': <Object>[],
          });
        } else {
          confirmed = await paid();
        }

        final before = await stored(confirmed);
        final (balance, canSpend, everyday, _) = await numbers();
        final late = <String, bool>{};

        for (var i = 0; i < 10; i++) {
          // All of different amounts, and all from the threshold.
          final amount = sign * (20000 + 1000 * i + 10 * random.nextInt(50));
          final at = '$day 1${random.nextInt(4)}:${10 + i}';
          final entries = late.keys.toList();

          switch (random.nextInt(5)) {
            case 0 || 1:
              late[await enter(amount, at: at)] = false;
            case 2:
              late[await notify(amount, at: at, isHold: true)] = true;
            case 3 when entries.isNotEmpty:
              final id = entries[random.nextInt(entries.length)];
              await (late.remove(id)!
                  ? send('resolveHold', {
                      'transactionId': id,
                      'decision': 'cancelled',
                    })
                  : send('deleteTransaction', {'transactionId': id}));
            case 4 when late.containsValue(false):
              final id = entries.lastWhere((id) => !late[id]!);
              await send('editTransaction', {
                'transactionId': id,
                'amount': _money(amount),
              });
          }

          expect(await pairs(), isEmpty);
          expect(await stored(confirmed), before);
          // The balance has exactly what is recorded.
          expect(
            await server.rows('''
              SELECT coalesce(sum(coalesce(remaining, amount)), 0)::int
              FROM transactions WHERE id <> '$confirmed'
                AND deleted_at IS NULL AND status <> 'cancelled'
            '''),
            [
              [0],
            ],
          );
          final (nowBalance, nowCanSpend, nowEveryday, _) = await numbers();
          expect(
            (nowBalance, nowCanSpend, nowEveryday),
            (balance, canSpend, everyday),
          );
        }
      });
    }
  });

  group('when the first one', () {
    test('is deleted, the other counts by the usual rules', () async {
      final first = await enter(-25000, intent: 'review');
      final second = await notify(-25000);
      final third = await notify(-25000, by: secondPhone);
      expect(await pairs(), [(second, first), (third, first)]);

      await send('deleteTransaction', {'transactionId': first});

      expect(await pairs(), [(third, second)]);
      expect(await large(), [second]);
      expect(await numbers(), (75000, 75000, 25000, 2));
    });

    test('is corrected, they are compared again', () async {
      final first = await enter(-4500);
      final second = await notify(-4500);

      await send('editTransaction', {
        'transactionId': first,
        'amount': _money(-5500),
      });
      expect(await pairs(), isEmpty);
      expect(await numbers(), (90000, 90000, 10000, 0));

      expect(await row(second, 'merged_into'), [null]);
    });

    test('is merged, it cannot be deleted or corrected', () async {
      final first = await enter(-4500);
      await resolve(await notify(-4500), 'merge');

      for (final (type, change) in [
        ('deleteTransaction', const <String, Object?>{}),
        ('editTransaction', {'amount': _money(-1)}),
      ]) {
        await refuses(
          type,
          {'transactionId': first, ...change},
          'invalidPayload',
          {'field': 'payload.transactionId'},
        );
      }
    });

    test('is a notification, the entry by hand can be deleted', () async {
      final first = await notify(-4500);
      final entered = await enter(-4500);

      await send('deleteTransaction', {'transactionId': entered});

      expect(await pairs(), isEmpty);
      expect(await row(first, 'merged_into'), [null]);
      expect(await numbers(), (95500, 95500, 4500, 0));
    });
  });

  group('a purpose', () {
    late String goal;

    setUp(() async {
      final item = await send('addPlanItem', {
        'kind': 'goal',
        'data': {
          'type': 'goal',
          'name': 'Trip',
          'accountId': savings,
          'target': _money(500000),
          'kind': 'asap',
          'contribution': _money(1000),
        },
        'effectiveFrom': '2026-12-24',
      });
      goal = (item! as Json)['itemId']! as String;
    });

    Json toGoal(int amount) => {
      'type': 'toSavings',
      'splits': [
        {
          'target': {'type': 'goal', 'itemId': goal},
          'amount': _money(amount),
        },
      ],
    };

    Future<int> saved() async =>
        (await feed()).savings.single.accumulated.minor;

    test(
      'of an entry by hand waits with it and stays after the merge',
      () async {
        final first = await notify(-30000);
        final entered = await enter(-30000, assignment: toGoal(30000));
        expect(await pairs(), [(entered, first)]);
        expect(await saved(), 0);
        expect(await numbers(), (70000, 70000, 30000, 2));

        await resolve(entered, 'merge');

        expect(await saved(), 30000);
        expect(await large(), isEmpty);
        expect(await numbers(), (70000, 70000, 0, 0));
      },
    );

    test('of an entry by hand is there when they are different', () async {
      final first = await notify(-30000);
      final entered = await enter(-30000, assignment: toGoal(30000));

      await resolve(entered, 'different');

      expect(await saved(), 30000);
      expect(await large(), [first]);
      expect(await numbers(), (40000, 40000, 30000, 1));
    });

    test('that is not possible any more is dropped by the merge', () async {
      final first = await notify(-30000);
      final entered = await enter(-30000, assignment: toGoal(30000));
      await send('archiveGoal', {'goalId': goal});

      await resolve(entered, 'merge');

      expect(await row(first, 'assignment, transfer_id'), [null, null]);
      expect(await row(entered, 'merged_into::text'), [first]);
      expect(await large(), [first]);
      expect(await numbers(), (70000, 70000, 30000, 1));
    });

    test('of the first one is not replaced', () async {
      final first = await notify(-30000);
      await send('assign', {'transactionId': first, 'assignment': _largeOther});
      final entered = await enter(-30000, assignment: toGoal(30000));

      await resolve(entered, 'merge');

      expect(await saved(), 0);
      expect(await row(first, 'assignment'), [_largeOther]);
    });

    test('that is not possible any more waits in the review', () async {
      final first = await notify(-30000);
      final entered = await enter(-30000, assignment: toGoal(30000));
      await send('archiveGoal', {'goalId': goal});

      await resolve(entered, 'different');

      expect(await large(), unorderedEquals([first, entered]));
      expect(await numbers(), (40000, 40000, 60000, 2));
    });

    test('that is wrong is refused at once', () async {
      await notify(-30000);

      await refuses(
        'recordTransaction',
        entry(-30000, assignment: toGoal(29999)),
        'splitMismatch',
      );
    });

    test('of a transfer does not get another amount', () async {
      final sourceRef = server.random.uuid();
      await send('recordNotification', {
        'sourceRef': sourceRef,
        'notificationKey': _key,
        'package': _bank,
        'postedAt': moment('12:00'),
      });
      final [[item]] = await server.rows('SELECT id::text FROM review_items');
      final entered = await enter(-30000, replaces: item! as String);
      await send('assign', {
        'transactionId': entered,
        'assignment': toGoal(30000),
      });
      final late = await notify(-30100, sourceRef: sourceRef);

      await refuses('resolveDuplicate', {
        'reviewItemId': await itemOf(late),
        'decision': 'merge',
      }, 'splitMismatch');

      // Without the purpose it does.
      await send('unassign', {
        'transactionId': entered,
        'assignment': toGoal(30000),
      });
      await resolve(late, 'merge');
      expect(await numbers(), (69900, 69900, 30100, 1));
      expect(await saved(), 0);
    });

    group('of everyday spending is stronger than a rule', () {
      /// A deleted transfer: its sides were two transactions.
      Future<void> keepApart() async {
        final debit = await enter(-4000);
        final credit = await enter(4000, account: savings);
        await send('deleteTransaction', {
          'transactionId': debit,
          'otherSideId': credit,
        });
      }

      Future<void> addRule({String? from}) => send('saveTransferRule', {
        'toAccountId': savings,
        'fromAccountId': ?from,
        'amount': _money(4000),
        'target': {'type': 'goal', 'itemId': goal},
      });

      for (final (name, free) in [
        ('different', (String id) => resolve(id, 'different')),
        (
          'unmerged',
          (String id) async {
            await resolve(id, 'merge');
            await send('unmerge', {'transactionId': id});
          },
        ),
        (
          'the hold is cancelled',
          (String id) async {
            final [(_, hold)] = await pairs();
            await send('resolveHold', {
              'transactionId': hold,
              'decision': 'cancelled',
            });
          },
        ),
      ]) {
        test('also when it counts again: $name', () async {
          await keepApart();
          await notify(-4000, isHold: true);
          final entered = await enter(-4000);
          await addRule(from: card);
          expect(await pairs(), hasLength(1));

          await free(entered);

          expect(await pairs(), isEmpty);
          expect(await row(entered, 'transfer_id'), [null]);
          expect(await saved(), 0);
        });
      }

      test('but a notification says nothing about it', () async {
        await keepApart();
        await addRule(from: card);

        final notified = await notify(-4000);

        expect(await row(notified, 'transfer_id IS NOT NULL'), [true]);
        expect(await saved(), 4000);
      });

      test('also when it is merged into the word of the bank', () async {
        await keepApart();
        final notified = await notify(-4000);
        await resolve(await enter(-4000), 'merge');
        await addRule();

        final credit = await enter(4000, account: savings, intent: 'review');

        // The rule sees only the other side.
        expect(await row(credit, 'transfer_id IS NOT NULL'), [true]);
        expect(await row(notified, 'transfer_id'), [null]);
      });
    });

    test('a merge does not put the money aside twice', () async {
      final entered = await enter(-30000, assignment: toGoal(30000));
      final first = await notify(-30000);
      final second = await notify(-30000, by: secondPhone);
      expect(await saved(), 30000);

      await resolve(first, 'merge');
      await resolve(second, 'merge');
      expect(await saved(), 30000);
      expect(await numbers(), (70000, 70000, 0, 0));

      await send('unmerge', {'transactionId': first});
      expect(await saved(), 30000);
      expect(await row(entered, 'transfer_id IS NOT NULL'), [true]);
      expect(await large(), [first]);
      expect(await numbers(), (40000, 40000, 30000, 1));
    });
  });

  test('the other device gets every change', () async {
    final replica = <String, Json?>{};
    var since = 0;

    /// What a device has that asks only for the news is what a new one gets.
    Future<void> check(String when) async {
      final news = SyncBatch.fromJson(
        (await server.sync(token, since: since)).json,
      );
      since = news.rev;

      for (final change in news.changes) {
        replica[change.id] = change.row;
      }

      final all = SyncBatch.fromJson((await server.sync(token)).json).changes;

      for (final change in all) {
        expect(
          replica[change.id],
          change.row,
          reason: '$when, ${change.entity}',
        );
      }
    }

    final entered = await enter(-4500);
    final hold = await notify(-4500, isHold: true);
    await check('recorded');
    await resolve(hold, 'merge');
    await check('merged');
    await send('unmerge', {'transactionId': hold});
    await check('unmerged');

    for (final decision in ['keep', 'cancelled']) {
      await send('resolveHold', {'transactionId': hold, 'decision': decision});
      await check(decision);
    }

    await notify(-4500);
    await check('recorded again');
    await send('deleteTransaction', {'transactionId': entered});
    await check('deleted');
  });

  // Two independent counts: the bank, which knows only the purchases, and what
  // the answers of the user say. The bank gives its balances in the even ones,
  // in the odd ones the user also changes their mind.
  for (var seed = 0; seed < 30; seed++) {
    test('any order of records and decisions, seed $seed', () async {
      final random = Random(seed);
      final hasBalances = seed.isEven;
      final amounts = [
        for (var i = 0; i < 5; i++) [350, 350, 1200, 4500][random.nextInt(4)],
      ];
      final purchaseOf = <String, int>{};
      // By the answers: the one that counts for each record.
      final firstOf = <String, String>{};
      final labelled = <String>{};
      final records = <Future<void> Function()>[];
      var balance = 100000;

      for (final (i, amount) in amounts.indexed) {
        balance -= amount;
        final after = hasBalances && random.nextBool() ? balance : null;
        final isHeld = random.nextBool();
        final hour = '${10 + i}';
        final key = '$i' * 64;
        void add(Future<String> Function() record) => records.add(() async {
          final id = await record();
          purchaseOf[id] = i;
          firstOf[id] = id;
        });

        for (final phone in [token, if (random.nextBool()) secondPhone]) {
          Future<String> message(String at, {bool isHold = false}) => notify(
            -amount,
            at: '$hour:$at',
            isHold: isHold,
            balance: after,
            key: key,
            by: phone,
          );
          add(() => message('00', isHold: isHeld));
          if (isHeld && random.nextBool()) add(() => message('30'));
        }

        // The user looks at the clock later than the bank.
        if (random.nextInt(3) > 0) add(() => enter(-amount, at: '$hour:20'));
      }

      records.shuffle(random);

      Future<void> check(String step) async {
        if (hasBalances) return;

        final found = await pairs();
        final waiting = {for (final (later, _) in found) later};
        int sum(Iterable<String> ids) =>
            ids.fold(0, (sum, id) => sum + amounts[purchaseOf[id]!]);
        final counted = {...firstOf.values}.difference(waiting);
        final left = 100000 - sum(counted);
        expect(await numbers(), (
          left,
          left,
          sum(counted.difference(labelled)),
          found.length,
        ), reason: step);
      }

      Future<void> decide() async {
        for (
          var found = await pairs();
          found.isNotEmpty;
          found = await pairs()
        ) {
          final (later, first) = found[random.nextInt(found.length)];
          final isSame = purchaseOf[later] == purchaseOf[first];
          await resolve(later, isSame ? 'merge' : 'different');
          if (isSame) {
            firstOf.updateAll((_, id) => id == later ? first : id);
          }
          await check('$later is $first: $isSame');

          if (isSame && random.nextInt(4) == 0 && labelled.add(first)) {
            await send('assign', {
              'transactionId': first,
              'assignment': _largeOther,
            });
            await check('$first is large');
          }

          if (isSame && !hasBalances && random.nextInt(6) == 0) {
            await send('unmerge', {'transactionId': later});
            firstOf[later] = later;
            await check('$later is not $first');
          }
        }
      }

      for (final record in records) {
        await record();
        await check('recorded ${firstOf.keys.last}');
        if (random.nextInt(3) == 0) await decide();
      }
      await decide();
      if (!hasBalances) return;

      final counted = {...firstOf.values};
      expect([
        for (final id in counted) purchaseOf[id],
      ], unorderedEquals([for (var i = 0; i < amounts.length; i++) i]));
      final apart = labelled
          .where(counted.contains)
          .fold(0, (sum, id) => sum + amounts[purchaseOf[id]!]);
      expect(await numbers(), (balance, balance, 100000 - balance - apart, 0));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
