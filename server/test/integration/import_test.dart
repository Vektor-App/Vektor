import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/store/user_lock.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _bank = 'com.example.bank';

typedef Json = Map<String, Object?>;

const _largeOther = {'type': 'largeOther'};
const _cushion = {'type': 'cushion'};
const _text = "Coffee'); DROP TABLE imports; -- \u0007\t\"\\ \$1 😀 ";

Json _money(num euros) => {'minor': (euros * 100).round(), 'currency': 'EUR'};

/// 1000 is on the card and on the savings since 2026-12-24 00:00 UTC, the
/// threshold is 200, and a phone reads the app of the bank for the card. It is
/// December 28, 18:00.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String savings;
  late String template;
  late int files;

  Future<Object?> send(String type, Json payload) async {
    final reply = await server.command(token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  /// For example '2026-12-28 18:00', in UTC.
  void go(String moment) => server.clock.advance(
    DateTime.parse('${moment.replaceFirst(' ', 'T')}:00Z')
        .difference(server.clock.now()),
  );

  Future<String> createAccount(
    String type, {
    String role = 'primary',
    Json? balance,
  }) async {
    final result = await send('createAccount', {
      'name': type,
      'type': type,
      'currencyRole': role,
      'balance': balance ?? _money(1000),
    });

    return (result! as Json)['accountId']! as String;
  }

  Future<String> addTemplate(String login) async {
    final id = server.random.uuid();
    await server.rows('''
      INSERT INTO templates (user_id, id, kind, body, version)
      SELECT id, '$id', 'statement', '{}', 1 FROM users WHERE login = '$login'
    ''');

    return id;
  }

  /// The user of the test from here on.
  Future<void> signUp(String login) async {
    await server.createUser(login, _password);
    token = await server.token(login, _password);
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Etc/UTC',
      'thresholds': {'primary': _money(200)},
    });
    card = await createAccount('everyday');
    savings = await createAccount('savings');
    await send('updateSettings', {'setupStep': 'done'});
    await send('saveNotificationSource', {
      'package': _bank,
      'appLabel': 'Bank',
      'accountId': card,
      'silenceDays': 3,
      'warningHidden': false,
    });
    template = await addTemplate(login);
  }

  setUp(() async {
    files = 0;
    server = await AuthHarness.start(slotWait: const Duration(minutes: 1));
    await signUp('anna');
    go('2026-12-28 18:00');
  });

  /// A line of December [day].
  Json line(
    int lineNo,
    num euros,
    int day, {
    String text = 'Shop',
    String? id,
    String? at,
  }) => {
    'lineNo': lineNo,
    'amount': _money(euros),
    'occurredOn': '2026-12-$day',
    'occurredAt': ?(at == null ? null : '2026-12-${day}T$at:00.000Z'),
    'externalId': ?id,
    'statementLine': text,
  };

  /// Of another file each time, unless [file] is given.
  Json statement(
    List<Json> lines, {
    (num, int)? balance,
    String? on,
    int? file,
  }) => {
    'accountId': on ?? card,
    'fileName': 'statement.csv',
    'fileHash': '${file ?? ++files + 1000}'.padLeft(64, '0'),
    'period': {'from': '2026-12-01', 'to': '2026-12-31'},
    'lines': lines,
    if (balance case (final amount, final day))
      'balance': {'amount': _money(amount), 'date': '2026-12-$day'},
    'templateId': template,
    'signatureInvalidAccepted': false,
  };

  Future<Reply> askPreview(Json statement, {String? by}) => server.request(
    'POST',
    '/v1/import/preview',
    token: by ?? token,
    body: statement,
  );

  /// The lines of the preview. Checks that nothing is recorded and that the
  /// second answer is the same.
  Future<List<Json>> previewLines(Json statement) async {
    await server.sync(token);
    final before = await server.dump();
    final reply = await askPreview(statement);
    expect(reply.status, 200, reason: '${reply.json}');
    expect(await server.dump(), before);
    expect((await askPreview(statement)).json, reply.json);
    expect(reply.json, isNot(contains('alreadyImportedAt')));

    return (reply.json!['lines']! as List).cast();
  }

  /// The status of each line.
  Future<List<String>> preview(Json statement) async => [
    for (final line in await previewLines(statement)) line['status']! as String,
  ];

  Future<List<String>> transactionsOf(String where) async => [
    for (final row in await server.rows(
      'SELECT id::text FROM transactions WHERE $where ORDER BY rev',
    ))
      row.single! as String,
  ];

  /// Imports the statement as its preview has shown it. Returns the ids of the
  /// new transactions in the order of the lines.
  Future<List<String>> import(Json statement) async {
    final shown = await previewLines(statement);
    await send('importStatement', statement);

    final ImportRequest(:accountId, :lines) = CommandCodec.decodeImport(
      statement,
    );
    final rows = {
      for (final row in await server.rows('''
        SELECT t.statement_key, t.id::text, d.id IS NOT NULL, EXISTS (
          SELECT 1 FROM review_items r
          JOIN transactions side ON side.id = r.transaction_id
          WHERE r.status = 'waiting' AND r.kind <> 'duplicate'
            AND (side.id = t.id OR side.transfer_id = t.transfer_id)
        ) FROM transactions t
        JOIN imports i ON i.id = t.import_id
          AND i.file_hash = '${statement['fileHash']}'
        LEFT JOIN review_items d ON d.transaction_id = t.id
          AND d.kind = 'duplicate' AND d.status = 'waiting'
      '''))
        row.first: row.skip(1).toList(),
    };
    final found = [
      for (final key in StatementKey.ofAll(accountId, lines)) ?rows[key],
    ];
    expect(
      [
        for (final [_, isDuplicate, isForReview] in found)
          (isDuplicate, isForReview),
      ],
      [
        for (final line in shown)
          if (line['status'] != 'known')
            (line['status'] != 'new', line['isForReview'] ?? false),
      ],
      reason: '$shown',
    );

    return [for (final [id, _, _] in found) id! as String];
  }

  /// Returns the id of the transaction. [of]: the same notification of the bank
  /// for a hold and its posting.
  Future<String> notify(
    num euros,
    String at, {
    bool isHold = false,
    num? balance,
    String kind = 'available',
    String? of,
  }) async {
    final ref = server.random.uuid();
    await send('recordNotification', {
      'sourceRef': ref,
      'notificationKey': (of ?? ref).replaceAll('-', '') * 2,
      'package': _bank,
      'postedAt': '2026-12-${at.replaceFirst(' ', 'T')}:00.000Z',
      'parsed': {
        'amount': _money(euros),
        'isHold': isHold,
        if (balance != null) 'balance': _money(balance),
        'balanceKind': kind,
      },
    });

    return (await transactionsOf("source_ref = '$ref'")).single;
  }

  Future<String> enter(
    num euros,
    String at, {
    String intent = 'everyday',
    String? on,
  }) async {
    final result = await send('recordTransaction', {
      'accountId': on ?? card,
      'amount': _money(euros),
      'occurredAt': '2026-12-${at.replaceFirst(' ', 'T')}:00.000Z',
      'intent': intent,
    });

    return (result! as Json)['transactionId']! as String;
  }

  Future<void> resolve(String later, String decision) async {
    final item = await server.rows('''
      SELECT id::text FROM review_items WHERE kind = 'duplicate'
        AND transaction_id = '$later' AND status = 'waiting'
    ''');
    await send('resolveDuplicate', {
      'reviewItemId': item.single.single,
      'decision': decision,
    });
  }

  Future<FeedView> feed() async {
    final today = '${server.clock.now()}'.substring(0, 10);

    return SyncBatch.fromJson((await server.sync(token, feedFor: today)).json)
        .feed!;
  }

  /// The balance of the card, the everyday spending and the number of items to
  /// review.
  Future<(num, num, int)> numbers() async {
    final view = await feed();
    num euros(Money money) => money.minor / 100;

    return (
      euros(
        view.current.balances
            .firstWhere((balance) => balance.accountId == card)
            .available,
      ),
      euros(view.current.everydaySpent!),
      view.current.reviewCount,
    );
  }

  /// What waits, besides the possible duplicates: the kind and the amount.
  Future<List<(String, num)>> queue() async => [
    for (final [kind, amount] in await server.rows('''
      SELECT r.kind, coalesce(t.remaining, t.amount) FROM review_items r
      JOIN transactions t ON t.id = r.transaction_id
      WHERE r.kind <> 'duplicate' AND r.status = 'waiting' ORDER BY r.rev
    '''))
      (kind! as String, (amount! as int) / 100),
  ];

  Future<void> refuses(Json statement, String code, Object params) async {
    await server.sync(token);
    final before = await server.dump();
    expect(await askPreview(statement), isError(422, code, params));
    expect(
      await server.command(token, 'importStatement', statement),
      isError(422, code, params),
    );
    expect(await server.dump(), before);
  }

  group('S-1l: a line after a hold', () {
    test('is offered as its posting and counts once', () async {
      final hold = await notify(-45, '25 12:00', isHold: true);
      expect(await numbers(), (955, 45, 0));

      final sent = statement([line(1, -45, 27)]);
      expect(await preview(sent), ['hold']);
      final [posting] = await import(sent);
      expect(await numbers(), (955, 45, 1));

      await resolve(posting, 'merge');
      expect(await numbers(), (955, 45, 0));
      expect(
        await server.rows(
          "SELECT status, merged_into FROM transactions WHERE id = '$hold'",
        ),
        [
          ['posted', null],
        ],
      );
    });

    test('has the amount that the bank has taken', () async {
      await notify(-50, '25 12:00', isHold: true);
      final [posting] = await import(statement([line(1, -54, 27)]));
      expect(await numbers(), (950, 50, 1));

      await resolve(posting, 'merge');
      expect(await numbers(), (946, 54, 0));
    });

    test('#168: is not taken off again from a first balance without the '
        'hold', () async {
      // At 18:00, without the hold of the day before.
      final account = await createAccount('everyday', balance: _money(800));
      await send('saveNotificationSource', {
        'package': _bank,
        'appLabel': 'Bank',
        'accountId': account,
        'silenceDays': 3,
        'warningHidden': false,
      });
      final hold = await notify(-50, '27 10:00', isHold: true);
      await send('assign', {'transactionId': hold, 'assignment': _largeOther});
      // An earlier one that comes later.
      await send('recordBalance', {
        'accountId': account,
        'amount': _money(1000),
        'kind': 'posted',
        'at': '2026-12-27T11:00:00.000Z',
      });
      // 1000 - 50 - 800.
      expect((await numbers()).$2, 150);

      final [posting] = await import(
        statement([line(1, -54, 27)], on: account),
      );
      await resolve(posting, 'merge');
      // 1000 - 54 - 800.
      expect((await numbers()).$2, 146);

      await send('deleteTransaction', {'transactionId': hold});
      expect((await numbers()).$2, 200);
    });

    test('of another amount or day is another purchase', () async {
      await notify(-50, '24 12:00', isHold: true);

      expect(await preview(statement([line(1, -56, 24)])), ['new']);
      expect(await preview(statement([line(1, -50, 27)])), ['hold']);
      expect(await preview(statement([line(1, -50, 28)])), ['new']);
    });
  });

  group('S-1m: a statement for today', () {
    for (final (isHeld, balance, waiting) in [
      (false, 1000, [('discrepancy', 300)]),
      (true, 700, <(String, num)>[]),
    ]) {
      test('with 1300, an open hold: $isHeld', () async {
        if (isHeld) {
          await notify(300, '28 10:00');
          await notify(-300, '28 11:00', isHold: true);
          await server.rows(
            "UPDATE review_items SET status = 'reviewed' WHERE kind = 'large'",
          );
          expect((await numbers()).$1, 1000);
        }

        await import(statement([], balance: (1300, 28)));

        expect(await queue(), waiting);
        expect((await numbers()).$1, isHeld ? 1000 : 1300);
        expect(balance, isPositive);
        final day = await server.rows(
          'SELECT occurred_on::text, occurred_at FROM transactions '
          "WHERE kind = 'discrepancy'",
        );
        expect(day, [
          if (!isHeld) ['2026-12-28', null],
        ]);
      });
    }
  });

  group('S-17f:', () {
    test('the same file again records nothing and says when', () async {
      final sent = statement([line(1, -45, 27)], file: 1);
      await import(sent);
      server.clock.advance(const Duration(days: 2));

      // It is the file that counts, also with other lines.
      for (final again in [
        sent,
        statement([line(1, -45, 27), line(2, -7, 27)], file: 1),
      ]) {
        await server.sync(token);
        final before = await server.dump();
        final reply = await askPreview(again);
        expect(
          reply.json,
          containsPair('alreadyImportedAt', '2026-12-28T18:00:00.000Z'),
        );
        expect(
          reply.json!['lines'],
          everyElement(containsPair('status', 'known')),
        );
        expect(
          await server.command(token, 'importStatement', again),
          isError(422, 'fileAlreadyImported', {'date': '2026-12-28'}),
        );
        expect(await server.dump(), before);
      }
    });

    test('the date of the first import is that of the user', () async {
      await send('updateSettings', {'timeZone': 'Asia/Tokyo'});
      final sent = statement([line(1, -45, 25)], file: 1);
      await import(sent);

      expect(
        await server.command(token, 'importStatement', sent),
        isError(422, 'fileAlreadyImported', {'date': '2026-12-29'}),
      );
    });

    test('the same command again gets the first answer', () async {
      final sent = statement([line(1, -45, 27)]);
      final id = server.random.uuid();
      final first = await server.command(
        token,
        'importStatement',
        sent,
        id: id,
      );
      expect(first.status, 200);
      final before = await server.dump();

      expect(
        (await server.command(token, 'importStatement', sent, id: id)).json,
        first.json,
      );
      expect(await server.dump(), before);
    });

    test('an overlapping one adds only the new lines', () async {
      List<Json> lines(int from, int to) => [
        for (var i = from; i < to; i++)
          line(i, -(i + 1), 25 + i % 4, text: 'Shop $i'),
      ];
      await import(statement(lines(0, 20)));

      final shown = await preview(statement(lines(10, 30)));
      expect(shown, [for (var i = 10; i < 30; i++) i < 20 ? 'known' : 'new']);
      expect(await import(statement(lines(10, 30))), hasLength(10));

      expect((await numbers()).$1, 1000 - 30 * 31 / 2);
    });

    test('AC-158: two equal lines are two, and only once', () async {
      await import(
        statement([
          line(1, -45, 25, text: 'Coffee  Shop'),
          line(2, -45, 25, text: 'Coffee  Shop'),
        ]),
      );
      expect(await numbers(), (910, 90, 0));

      expect(
        await import(
          statement([
            line(8, -45, 25, text: 'COFFEE SHOP'),
            line(9, -45, 25, text: 'coffee shop '),
          ]),
        ),
        isEmpty,
      );

      // One of them has another description now.
      final [again] = await import(
        statement([
          line(1, -45, 25, text: 'Coffee Shop'),
          line(2, -45, 25, text: 'Coffee Shop #12'),
        ]),
      );
      expect(await numbers(), (910, 90, 1));
      await resolve(again, 'merge');
      expect(await numbers(), (910, 90, 0));
    });

    test('a statement of the bank with other descriptions', () async {
      List<Json> lines(String text) => [
        for (final (i, euros) in [-45, -45, -20, 30].indexed)
          line(i, euros, 25, text: text),
      ];
      final first = await import(statement(lines('Card payment')));

      final again = await import(statement(lines('PAYMENT BY CARD')));
      expect(await numbers(), (920, 80, 4));
      // Each line is offered as another one.
      final pairs = await server.rows('''
        SELECT DISTINCT other_transaction_id::text FROM review_items
        WHERE kind = 'duplicate'
      ''');
      expect({for (final row in pairs) row.single}, first.toSet());

      for (final later in again) {
        await resolve(later, 'merge');
      }
      expect(await numbers(), (920, 80, 0));

      // The next one is known by its line.
      expect(await preview(statement(lines('payment  by card'))), [
        for (final _ in again) 'known',
      ]);
    });

    test('one id of the bank on two accounts is two transactions', () async {
      final sent = [line(1, -45, 25, id: 'tx-1')];
      expect(await import(statement(sent)), hasLength(1));
      expect(await import(statement(sent, on: savings)), hasLength(1));
      expect(await import(statement(sent, on: savings)), isEmpty);
    });

    test('what the user has deleted does not come back', () async {
      final [id] = await import(statement([line(1, -45, 25)]));
      await server.rows(
        "UPDATE transactions SET deleted_at = now() WHERE id = '$id'",
      );

      expect(await import(statement([line(1, -45, 25)])), isEmpty);
    });
  });

  test('S-19f: the id of the bank says that it is the same', () async {
    final [first] = await import(statement([line(1, -45, 25, id: 'tx-1')]));

    expect(
      await import(
        statement([line(1, -45, 26, text: 'Other words', id: 'tx-1')]),
      ),
      isEmpty,
    );
    expect(await numbers(), (955, 45, 0));
    expect(await transactionsOf('true'), [first]);
  });

  group('an id of the bank', () {
    final purchase = line(1, -45, 25, text: 'Shop', id: 'tx-1');
    final fee = line(2, -1, 25, text: 'Fee', id: 'tx-1');

    test('that a purchase and its fee share loses neither', () async {
      expect(await import(statement([purchase, fee])), hasLength(2));
      expect(await numbers(), (954, 46, 0));

      // In every other statement too.
      expect(await import(statement([purchase, fee])), isEmpty);
      expect(await preview(statement([fee])), ['duplicate']);
      expect(await numbers(), (954, 46, 0));
    });

    test('that is of all lines says nothing', () async {
      Json at(int day, num euros) => line(day, euros, day, id: 'card-1');
      await import(statement([at(25, -45), at(26, -45), at(27, -7)]));
      await import(statement([at(26, -45), at(27, -7), at(28, -45)]));

      expect(await numbers(), (858, 142, 0));
    });

    test('with another amount is for the user', () async {
      await import(statement([purchase]));

      final [later] = await import(
        statement([line(1, -46, 26, text: 'Corrected', id: 'tx-1')]),
      );
      expect(await server.rows('SELECT kind, status FROM review_items'), [
        ['duplicate', 'waiting'],
      ]);
      expect(await numbers(), (955, 45, 1));

      // The bank has corrected it.
      await resolve(later, 'merge');
      expect(await numbers(), (954, 46, 0));
      expect(await import(statement([purchase])), isEmpty);
    });

    for (final isNewFirst in [false, true]) {
      test('with another amount is the last word of the bank, the last one '
          'answered first: $isNewFirst', () async {
        await enter(-45, '25 12:00');
        final [first] = await import(statement([purchase]));
        final [last] = await import(
          statement([line(1, -50, 25, text: 'Shop', id: 'tx-1')]),
        );

        for (final later in isNewFirst ? [last, first] : [first, last]) {
          await resolve(later, 'merge');
        }

        expect(await numbers(), (950, 50, 0));
      });
    }

    test('with another amount is asked about when another line was in its '
        'place', () async {
      await import(statement([purchase]));
      final [other, _] = await import(
        statement([
          line(1, -45, 25, text: 'Tea'),
          line(2, -50, 25, text: 'Shop', id: 'tx-1'),
        ]),
      );
      expect(await numbers(), (905, 95, 1));

      await resolve(other, 'different');

      expect(await numbers(), (910, 90, 1));
    });

    group('of three lines that wait for one is asked about', () {
      Future<List<String>> bring() async => [
        for (final euros in [-45, -50, -55])
          ...await import(statement([line(1, euros, 25, id: 'tx-1')])),
      ];

      test('after an entry by hand is deleted', () async {
        final entered = await enter(-45, '25 12:00');
        final lines = await bring();
        expect(await numbers(), (955, 45, 3));

        await send('deleteTransaction', {'transactionId': entered});
        expect(await numbers(), (955, 45, 2));

        for (final later in lines.skip(1)) {
          await resolve(later, 'merge');
        }

        expect(await numbers(), (945, 55, 0));
      });

      test('and the last word of the bank stays the last one in the place of a '
          'deleted entry', () async {
        final entered = await enter(-45, '25 12:00');
        final lines = await bring();

        for (final later in lines.take(2)) {
          await resolve(later, 'merge');
          await send('unmerge', {'transactionId': later});
        }

        await send('deleteTransaction', {'transactionId': entered});

        while (true) {
          final waiting = await server.rows('''
            SELECT transaction_id::text FROM review_items
            WHERE kind = 'duplicate' AND status = 'waiting'
          ''');
          if (waiting.isEmpty) break;

          await resolve(waiting.first.single! as String, 'merge');
        }

        expect(await numbers(), (945, 55, 0));
      });

      test('and the last word is of the line with its id, not of an entry of '
          'the same amount', () async {
        final entered = await enter(-45, '25 12:00');
        final [first] = await import(statement([line(1, -45, 25, id: 'tx-1')]));
        await enter(-50, '25 13:00');
        final [last] = await import(statement([line(1, -50, 25, id: 'tx-1')]));

        await send('deleteTransaction', {'transactionId': entered});

        expect(
          await server.rows('''
            SELECT transaction_id::text, other_transaction_id::text
            FROM review_items WHERE kind = 'duplicate' AND status = 'waiting'
          '''),
          [
            [last, first],
          ],
        );
        expect(await numbers(), (905, 95, 1));
      });

      test('after it is corrected to another purchase', () async {
        final entered = await enter(-45, '25 12:00');
        await bring();

        await send('editTransaction', {
          'transactionId': entered,
          'amount': _money(-9),
        });

        expect(await numbers(), (946, 54, 2));
      });

      test('but not about one without an id', () async {
        await enter(-45, '25 12:00');
        await enter(-9, '25 13:00');
        final [later] = await import(statement([line(1, -45, 25)]));

        await resolve(later, 'different');

        expect(await numbers(), (901, 99, 0));
      });

      test('but not about one of other days', () async {
        go('2026-12-29 18:00');
        await notify(-45, '27 12:00');
        final lines = [
          ...await import(statement([line(1, -45, 25, id: '1')])),
          ...await import(statement([line(1, -46, 29, id: '1')])),
        ];

        for (final later in lines) {
          await resolve(later, 'different');
        }

        expect(await numbers(), (864, 136, 0));
      });

      for (final isEntry in [true, false]) {
        test(
          'after each is another one than the first, by hand: $isEntry',
          () async {
            await (isEntry ? enter(-45, '25 12:00') : notify(-45, '25 12:00'));
            final lines = await bring();

            for (final (i, later) in lines.indexed) {
              await resolve(later, 'different');
              expect(await numbers(), (910, 90, 2), reason: '$i');
            }
          },
        );

        test(
          'after each is taken out of the first, by hand: $isEntry',
          () async {
            await (isEntry ? enter(-45, '25 12:00') : notify(-45, '25 12:00'));
            final lines = await bring();

            for (final later in lines) {
              await resolve(later, 'merge');
            }

            expect(await numbers(), (945, 55, 0));

            for (final (i, later) in lines.reversed.indexed) {
              await send('unmerge', {'transactionId': later});
              expect(
                await numbers(),
                [(895, 105, 0), (900, 100, 1), (900, 100, 2)][i],
              );
            }
          },
        );
      }
    });

    test('that is only the number of the line says nothing about one of other '
        'days', () async {
      go('2026-12-29 18:00');
      final old = [line(1, -45, 25, id: '1'), line(2, -30, 25, id: '2')];
      final next = [
        line(1, -45, 29, text: 'Tea', id: '1'),
        line(2, -31, 29, text: 'Tea', id: '2'),
      ];
      await import(statement(old));
      expect(await preview(statement(next)), ['new', 'new']);
      await import(statement(next));
      expect(await numbers(), (849, 151, 0));

      expect(await import(statement(old)), isEmpty);
      expect(await import(statement(next)), isEmpty);
      // The bank has moved it.
      expect(await preview(statement([line(1, -45, 28, id: '1')])), ['known']);
      expect(await numbers(), (849, 151, 0));
    });

    test('with another amount is another one when both are there, or when the '
        'money comes back', () async {
      await import(statement([purchase]));

      // Without an id now, the purchase is a line with the same words.
      expect(await preview(statement([purchase, fee])), ['duplicate', 'new']);
      expect(await preview(statement([line(1, 45, 26, id: 'tx-1')])), ['new']);
    });
  });

  for (final isOnSavings in [false, true]) {
    test('a line that explains the first one of two balances of a day does so '
        'after another import, savings: $isOnSavings', () async {
      final on = isOnSavings ? savings : card;
      Future<void> bring(List<Json> lines, num balance) =>
          import(statement(lines, balance: (balance, 28), on: on));
      await bring([], 700);
      await bring([], 300);
      expect(await queue(), [('discrepancy', -300), ('discrepancy', -400)]);

      final lines = [line(1, -45, 28)];
      await bring(lines, 300);
      final waiting = await queue();
      expect(waiting, hasLength(2));
      expect(waiting.fold<num>(0, (sum, item) => sum + item.$2), -655);

      await bring(lines, 300);
      expect(await queue(), waiting);
    });
  }

  test(
    'one that does not fit into the first difference as a whole is a part of '
    'the second',
    () async {
      await import(statement([], balance: (700, 28)));
      await import(statement([], balance: (300, 28)));
      final lines = [
        line(1, -180, 28, text: 'Fits'),
        line(2, -150, 28, text: 'Not any more'),
      ];

      for (var i = 0; i < 2; i++) {
        await import(statement(lines, balance: (300, 28)));
        expect(await queue(), [('discrepancy', -120), ('discrepancy', -250)]);
      }
    },
  );

  test('a preview of a session that has just ended is refused', () async {
    await server.sync(token);
    final reply = await server.overtake(
      () => askPreview(statement([line(1, -45, 27)])),
      ["UPDATE sessions SET ended_at = now(), end_reason = 'logout'"],
    );

    expect(reply, isError(401, 'sessionTerminated'));
  });

  group('S-17h:', () {
    test('a line of the day is not in the balance of noon', () async {
      await notify(-1, '25 12:00', balance: 1000);
      await import(statement([line(1, -300, 25)], balance: (700, 25)));

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (700, 300, 1));
    });

    test('nor in an earlier statement of the same day', () async {
      await import(statement([line(1, -50, 28)], balance: (950, 28)));
      await import(
        statement([line(1, -50, 28), line(2, -300, 28)], balance: (650, 28)),
      );

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (650, 350, 1));
    });

    test('a line of the day before is in it', () async {
      await notify(-1, '25 12:00', balance: 1000);
      await import(statement([line(1, -300, 24)], balance: (700, 25)));

      expect(await queue(), [('large', -300), ('discrepancy', -300)]);
    });

    test('a line with a time that is still ahead is of now', () async {
      await import(statement([line(1, -30, 28, at: '23:00')]));

      expect(
        await server.rows(
          "SELECT occurred_at FROM transactions WHERE source = 'statement'",
        ),
        [
          [server.clock.now()],
        ],
      );
    });

    test('a line with a time is in it by its time', () async {
      await notify(-1, '25 12:00', balance: 1000);
      await import(
        statement(
          [line(1, -300, 25, at: '11:00'), line(2, -400, 25, at: '13:00')],
          balance: (600, 25),
        ),
      );

      expect(await queue(), [('large', -300), ('large', -400)]);
      expect((await numbers()).$1, 600);
    });
  });

  test('a line with a time knows it better than an entry', () async {
    await notify(-1, '25 12:00', balance: 700);
    await enter(-300, '25 13:00');

    await import(statement([line(1, -300, 25, at: '11:00')]));

    expect(await queue(), isEmpty);
    expect((await numbers()).$1, 700);
  });

  group('#172: a late expense that is all of the unknown one leaves nothing of '
      'it', () {
    Future<void> say(num euros, String at, {bool isPosted = false}) =>
        send('recordBalance', {
          'accountId': card,
          'amount': _money(euros),
          'kind': isPosted ? 'posted' : 'available',
          'at': '2026-12-${at.replaceFirst(' ', 'T')}:00.000Z',
        });
    Future<void> sayPosted() => say(1000, '25 12:00', isPosted: true);
    Future<void> importPosted() => import(statement([], balance: (1000, 25)));
    Future<void> importLine({String? at}) =>
        import(statement([line(1, -150, 25, at: at)]));

    Future<void> hold(Future<void> Function() record) async {
      final purchase = server.random.uuid();
      await notify(-150, '25 11:00', isHold: true, of: purchase);
      await record();
      await resolve(await notify(-150, '26 09:00', of: purchase), 'merge');
    }

    // (what, how there are 1000 and then 150 less, whether an earlier balance
    // comes before the expense)
    for (final (name, prepare, hasBetween) in [
      (
        'a line without a time after a posted balance',
        () async {
          await sayPosted();
          await importLine();
        },
        true,
      ),
      (
        'a line of the day of a statement in the next one',
        () async {
          await importPosted();
          await importLine();
        },
        true,
      ),
      ('a hold posted after a posted balance', () => hold(sayPosted), true),
      ('a hold posted after a statement', () => hold(importPosted), true),
      (
        'a line without a time after an available balance',
        () async {
          await say(1000, '25 12:00');
          await importLine();
        },
        true,
      ),
      (
        'a line with a time',
        () async {
          await sayPosted();
          await importLine(at: '13:00');
        },
        true,
      ),
      (
        'an open hold',
        () async {
          await notify(-150, '25 11:00', isHold: true);
          await sayPosted();
        },
        true,
      ),
      (
        'without a balance between',
        () async {
          await sayPosted();
          await importLine();
        },
        false,
      ),
    ]) {
      test(name, () async {
        await prepare();
        await say(550, '28 12:00');
        // 1000 - 150 - 550.
        expect(await queue(), [('discrepancy', -300)]);

        if (hasBetween) await say(550, '27 12:00');
        await notify(-300, '27 10:00');

        expect(await queue(), [('large', -300)]);
        expect(await numbers(), (550, 450, 1));
      });
    }
  });

  group('a line with only a date and the balances of its day', () {
    Future<void> say(num euros, String at) => send('recordBalance', {
      'accountId': card,
      'amount': _money(euros),
      'kind': 'available',
      'at': '2026-12-${at.replaceFirst(' ', 'T')}:00.000Z',
    });

    test('is not unknown in the first one after the day', () async {
      // Without a balance, or with one of another day.
      await say(1000, '25 12:00');
      await import(statement([line(1, -300, 25)]));

      await say(700, '26 12:00');

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (700, 300, 1));
    });

    test('nor in a statement of the next day', () async {
      await say(1000, '25 12:00');

      await import(
        statement([line(1, -300, 25), line(2, -250, 26)], balance: (450, 26)),
      );

      expect(await queue(), [('large', -300), ('large', -250)]);
      expect(await numbers(), (450, 550, 2));
    });

    test('is a part of a later one of the day that lacks it', () async {
      await say(1000, '25 12:00');
      await import(statement([line(1, -300, 25)]));

      await say(700, '25 18:00');

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (700, 300, 1));
    });

    test('is counted between them for good', () async {
      await say(700, '27 12:00');
      expect(await queue(), [('discrepancy', -300)]);
      await import(
        statement([line(1, -300, 27), line(2, -250, 27)], balance: (450, 27)),
      );
      expect(await queue(), [('large', -300), ('large', -250)]);
      final [explaining] = await transactionsOf(
        'amount = -30000 AND '
        "source = 'statement' AND kind <> 'discrepancy'",
      );
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      final entered = await enter(-300, '27 11:00');
      expect(await queue(), [('large', -300), ('large', -250)]);

      // The line is the purchase of 11:00, so nothing else explains it.
      await resolve(entered, 'merge');
      await send('unmerge', {'transactionId': entered});
      await send('deleteTransaction', {'transactionId': entered});

      expect(
        await server.rows(
          "SELECT remaining FROM transactions WHERE id = '$unknown'",
        ),
        [
          [0],
        ],
      );
      expect(await transactionsOf("id = '$explaining'"), hasLength(1));
      expect((await numbers()).$1, 450);
    });

    test('is not spent before the first one when a later one has it', () async {
      final wallet = await createAccount('everyday');
      await import(statement([line(1, -300, 28)], on: wallet));
      go('2026-12-28 20:00');
      await send('recordBalance', {
        'accountId': wallet,
        'amount': _money(700),
        'kind': 'available',
        'at': '2026-12-28T19:00:00.000Z',
      });
      expect(await queue(), [('large', -300)]);

      await send('assign', {
        'transactionId': (await transactionsOf("source = 'statement'")).single,
        'assignment': _largeOther,
      });

      expect((await numbers()).$2, 0);
    });

    test('nor when another line is the unknown one itself', () async {
      final wallet = await createAccount('everyday');
      go('2026-12-28 20:00');
      await send('recordBalance', {
        'accountId': wallet,
        'amount': _money(400),
        'kind': 'available',
        'at': '2026-12-28T19:00:00.000Z',
      });
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      final [first] = await import(statement([line(1, -250, 28)], on: wallet));

      for (final id in [unknown, first]) {
        await send('assign', {'transactionId': id, 'assignment': _largeOther});
      }
      final [same] = await import(statement([line(1, -350, 28)], on: wallet));
      await resolve(same, 'merge');

      expect(await numbers(), (1000, 0, 0));
    });

    test('is after each of them for good', () async {
      await say(1000, '25 12:00');
      await import(statement([line(1, -300, 25)]));
      await say(1250, '25 14:00');
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      await send('assign', {
        'transactionId': unknown,
        'assignment': {'type': 'otherIncome'},
      });
      await say(950, '26 10:00');
      expect(await queue(), [('large', -300)]);

      await enter(700, '25 13:00');

      expect(await queue(), [('large', -300), ('discrepancy', -450)]);
    });

    test('goes where it is exactly what is left', () async {
      await say(500, '25 12:00');
      await say(200, '25 14:00');

      await import(statement([line(1, -300, 25)]));

      expect(await queue(), [('discrepancy', -500), ('large', -300)]);
    });

    test('is spent after the first balance of an account', () async {
      final wallet = await createAccount('everyday');

      await import(
        statement([line(1, -300, 28)], balance: (700, 28), on: wallet),
      );

      expect((await numbers()).$2, 300);
    });

    test('is a part of a later one also with its other description', () async {
      await say(1000, '25 12:00');
      await import(statement([line(1, -300, 25)]));
      final [same] = await import(
        statement([line(1, -300, 25, text: 'Bakery')]),
      );
      await resolve(same, 'merge');

      await say(700, '25 14:00');

      expect(await queue(), [('large', -300)]);
    });

    test('is first a part of what waits for the user', () async {
      await say(600, '25 12:00');
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      await send('assign', {
        'transactionId': unknown,
        'assignment': _largeOther,
      });
      await say(250, '25 14:00');

      await import(statement([line(1, -300, 25)]));

      expect(await queue(), [('discrepancy', -50), ('large', -300)]);
    });

    test('goes after a larger one', () async {
      await say(600, '25 12:00');
      await say(300, '25 14:00');

      await import(statement([line(1, -280, 25), line(2, -350, 25)]));

      expect(await queue(), [
        ('discrepancy', -50),
        ('discrepancy', -20),
        ('large', -280),
        ('large', -350),
      ]);
    });

    test('is not more of a reviewed one than fits', () async {
      await say(700, '25 12:00');
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      await send('assign', {
        'transactionId': unknown,
        'assignment': _largeOther,
      });

      await import(statement([line(1, -600, 25)]));

      expect(await queue(), [('large', -600)]);
    });

    test('may be after one that was told late and does not have it', () async {
      await say(700, '25 14:00');
      await say(1000, '25 12:00');

      await import(statement([line(1, -300, 25)]));

      expect(await queue(), [('large', -300)]);
      expect((await numbers()).$1, 700);
    });

    test('takes the place of an entry that was on another account', () async {
      await say(700, '25 12:00');
      final entered = await enter(-300, '25 11:00', on: savings);
      await send('editTransaction', {
        'transactionId': entered,
        'accountId': card,
      });
      await import(statement([line(1, -300, 25)]));

      await send('deleteTransaction', {'transactionId': entered});

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (700, 300, 1));
    });

    test('says less than the posting about a posted balance', () async {
      await notify(-1, '25 12:00', balance: 999, kind: 'posted');
      const purchase = '00000000-0000-4000-8000-000000000001';
      await notify(-300, '25 11:00', isHold: true, of: purchase);
      await import(statement([line(1, -300, 25)]));
      await notify(-300, '25 13:00', of: purchase);

      await notify(-1, '25 14:00', balance: 698, kind: 'posted');

      expect(await queue(), [('large', -300)]);
      expect((await numbers()).$1, 698);
    });

    test('is a posting after the balance that had the hold', () async {
      await notify(-300, '25 11:00', isHold: true);
      await notify(-1, '25 14:00', balance: 999, kind: 'posted');

      final [posting] = await import(
        statement([line(1, -303, 25), line(2, -1, 25)]),
      ).then((ids) => ids.take(1).toList());
      await resolve(posting, 'merge');
      await import(statement([], balance: (696, 25)));

      expect(await queue(), [('large', -303)]);
      expect((await numbers()).$1, 696);
    });

    test('is a posting of the day before the balance', () async {
      await notify(-300, '24 11:00', isHold: true);
      await notify(-1, '25 12:00', balance: 700, kind: 'posted');

      final [posting] = await import(statement([line(1, -300, 24)]));
      await resolve(posting, 'merge');

      expect((await numbers()).$1, 700);
    });

    test('is a posting that is never before its hold', () async {
      await notify(-1, '25 10:00', balance: 999, kind: 'posted');
      await notify(-300, '25 11:00', isHold: true);
      final [posting] = await import(statement([line(1, -303, 25)]));
      await resolve(posting, 'merge');

      await say(696, '25 14:00');

      expect(await queue(), [('large', -303)]);
      expect((await numbers()).$1, 696);
    });

    test('does not move the unknown one that it is merged into', () async {
      // The line is of the day of the first balance.
      await say(700, '25 10:00');
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      await send('assign', {
        'transactionId': unknown,
        'assignment': {'type': 'ownTransfer'},
        'otherAccountId': savings,
      });
      final before = await numbers();

      final [same] = await import(statement([line(1, -300, 24)]));
      await resolve(same, 'merge');

      expect(await numbers(), before);
    });

    test('two that waited for one that is gone', () async {
      final entered = await enter(-300, '25 10:00');
      await say(700, '25 12:00');
      await import(statement([line(1, -300, 25)]));
      await import(statement([line(1, -300, 25, text: 'Other')]));
      await say(700, '26 12:00');

      await send('deleteTransaction', {'transactionId': entered});

      expect((await numbers()).$1, 700);
      expect(await queue(), [('large', -300)]);
    });
  });

  group('S-17i:', () {
    test('a line settles the unknown one of its day', () async {
      // 300 was debited at 09:00, and the app has said nothing.
      await notify(-1, '25 12:00', balance: 699);
      expect(await queue(), [('discrepancy', -300)]);

      await import(statement([line(1, -300, 25)], balance: (699, 25)));

      expect(await queue(), [('large', -300)]);
      expect(await numbers(), (699, 301, 1));
    });

    test('also when it is not of the first balance of the day', () async {
      await notify(-1, '25 09:00', balance: 999);
      await notify(-1, '25 12:00', balance: 698);
      await notify(-1, '25 15:00', balance: 697);
      expect(await queue(), [('discrepancy', -300)]);

      await import(statement([line(1, -300, 25)], balance: (697, 25)));

      expect(await queue(), [('large', -300)]);
      expect((await numbers()).$1, 697);
    });

    test('or of the first one after the day', () async {
      await notify(-1, '25 12:00', balance: 999);
      await notify(-1, '26 09:00', balance: 698);
      await notify(-1, '26 12:00', balance: 397);
      expect(await queue(), [('discrepancy', -300), ('discrepancy', -300)]);

      await import(statement([line(1, -300, 25)]));

      expect(await queue(), [('discrepancy', -300), ('large', -300)]);
      expect((await numbers()).$1, 397);
    });

    test('two lines are both parts of it', () async {
      await notify(-1, '25 12:00', balance: 499);
      expect(await queue(), [('discrepancy', -500)]);

      await import(statement([line(1, -100, 25), line(2, -150, 25)]));

      expect(await queue(), [('discrepancy', -250)]);
      expect((await numbers()).$1, 499);
    });

    test('the one of the same amount goes first', () async {
      await notify(-1, '25 09:00', balance: 749);
      await notify(-1, '25 12:00', balance: 448);
      expect(await queue(), [('discrepancy', -250), ('discrepancy', -300)]);

      await import(
        statement([line(1, -300, 25), line(2, -250, 25)], balance: (448, 25)),
      );

      expect(await queue(), [('large', -300), ('large', -250)]);
      expect((await numbers()).$1, 448);
    });

    test('one that the user has decided about may be the same', () async {
      await notify(-1, '25 09:00', balance: 999);
      await notify(-1, '25 12:00', balance: 698);
      final [unknown] = await transactionsOf("kind = 'discrepancy'");
      await send('assign', {
        'transactionId': unknown,
        'assignment': _largeOther,
      });

      final [later] = await import(
        statement([line(1, -300, 25)], balance: (698, 25)),
      );
      expect(await queue(), isEmpty);
      await resolve(later, 'merge');
      expect(await numbers(), (698, 2, 0));
    });
  });

  group('S-19a: a line and a notification', () {
    late String notified;
    late String posting;

    setUp(() async {
      notified = await notify(-245, '25 12:00');
      await send('assign', {
        'transactionId': notified,
        'assignment': _largeOther,
      });
      final sent = statement([line(1, -245, 27)]);
      expect(await preview(sent), ['duplicate']);
      [posting] = await import(sent);
      expect(await numbers(), (755, 0, 1));
      expect(await queue(), isEmpty);
    });

    test('merged keep what the user has said', () async {
      await resolve(posting, 'merge');

      expect(await numbers(), (755, 0, 0));
      expect(
        await server.rows('''
          SELECT assignment, merged_into FROM transactions
          WHERE id = '$notified'
        '''),
        [
          [_largeOther, null],
        ],
      );
    });

    test('called different are not offered again', () async {
      await resolve(posting, 'different');

      expect(await numbers(), (510, 245, 1));
      expect(await queue(), [('large', -245)]);
      expect(await import(statement([line(1, -245, 27)])), isEmpty);
      expect(await numbers(), (510, 245, 1));
    });

    test('unmerged are both back', () async {
      await resolve(posting, 'merge');
      await send('unmerge', {'transactionId': posting});

      expect(await numbers(), (510, 245, 1));
      expect(await queue(), [('large', -245)]);
      expect(await transactionsOf('merged_into IS NOT NULL'), isEmpty);
    });
  });

  test('S-19a: a line and an entry by hand', () async {
    await enter(-45, '25 12:00');
    final [posting] = await import(statement([line(1, -45, 27)]));
    expect(await numbers(), (955, 45, 1));

    await resolve(posting, 'different');
    expect(await numbers(), (910, 90, 0));
  });

  for (final decision in ['different', 'merge']) {
    test('S-19e: a candidate that fits a rule, $decision', () async {
      await send('addPlanItem', {
        'kind': 'cushion',
        'data': {
          'type': 'cushion',
          'accountId': savings,
          'size': _money(3000),
          'contribution': _money(100),
        },
        'effectiveFrom': '2026-12-28',
      });
      final notified = await notify(-300, '25 12:00');
      await send('saveTransferRule', {
        'toAccountId': savings,
        'fromAccountId': card,
        'amount': _money(300),
        'target': _cushion,
      });
      num setAside(FeedView view) => view.savings.single.accumulated.minor;

      final [posting] = await import(statement([line(1, -300, 26)]));
      expect(await queue(), [('large', -300)]);
      expect(await server.rows('SELECT id FROM transfers'), isEmpty);
      expect((await numbers()).$1, 700);

      await resolve(posting, decision);
      if (decision == 'merge') {
        await send('assign', {
          'transactionId': notified,
          'assignment': {
            'type': 'toSavings',
            'splits': [
              {'target': _cushion, 'amount': _money(300)},
            ],
          },
        });
      }
      expect(
        await server.rows('SELECT count(*), bool_and(by_rule) FROM transfers'),
        [
          [1, decision == 'different'],
        ],
      );
      expect((await numbers()).$1, decision == 'merge' ? 700 : 400);

      // The other side comes in the statement of the savings.
      await import(statement([line(1, 300, 26)], on: savings));
      expect(setAside(await feed()), 30000);
      expect(await server.rows('SELECT id FROM transfers'), hasLength(1));
    });
  }

  test('a rule and the other side work for many lines at once', () async {
    await send('addPlanItem', {
      'kind': 'cushion',
      'data': {
        'type': 'cushion',
        'accountId': savings,
        'size': _money(3000),
        'contribution': _money(100),
      },
      'effectiveFrom': '2026-12-28',
    });
    await send('saveTransferRule', {
      'toAccountId': savings,
      'amount': _money(100),
      'target': _cushion,
    });
    await import(
      statement([
        line(1, 100, 25, text: 'In'),
        line(2, 100, 26, text: 'In'),
        line(3, 70, 26, text: 'In'),
      ], on: savings),
    );
    expect((await feed()).savings.single.accumulated.minor, 20000);
    expect(await server.rows('SELECT count(*) FROM transfers WHERE by_rule'), [
      [2],
    ]);

    await import(
      statement(
        [
          line(1, -100, 25),
          line(2, -100, 26),
          line(3, -70, 26),
          line(4, -8, 26),
        ],
        balance: (722, 27),
      ),
    );

    expect((await feed()).savings.single.accumulated.minor, 20000);
    expect(
      await server.rows('''
        SELECT count(*) FROM transfers
        WHERE debit_tx IS NOT NULL AND credit_tx IS NOT NULL
      '''),
      [
        [3],
      ],
    );
    expect(await queue(), isEmpty);
    expect(await numbers(), (722, 8, 0));
  });

  test(
    'a rule that was cancelled does not come back with the line of the other '
    'side',
    () async {
      await send('addPlanItem', {
        'kind': 'cushion',
        'data': {
          'type': 'cushion',
          'accountId': savings,
          'size': _money(3000),
          'contribution': _money(100),
        },
        'effectiveFrom': '2026-12-28',
      });
      await send('saveTransferRule', {
        'toAccountId': savings,
        'amount': _money(100),
        'target': _cushion,
      });
      final [credit] = await import(
        statement([line(1, 100, 25, text: 'In')], on: savings),
      );
      await send('unassign', {
        'transactionId': credit,
        'assignment': {
          'type': 'toSavings',
          'splits': [
            {'target': _cushion, 'amount': _money(100)},
          ],
        },
      });
      expect((await feed()).savings.single.accumulated.minor, 0);

      await import(statement([line(1, -100, 25)]));

      expect((await feed()).savings.single.accumulated.minor, 0);
      expect(await server.rows('SELECT by_rule, assignment FROM transfers'), [
        [
          false,
          {'type': 'ownTransfer'},
        ],
      ]);
    },
  );

  test('one other side is that of one line', () async {
    await enter(70, '26 10:00', on: savings);

    await import(
      statement([line(1, -70, 26), line(2, -70, 26), line(3, -70, 26)]),
    );

    expect(
      await server.rows('SELECT count(*), count(credit_tx) FROM transfers'),
      [
        [1, 1],
      ],
    );
    expect((await numbers()).$2, 140);
  });

  test('what the user has taken apart stays so', () async {
    final credit = await enter(70, '26 10:00', on: savings);
    final debit = await enter(-70, '26 10:00');
    await send('deleteTransaction', {
      'transactionId': debit,
      'otherSideId': credit,
    });
    await enter(70, '26 10:00', on: savings);

    await import(statement([line(1, -70, 26)]));

    expect((await numbers()).$2, 70);
    expect(
      await server.rows(
        'SELECT id FROM transactions WHERE deleted_at IS NULL '
        'AND transfer_id IS NOT NULL',
      ),
      isEmpty,
    );
  });

  test('the preview says what waits in the review', () async {
    await enter(300, '26 10:00', on: savings);
    await enter(70, '26 10:00', on: savings);
    await notify(-250, '24 10:00', isHold: true);
    final sent = statement([
      line(1, -45, 26),
      line(2, -400, 26),
      line(3, -70, 26),
      line(4, -300, 26),
      line(5, -250, 25),
    ]);

    expect(await previewLines(sent), [
      {'lineNo': 1, 'status': 'new'},
      {'lineNo': 2, 'status': 'new', 'isForReview': true},
      // A transfer.
      {'lineNo': 3, 'status': 'new'},
      // Which goal is it for?
      {'lineNo': 4, 'status': 'new', 'isForReview': true},
      {'lineNo': 5, 'status': 'hold'},
    ]);
    await import(sent);
    expect(
      await queue(),
      unorderedEquals([('large', -250), ('large', -400), ('large', -300)]),
    );

    final again = await askPreview(sent);
    expect([
      for (final line in again.json!['lines']! as List)
        (line as Json)['isForReview'],
    ], List.filled(5, null));
  });

  // Each line of a statement is written together with the others, one alone goes
  // through the database.
  for (var seed = 0; seed < 12; seed++) {
    test('many transfers at once are as one after another, seed $seed', () async {
      /// What is recorded in the end, without ids and revs.
      Future<Object> record(String login, {required bool isOne}) async {
        final random = Random(seed);
        await signUp(login);
        await send('addPlanItem', {
          'kind': 'cushion',
          'data': {
            'type': 'cushion',
            'accountId': savings,
            'size': _money(9000),
            'contribution': _money(100),
          },
          'effectiveFrom': '2026-12-28',
        });
        final isOnSavings = random.nextInt(3) == 0;
        final (own, other) = isOnSavings ? (savings, card) : (card, savings);
        final lines = <Json>[];

        for (var i = 0; i < 14; i++) {
          // Two of them are never the same purchase.
          final amount = 50 + 15 * i;
          final sign = random.nextInt(4) == 0 ? 1 : -1;
          final day = 25 + random.nextInt(3);

          for (final from in [null, card]) {
            if (random.nextInt(3) != 0) continue;

            await send('saveTransferRule', {
              'toAccountId': savings,
              'fromAccountId': ?from,
              'amount': _money(amount),
              'target': _cushion,
            });
          }

          if (random.nextInt(4) != 0) {
            final side = await enter(
              -sign * amount,
              '$day 10:00',
              intent: random.nextInt(3) == 0 ? 'everyday' : 'review',
              on: other,
            );
            final isWaiting = await server.rows('''
              SELECT 1 FROM review_items
              WHERE transaction_id = '$side' AND status = 'waiting'
            ''');
            final splits = [
              {'target': _cushion, 'amount': _money(amount)},
            ];
            final answer = switch (random.nextInt(6)) {
              0 => {'type': 'ownTransfer'},
              1 when !isOnSavings && sign < 0 => {
                'type': 'toSavings',
                'splits': splits,
                'from': 'outside',
              },
              2 when sign > 0 => _largeOther,
              _ => null,
            };

            if (answer != null && isWaiting.isNotEmpty) {
              await send('assign', {
                'transactionId': side,
                'assignment': answer,
                if (answer['type'] == 'ownTransfer') 'otherAccountId': own,
              });
              if (random.nextBool()) {
                await send('unassign', {
                  'transactionId': side,
                  'assignment': answer,
                });
              }
            }

            if (random.nextInt(4) == 0) {
              // The two sides, that the user has deleted, are apart.
              final first = await enter(
                sign * amount,
                '$day 12:00',
                intent: 'review',
                on: own,
              );
              final transfer = await server.rows('''
                SELECT other.id::text FROM transactions t
                JOIN transactions other
                  ON other.transfer_id = t.transfer_id AND other.id <> t.id
                WHERE t.id = '$first'
              ''');
              await send('deleteTransaction', {
                'transactionId': first,
                'otherSideId': ?transfer.firstOrNull?.single,
              });
              await enter(-sign * amount, '$day 10:00', on: other);
            }
          }
          lines.add(line(i, sign * amount, day, text: 'Line $i'));
        }

        for (final sent
            in isOne
                ? [
                    for (final line in lines) [line],
                  ]
                : [lines]) {
          await import(statement(sent, on: own));
        }

        // Both sides know their transfer, and the history ends with what it is
        // for.
        expect(
          await server.rows('''
            SELECT f.id FROM transfers f
            CROSS JOIN LATERAL unnest(ARRAY[f.debit_tx, f.credit_tx]) side
            LEFT JOIN transactions t ON t.id = side AND t.transfer_id = f.id
            LEFT JOIN LATERAL (
              SELECT became FROM transaction_history h
              WHERE h.transaction_id = side AND h.field = 'assignment'
              ORDER BY h.rev DESC LIMIT 1
            ) last ON true
            WHERE side IS NOT NULL
              AND (t.id IS NULL OR last.became IS DISTINCT FROM f.assignment)
          '''),
          isEmpty,
        );

        const about = '''
          (SELECT concat_ws(' ', x.type, t.amount, t.occurred_on, t.occurred_at,
            t.source, t.statement_line, t.deleted_at IS NOT NULL)
          FROM transactions t JOIN accounts x ON x.id = t.account_id
          WHERE t.id = ''';
        const user = 'user_id = (SELECT id FROM users WHERE login = ';

        return [
          for (final sql in [
            '''
            SELECT $about c.id), c.kind, c.assignment::text,
              c.transfer_id IS NULL FROM transactions c WHERE c.$user '$login')
            ''',
            '''
            SELECT $about c.debit_tx), $about c.credit_tx), c.by_rule,
              c.assignment::text, (SELECT type FROM accounts
              WHERE id = c.other_account) FROM transfers c
            WHERE c.$user '$login')
            ''',
            '''
            SELECT $about c.transaction_id), c.kind, c.status
            FROM review_items c WHERE c.$user '$login')
            ''',
            '''
            SELECT $about c.transaction_id), c.was::text, c.became::text
            FROM transaction_history c WHERE c.$user '$login')
            ''',
          ])
            [for (final row in await server.rows(sql)) '$row']..sort(),
        ];
      }

      expect(
        await record('bob', isOne: false),
        await record('eve', isOne: true),
      );
    });
  }

  test(
    'the rule of the account of the debits goes first for each line, as long '
    'as the money is there',
    () async {
      Future<Object?> add(String kind, Json data) => send('addPlanItem', {
        'kind': kind,
        'data': {
          'type': kind,
          'accountId': savings,
          'contribution': _money(100),
          ...data,
        },
        'effectiveFrom': '2026-12-28',
      });
      await add('cushion', {'size': _money(3000)});
      final goal = await add('goal', {
        'name': 'Trip',
        'target': _money(2000),
        'kind': 'asap',
      });
      final trip = {'type': 'goal', 'itemId': (goal! as Json)['itemId']};
      Future<void> ruleFor(Json target, {String? from}) =>
          send('saveTransferRule', {
            'toAccountId': savings,
            'fromAccountId': ?from,
            'amount': _money(100),
            'target': target,
          });
      await ruleFor(_cushion);
      await import(
        statement([
          for (final day in [25, 26, 27]) line(day, 100, day),
        ], on: savings),
      );
      // 240 is left, not enough for the third one.
      final spent = await enter(-60, '27 12:00', intent: 'review', on: savings);
      await send('assign', {
        'transactionId': spent,
        'assignment': {'type': 'fromCushion', 'reason': 'Repair'},
      });
      await ruleFor(trip, from: card);

      await import(
        statement([
          for (final day in [25, 26, 27]) line(day, -100, day),
        ]),
      );

      expect(
        {
          for (final pot in (await feed()).savings)
            pot.target.toJson()['type']: pot.accumulated.minor,
        },
        {'cushion': 4000, 'goal': 20000},
      );
      expect(
        await server.rows("""
        SELECT t.occurred_on::text, t.source, h.was #>> '{splits,0,target,type}',
          h.became #>> '{splits,0,target,type}'
        FROM transaction_history h JOIN transactions t ON t.id = h.transaction_id
        WHERE t.amount = 10000 AND h.was IS NOT NULL ORDER BY 1
      """),
        [
          ['2026-12-25', 'statement', 'cushion', 'goal'],
          ['2026-12-26', 'statement', 'cushion', 'goal'],
        ],
      );
    },
  );

  test('a debit that fits only money from outside is asked about, no rule '
      'takes it', () async {
    await send('addPlanItem', {
      'kind': 'cushion',
      'data': {
        'type': 'cushion',
        'accountId': savings,
        'size': _money(3000),
        'contribution': _money(100),
      },
      'effectiveFrom': '2026-12-28',
    });
    await send('saveTransferRule', {
      'toAccountId': savings,
      'amount': _money(50),
      'target': _cushion,
    });
    final gift = await enter(50, '28 10:00', intent: 'review', on: savings);
    await send('assign', {
      'transactionId': gift,
      'assignment': {
        'type': 'toSavings',
        'splits': [
          {'target': _cushion, 'amount': _money(50)},
        ],
        'from': 'outside',
      },
    });

    await import(statement([line(1, -50, 28), line(2, -45, 28)]));

    expect(await queue(), [('large', -50)]);
    expect(
      await server.rows('SELECT debit_tx, credit_tx::text FROM transfers'),
      [
        [null, gift],
      ],
    );
  });

  group('the balance of a statement', () {
    test('has the day of the statement', () async {
      await import(statement([line(1, -45, 26)], balance: (955, 27)));

      final view = (await feed()).current.balances.firstWhere(
        (balance) => balance.accountId == card,
      );
      expect(view.source, BalanceSource.statement);
      expect(view.posted!.minor, 95500);
      expect(view.asOf, DateTime.utc(2026, 12, 27, 23, 59, 59));
      expect(
        await server.rows('''
          SELECT s.kind, s.source, s.moment, s.moment_rank, s.date::text,
            i.id = s.import_id
          FROM balance_snapshots s JOIN imports i ON true
          WHERE s.source = 'statement'
        '''),
        [
          [
            'posted',
            'statement',
            DateTime.utc(2026, 12, 28),
            0,
            '2026-12-27',
            true,
          ],
        ],
      );
    });

    test('of an old day does not change the one of today', () async {
      await notify(-1, '27 12:00', balance: 700);
      await server.rows("UPDATE review_items SET status = 'reviewed'");
      await import(statement([], balance: (5000, 26)));

      expect(await queue(), isEmpty);
      expect((await numbers()).$1, 700);
    });

    // AC-125.
    test('goes after a notification of its day, before the next', () async {
      await notify(-1, '25 20:00', balance: 950);
      await import(statement([], balance: (1000, 25)));
      expect((await numbers()).$1, 1000);

      await notify(-1, '26 09:00', balance: 980);
      expect((await numbers()).$1, 980);
    });

    test('keeps its day in another time zone', () async {
      await send('updateSettings', {'timeZone': 'America/New_York'});
      await import(statement([line(1, -45, 26)], balance: (955, 26)));
      await send('updateSettings', {'timeZone': 'Asia/Tokyo'});

      // The day after: it is not in the balance.
      await import(statement([line(2, -20, 27)]));

      expect(await numbers(), (935, 65, 0));
      final view = (await feed()).current.balances.firstWhere(
        (balance) => balance.accountId == card,
      );
      // The end of December 26 in Tokyo.
      expect(view.asOf, DateTime.utc(2026, 12, 26, 14, 59, 59));
    });

    test('has a line of its day, whatever the time of it is', () async {
      await send('updateSettings', {'timeZone': 'America/New_York'});
      // 23:30 on December 26 by the clock of another zone.
      await import(
        statement([line(1, -45, 26, at: '10:00')], balance: (955, 26)),
      );
      await send('updateSettings', {'timeZone': 'Asia/Tokyo'});
      await import(
        statement([
          {...line(2, -20, 26), 'occurredAt': '2026-12-27T10:00:00.000Z'},
        ]),
      );

      expect((await numbers()).$1, 955);
    });
  });

  test('old lines do not change a closed period or a payout', () async {
    await send('addPlanItem', {
      'kind': 'incomeSchedule',
      'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
      'effectiveFrom': '2026-12-28',
    });
    Future<void> confirm(String date, num euros, [String? inflow]) =>
        send('confirmPayout', {
          'expectedDate': date,
          'amount': _money(euros),
          'actualDate': date,
          'transactionId': ?inflow,
          'closingMarks': <Object>[],
        });
    go('2027-01-15 12:00');
    final inflow =
        (await send('recordTransaction', {
              'accountId': card,
              'amount': _money(2000),
              'occurredAt': '2027-01-15T10:00:00.000Z',
              'intent': 'review',
            }))!
            as Json;
    await confirm('2027-01-15', 2000, inflow['transactionId']! as String);
    go('2027-02-15 12:00');
    await confirm('2027-02-15', 1500);
    Future<Object> closed() async => [
      await server.rows(
        "SELECT p::text FROM periods p WHERE status = 'closed' ORDER BY id",
      ),
      await server.rows('SELECT p::text FROM payouts p ORDER BY id'),
      await server.rows('SELECT m::text FROM item_marks m ORDER BY id'),
    ];
    final before = await closed();
    final spent = (await feed()).current.everydaySpent;

    final [_, payout, _] = await import({
      ...statement([
        line(1, -700, 25),
        {...line(2, 2100, 25), 'occurredOn': '2027-01-14'},
        {...line(3, -33, 25), 'occurredOn': '2027-01-20'},
      ]),
      'balance': {'amount': _money(50), 'date': '2027-01-31'},
    });
    expect(await closed(), before);
    expect((await feed()).current.everydaySpent, spent);

    // The same payout by the word of the bank.
    final [same] = await import(
      statement([
        {...line(4, 2000, 25), 'occurredOn': '2027-01-15'},
      ]),
    );
    await resolve(same, 'merge');
    expect(await closed(), before);
    expect(await transactionsOf("id = '$payout' AND merged_into IS NULL"), [
      payout,
    ]);
  });

  test('a closed period keeps a payment that a line corrects', () async {
    await send('addPlanItem', {
      'kind': 'incomeSchedule',
      'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
      'effectiveFrom': '2026-12-28',
    });
    final plan =
        (await send('addPlanItem', {
              'kind': 'mandatoryPayment',
              'data': {
                'type': 'mandatoryPayment',
                'name': 'Rent',
                'amount': _money(300),
                'frequency': {'type': 'everyPeriod', 'day': 29},
                'accountId': card,
              },
              'effectiveFrom': '2026-12-28',
            }))!
            as Json;
    go('2026-12-29 18:00');
    final paid = await notify(-300, '29 12:00');
    await enter(-45, '29 13:00');
    await send('markPayment', {
      'itemId': plan['itemId'],
      'occurrence': '2026-12-29',
      'mark': 'paid',
      'transactionId': paid,
    });
    for (final (date, next) in [
      ('2027-01-15', '2027-01-15 12:00'),
      ('2027-02-15', '2027-02-15 12:00'),
    ]) {
      go(next);
      await send('confirmPayout', {
        'expectedDate': date,
        'amount': _money(1000),
        'actualDate': date,
        'closingMarks': <Object>[],
      });
    }
    Future<Object> closed() async => [
      await server.rows(
        "SELECT p::text FROM periods p WHERE status = 'closed' ORDER BY id",
      ),
      await server.rows('SELECT p::text FROM payouts p ORDER BY id'),
      await server.rows('SELECT m::text FROM item_marks m ORDER BY id'),
    ];
    final before = await closed();
    final (onCard, _, _) = await numbers();

    // The bank has taken 3 more, the entry by hand is as it was.
    final sent = statement([line(1, -303, 29), line(2, -45, 30)], file: 1);
    expect(await preview(sent), ['duplicate', 'duplicate']);
    final [rent, shop] = await import(sent);
    await resolve(rent, 'merge');
    await resolve(shop, 'merge');
    expect(await closed(), before);
    expect((await numbers()).$1, onCard - 3);
    expect(
      await server.command(token, 'importStatement', sent),
      isError(422, 'fileAlreadyImported', {'date': '2027-02-15'}),
    );
    expect(await preview({...sent, 'fileHash': 'f' * 64}), ['known', 'known']);

    await send('unmerge', {'transactionId': rent});
    expect(await transactionsOf('merged_into IS NOT NULL'), [shop]);
    expect(await closed(), before);
  });

  group('a difference that was confirmed as a payment', () {
    late String rent;
    late String payment;

    setUp(() async {
      await send('addPlanItem', {
        'kind': 'incomeSchedule',
        'data': {'type': 'incomeSchedule', 'day': 15, 'accountId': card},
        'effectiveFrom': '2026-12-28',
      });
      final item = await send('addPlanItem', {
        'kind': 'mandatoryPayment',
        'data': {
          'type': 'mandatoryPayment',
          'name': 'Rent',
          'amount': _money(300),
          'frequency': {'type': 'everyPeriod', 'day': 29},
          'accountId': card,
        },
        'effectiveFrom': '2026-12-28',
      });
      rent = (item! as Json)['itemId']! as String;
    });

    Future<Object> stored() async => [
      await server.rows(
        'SELECT amount, remaining, assignment::text, merged_into::text '
        "FROM transactions WHERE id = '$payment'",
      ),
      await server.rows('SELECT m::text FROM item_marks m'),
    ];

    Future<void> confirm() async {
      payment = (await transactionsOf("kind = 'discrepancy'")).single;
      await send('markPayment', {
        'itemId': rent,
        'occurrence': '2026-12-29',
        'mark': 'paid',
        'transactionId': payment,
      });
    }

    Future<void> confirmExact() async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(700),
        'kind': 'available',
        'at': '2026-12-27T14:00:00.000Z',
      });
      await confirm();
    }

    test('stays with the lines of the days before it', () async {
      await confirmExact();
      final before = await stored();
      final (balance, everyday, _) = await numbers();

      await import(
        statement([line(1, -250, 26), line(2, -260, 25), line(3, -20, 26)]),
      );

      expect(await stored(), before);
      expect(await queue(), [
        ('large', -250),
        ('large', -260),
        ('discrepancy', 530),
      ]);
      expect(await numbers(), (balance, everyday, 3));

      // It is a part of that.
      await import(statement([line(1, 250, 26, text: 'Refund')]));
      expect(await queue(), [
        ('large', -250),
        ('large', -260),
        ('discrepancy', 280),
        ('large', 250),
      ]);
      expect(await stored(), before);
    });

    test('stays, what is new is less by a line of the same import', () async {
      await confirmExact();
      final before = await stored();

      await import(statement([line(1, -550, 26), line(2, 250, 27)]));

      expect(await stored(), before);
      expect(await queue(), [
        ('large', -550),
        ('large', 250),
        ('discrepancy', 300),
      ]);
    });

    test('stays with a line that a balance of its day may have', () async {
      await send('recordBalance', {
        'accountId': card,
        'amount': _money(1000),
        'kind': 'available',
        'at': '2026-12-26T12:00:00.000Z',
      });
      await confirmExact();
      final before = await stored();

      await import(statement([line(1, -250, 26)]));

      expect(await stored(), before);
      expect(await queue(), [('large', -250), ('discrepancy', 250)]);
      expect((await numbers()).$1, 700);
    });

    test('is the same as its own line', () async {
      await confirmExact();
      final (balance, everyday, _) = await numbers();

      final [same] = await import(statement([line(1, -300, 27)]));
      await resolve(same, 'merge');

      expect(await numbers(), (balance, everyday, 0));
      expect(await queue(), isEmpty);
    });

    test('a line that is the payment waits when that is undone', () async {
      final [small, own] = await import(
        statement([line(1, -45, 27), line(2, -300, 27)]),
      );
      payment = own;

      for (final paid in [small, own]) {
        await send('markPayment', {
          'itemId': rent,
          'occurrence': '2026-12-29',
          'mark': 'paid',
          'transactionId': paid,
        });
      }

      // The other one is the payment now, the small one is everyday again.
      expect(await queue(), isEmpty);
      expect((await numbers()).$2, 45);
      expect(await server.rows('SELECT mark FROM item_marks'), hasLength(1));

      await send('unassign', {
        'transactionId': own,
        'assignment': {
          'type': 'paymentPaid',
          'itemId': rent,
          'occurrence': '2026-12-29',
        },
      });
      expect(await queue(), [('large', -300)]);
      expect(await server.rows('SELECT mark FROM item_marks'), isEmpty);
    });

    test('says nothing about a line of its own day', () async {
      await confirmExact();
      final before = await stored();

      // Spent in the evening, after the balance.
      await import(statement([line(1, -250, 27)], balance: (450, 27)));

      expect(await stored(), before);
      expect(await queue(), [('large', -250)]);
      expect((await numbers()).$1, 450);
    });

    test('of a statement stays in another time zone too', () async {
      await import(statement([], balance: (700, 26)));
      await confirm();
      final before = await stored();
      await send('updateSettings', {'timeZone': 'America/Los_Angeles'});

      await import(statement([line(1, -250, 26)]));

      expect(await stored(), before);
      expect(await queue(), [('large', -250), ('discrepancy', 250)]);
      expect((await numbers()).$1, 700);
    });

    for (var seed = 0; seed < 15; seed++) {
      test('stays with any statements, seed $seed', () async {
        final random = Random(seed);
        await confirmExact();
        final before = await stored();
        final (balance, everyday, _) = await numbers();
        // All of different amounts, from the threshold on, after the first
        // balance.
        final all = [
          for (var i = 0; i < 12; i++)
            line(i + 1, -(200 + 10 * i + random.nextInt(9)), 25 + i % 2),
        ];

        for (var round = 0; round < 5; round++) {
          final from = random.nextInt(8);
          final isReissued = random.nextInt(3) == 0;
          final later = await import(
            statement([
              for (final line in all.sublist(from, from + 4))
                {...line, if (isReissued) 'statementLine': 'Card $round'},
            ]),
          );
          final waiting = {
            for (final [id] in await server.rows('''
              SELECT transaction_id::text FROM review_items
              WHERE kind = 'duplicate' AND status = 'waiting'
            '''))
              id,
          };

          for (final id in later.where(waiting.contains)) {
            await resolve(id, random.nextBool() ? 'merge' : 'different');
          }

          expect(await stored(), before);
          // The balance has exactly what counts.
          expect(
            await server.rows('''
              SELECT coalesce(sum(coalesce(remaining, amount)), 0)::int
              FROM transactions
              WHERE id <> '$payment' AND merged_into IS NULL
                AND id NOT IN (
                  SELECT transaction_id FROM review_items
                  WHERE kind = 'duplicate' AND status = 'waiting'
                )
            '''),
            [
              [0],
            ],
          );
          final (nowBalance, nowEveryday, _) = await numbers();
          expect((nowBalance, nowEveryday), (balance, everyday));
        }
      });
    }
  });

  group('a line of a purchase from a goal', () {
    late String goal;

    setUp(() async {
      final item = await send('addPlanItem', {
        'kind': 'goal',
        'data': {
          'type': 'goal',
          'name': 'Bike',
          'accountId': savings,
          'target': _money(3000),
          'kind': 'asap',
          'contribution': _money(100),
        },
        'effectiveFrom': '2026-12-28',
      });
      goal = (item! as Json)['itemId']! as String;
      await send('assign', {
        'transactionId': await enter(300, '25 10:00', on: savings),
        'assignment': {
          'type': 'toSavings',
          'splits': [
            {
              'target': {'type': 'goal', 'itemId': goal},
              'amount': _money(300),
            },
          ],
        },
      });
    });

    Future<num> saved() async =>
        (await feed()).savings.single.accumulated.minor / 100;
    Future<num> onSavings() async =>
        (await feed()).current.balances
            .firstWhere((balance) => balance.accountId == savings)
            .available
            .minor /
        100;
    Future<void> spend(String id) => send('assign', {
      'transactionId': id,
      'assignment': {'type': 'fromGoal', 'goalId': goal},
    });
    Future<void> cancel(String id) =>
        send('cancelWithdrawal', {'transactionId': id});

    test('takes the money once, and the purchase can be cancelled', () async {
      final bought = await enter(-200, '26 10:00', on: savings);
      await spend(bought);
      final [same, other] = await import(
        statement([line(1, -200, 27), line(2, -50, 27)], on: savings),
      );
      // Only the user takes money out of a goal.
      expect((await saved(), await onSavings()), (100, 1050));

      await resolve(same, 'merge');
      expect((await saved(), await onSavings()), (100, 1050));
      await cancel(bought);
      expect((await saved(), await onSavings()), (300, 1050));

      await send('unmerge', {'transactionId': same});
      expect((await saved(), await onSavings()), (300, 850));

      // No more than there is.
      await spend(same);
      await spend(bought);
      expect(await saved(), 0);
      expect(await transactionsOf("id = '$other' AND assignment IS NULL"), [
        other,
      ]);
    });

    test('of a goal that is closed since is still the same', () async {
      final bought = await enter(-300, '26 10:00', on: savings);
      await spend(bought);
      await send('archiveGoal', {'goalId': goal});

      final [same] = await import(
        statement([line(1, -300, 26)], on: savings, balance: (1000, 26)),
      );
      await resolve(same, 'merge');

      expect(await onSavings(), 1000);
      expect((await feed()).savings, isEmpty);
      expect(await queue(), isEmpty);
    });

    test('with another amount is merged only without the purchase', () async {
      await send('saveNotificationSource', {
        'package': _bank,
        'appLabel': 'Bank',
        'accountId': savings,
        'silenceDays': 3,
        'warningHidden': false,
      });
      final bought = await notify(-200, '26 10:00');
      await spend(bought);
      final [same] = await import(statement([line(1, -202, 26)], on: savings));
      final [[item]] = await server.rows(
        "SELECT id::text FROM review_items WHERE transaction_id = '$same'",
      );
      await server.sync(token);
      final before = await server.dump();
      expect(
        await server.command(token, 'resolveDuplicate', {
          'reviewItemId': item,
          'decision': 'merge',
        }),
        isError(422, 'splitMismatch', isEmpty),
      );
      expect(await server.dump(), before);

      await cancel(bought);
      await resolve(same, 'merge');
      expect((await saved(), await onSavings()), (300, 1098));
    });
  });

  test('an account in the second currency has its own statements', () async {
    await send('updateSettings', {
      'secondCurrency': 'USD',
      'modules': ['secondCurrency'],
      'thresholds': {
        'primary': _money(200),
        'second': {'minor': 5000, 'currency': 'USD'},
      },
    });
    Json dollars(int minor) => {'minor': minor, 'currency': 'USD'};
    final second = await createAccount(
      'everyday',
      role: 'second',
      balance: dollars(100000),
    );

    await import({
      ...statement([
        {...line(1, 0, 28), 'amount': dollars(-6000)},
      ], on: second),
      'balance': {'amount': dollars(80000), 'date': '2026-12-28'},
    });

    expect(await queue(), [('large', -60), ('discrepancy', -140)]);
    expect((await numbers()).$1, 1000);
  });

  test('a wrong statement is refused, and nothing of it stays', () async {
    final good = line(1, -45, 25);
    for (final (sent, code, params) in <(Json, String, Object)>[
      (statement([good], on: template), 'notFound', isEmpty),
      (
        {
          ...statement([good]),
          'templateId': card,
        },
        'notFound',
        isEmpty,
      ),
      (
        statement([
          good,
          {
            ...line(2, -1, 25),
            'amount': {'minor': -1, 'currency': 'USD'},
          },
        ]),
        'invalidPayload',
        {'field': 'payload.lines[1].amount'},
      ),
      (
        {
          ...statement([good]),
          'balance': {
            'amount': {'minor': 1, 'currency': 'USD'},
            'date': '2026-12-25',
          },
        },
        'invalidPayload',
        {'field': 'payload.balance.amount'},
      ),
      (statement([]), 'invalidPayload', {'field': 'payload.lines'}),
      (statement([good, line(2, 0, 25)]), 'zeroAmount', isEmpty),
      (statement([good, line(2, -1, 29)]), 'futureDate', isEmpty),
      (statement([good], balance: (1, 29)), 'futureDate', isEmpty),
      (
        statement([
          {...good, 'occurredAt': '2062-12-25T10:00:00.000Z'},
        ]),
        'futureDate',
        isEmpty,
      ),
      (
        {
          ...statement([good]),
          'lines': [
            {...good, 'text': 'x'},
          ],
        },
        'invalidPayload',
        {'field': 'payload.lines[0].text'},
      ),
    ]) {
      await refuses(sent, code, params);
    }

    // Archived: it takes nothing new.
    await server.rows(
      "UPDATE accounts SET status = 'archived' WHERE id = '$savings'",
    );
    await refuses(statement([good], on: savings), 'notFound', isEmpty);
  });

  test('a statement for the user of another account is not found', () async {
    await server.createUser('boris', _password);
    final boris = await server.token('boris', _password);
    await server.command(boris, 'updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Etc/UTC',
    });
    final own = await server.command(boris, 'createAccount', {
      'name': 'Card',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(1),
    });
    final account = (own.json!['result']! as Json)['accountId']! as String;
    final foreign = statement([line(1, -45, 25)], file: 1);
    final before = await server.dump();

    // The account of anna, then her template.
    for (final sent in [
      {...foreign, 'templateId': await addTemplate('boris')},
      {...foreign, 'accountId': account},
    ]) {
      expect(await askPreview(sent, by: boris), isError(422, 'notFound'));
      expect(
        await server.command(boris, 'importStatement', sent),
        isError(422, 'notFound'),
      );
    }
    await server.rows(
      "DELETE FROM templates WHERE kind = 'statement' "
      "AND id <> '$template'",
    );
    expect(await server.dump(), before);

    // Each has files and lines of their own.
    await import(foreign);
    final reply = await server.command(boris, 'importStatement', {
      ...foreign,
      'accountId': account,
      'templateId': await addTemplate('boris'),
    });
    expect(reply.status, 200);
    expect(await server.rows('SELECT id FROM transactions'), hasLength(2));
  });

  test('without a session there is no preview', () async {
    final reply = await server.request(
      'POST',
      '/v1/import/preview',
      body: statement([]),
    );
    expect(reply.status, 401);

    await server.logout(token);
    expect(await askPreview(statement([])), isError(401, 'sessionTerminated'));
  });

  test('a preview wakes nobody and lets others go on', () async {
    // Each session has only one request that waits.
    final tablet = await server.token('anna', _password, deviceId: deviceB);
    await server.sync(token);
    final rev = (await server.sync(tablet)).json!['rev']! as int;
    final waiting = server.sync(tablet, since: rev, wait: 25);
    await preview(statement([line(1, -45, 25)]));

    // The first thing that wakes it is the entry.
    await enter(-7, '25 12:00');
    final batch = SyncBatch.fromJson((await waiting).json);
    expect([
      for (final change in batch.changes) change.row?['amount'],
    ], contains(-700));
  });

  /// Runs [act] while something else has the lock of [login].
  Future<void> whileLocked(String login, Future<void> Function() act) async {
    // The first request of a day waits for the lock before all others.
    await server.sync(token);
    final [[id]] = await server.rows(
      "SELECT id::text FROM users WHERE login = '$login'",
    );
    final isLocked = Completer<void>();
    final end = Completer<void>();
    final lock = server.db.transaction((tx) async {
      await lockUser(tx, UserId(id! as String));
      isLocked.complete();
      await end.future;
    });
    await isLocked.future;

    try {
      await act();
    } finally {
      end.complete();
      await lock;
    }
  }

  group('two imports at once, the second one is asked for again,', () {
    /// The first one waits for the lock while the second one is refused.
    Future<List<Reply>> both(
      Future<Reply> Function() ask,
      Future<Reply> Function() askNext,
    ) async {
      late final Future<Reply> first;
      await whileLocked('anna', () async {
        first = ask();
        await waitForLock(server.db);
        expect(await askNext(), isError(429, 'loginBusy'));
      });

      return [await first, await askNext()];
    }

    for (final isSameFile in [true, false]) {
      test('record each line once, one file: $isSameFile', () async {
        final lines = [line(1, -45, 25), line(2, -45, 25), line(3, -300, 25)];
        final [first, next] = [
          for (final file in [1, isSameFile ? 1 : 2])
            () => server.command(
              token,
              'importStatement',
              statement(lines, file: file),
            ),
        ];
        final replies = await both(first, next);

        expect(
          [for (final reply in replies) reply.status],
          [200, isSameFile ? 422 : 200],
        );
        expect(await transactionsOf('true'), hasLength(3));
        expect(await numbers(), (610, 390, 1));
      });
    }

    test('a preview sees what was imported', () async {
      final lines = [line(1, -45, 25)];
      final replies = await both(
        () =>
            server.command(token, 'importStatement', statement(lines, file: 1)),
        () => askPreview(statement(lines, file: 2)),
      );

      expect(replies.first.status, 200);
      expect(
        (replies.last.json!['lines']! as List).single,
        containsPair('status', 'known'),
      );
    });
  });

  test('the text of a line is kept as it is and is not logged', () async {
    final sent = {
      ...statement([
        {...line(1, -45, 25, text: _text, id: _text), 'merchant': _text},
        // Half of a pair of code units: the text was cut there.
        line(2, -7, 25, text: 'Cut \ud83d'),
      ]),
      'fileName': _text,
    };
    await import(sent);

    expect(
      await server.rows('''
        SELECT t.statement_line, t.merchant, t.external_id, i.file_name,
          i.line_count, i.period_from::text, i.period_to::text
        FROM transactions t JOIN imports i ON i.id = t.import_id
        ORDER BY t.rev LIMIT 1
      '''),
      [
        [_text, _text, _text, _text, 2, '2026-12-01', '2026-12-31'],
      ],
    );
    final changes = SyncBatch.fromJson((await server.sync(token)).json).changes;
    expect(
      changes.map((change) => change.row?['statement_line']),
      contains(_text),
    );
    final imported = changes.singleWhere((c) => c.entity == 'imports').row!;
    expect(imported['file_name'], _text);
    expect(imported['line_count'], 2);

    await refuses(
      {
        ...sent,
        'fileHash': 'a1' * 32,
        'lines': [line(1, 0, 25, text: _text)],
      },
      'zeroAmount',
      isEmpty,
    );
    for (final part in ['Coffee', 'DROP', 'Cut', 'statement.csv', '45']) {
      expect('${server.log}', isNot(contains(part)));
    }
  });

  test('the other device gets every change of an import', () async {
    await notify(-45, '25 12:00', isHold: true);
    final since = SyncBatch.fromJson((await server.sync(token)).json).rev;
    await import(
      statement(
        [
          for (var i = 0; i < 1500; i++) line(i, -1 - i / 100, 25, text: '$i'),
          line(1500, -45, 26),
        ],
        balance: (1, 26),
      ),
    );

    Future<Map<String, Json?>> read(int from) async {
      final rows = <String, Json?>{};
      var rev = from;

      while (true) {
        final batch = SyncBatch.fromJson(
          (await server.sync(token, since: rev)).json,
        );
        for (final change in batch.changes) {
          rows[change.id] = change.row;
        }
        if (!batch.hasMore) return rows;
        rev = batch.rev;
      }
    }

    final news = await read(since);
    final all = await read(0);
    expect(news.length, greaterThan(1502));
    for (final MapEntry(:key, :value) in news.entries) {
      expect(value, all[key]);
    }
    final [[revs, last]] = await server.rows('''
      SELECT count(DISTINCT rev) = count(*), max(rev) FROM change_log
    ''');
    expect(revs, isTrue);
    expect([
      [last],
    ], await server.rows('SELECT rev FROM users'));
  });

  test('S-16h: the largest preview passes', () async {
    final sent = statement([
      for (var i = 0; i < 10000; i++)
        line(i, -0.01, 25, text: '$i'.padRight(1000, 'x')),
    ]);
    expect(utf8.encode(jsonEncode(sent)).length, greaterThan(10000000));
    final reply = await askPreview(sent);

    expect(reply.status, 200);
    expect(reply.json!['lines'], hasLength(10000));
    expect(reply.json!['total'], _money(-100));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('one import of a user at once, the others keep no connection', () async {
    await server.createUser('eve', _password);
    final other = await server.token('eve', _password);
    final sent = statement([line(1, -45, 27)]);
    final id = server.random.uuid();
    late final Future<Reply> first;
    late final List<Reply> more;

    await whileLocked('anna', () async {
      first = askPreview(sent);
      await waitForLock(server.db);
      final asked = [
        for (var i = 0; i < 12; i++) askPreview(sent),
        server.command(token, 'importStatement', sent, id: id),
      ];
      expect((await server.sync(other)).status, 200);
      more = await asked.wait;
    });

    expect((await first).status, 200);
    expect(more, everyElement(isError(429, 'loginBusy')));
    // The import is not lost.
    final done = await server.command(token, 'importStatement', sent, id: id);
    expect(done.status, 200);
    expect(await server.rows('SELECT 1 FROM imports'), hasLength(1));
  });

  test('only some imports at once on the server, a refused one gives its '
      'place back', () async {
    final tokens = <String>[];
    for (var i = 0; i < maxConcurrentImports; i++) {
      await server.createUser('user$i', _password);
      tokens.add(await server.token('user$i', _password));
    }
    final sent = statement([line(1, -45, 27)]);

    await whileLocked('user0', () async {
      final waiting = askPreview(sent, by: tokens.first);
      await waitForLock(server.db);
      // The account is of another user.
      for (var i = 0; i < 3; i++) {
        expect(
          await askPreview(sent, by: tokens.last),
          isError(422, 'notFound'),
        );
      }
      expect((await askPreview(sent)).status, 200);
      await whileLocked('user1', () async {
        final second = askPreview(sent, by: tokens.last);
        await waitForLock(server.db, 2);
        expect(await askPreview(sent), isError(429, 'loginBusy'));
        expect(waiting, completes);
        expect(second, completes);
      });
    });
    expect((await askPreview(sent)).status, 200);
  });

  test('the next import is of the one who has waited, not of the one who asks '
      'again', () async {
    final others = <String>[];
    for (var i = 0; i < maxConcurrentImports; i++) {
      await server.createUser('user$i', _password);
      others.add(await server.token('user$i', _password));
    }
    final sent = statement([line(1, -45, 27)]);
    var isAnswered = false;

    Future<void> askAgain(String by) async {
      while (!isAnswered) {
        // The account is of another user.
        expect(await askPreview(sent, by: by), isError(422, 'notFound'));
      }
    }

    late final List<Future<void>> asking;
    late final Future<Reply> own;
    await whileLocked('user0', () async {
      await whileLocked('user1', () async {
        asking = [for (final by in others) askAgain(by)];
        await waitForLock(server.db, 2);
        own = askPreview(sent).whenComplete(() => isAnswered = true);
        // It has taken its place in the queue.
        await server.sync(token);
      });
    });

    expect((await own).status, 200);
    await asking.wait;
  });

  test('the commands of a user wait without connections', () async {
    await server.createUser('eve', _password);
    final other = await server.token('eve', _password);
    late final List<Future<Reply>> sent;

    await whileLocked('anna', () async {
      sent = [
        for (var i = 0; i < 20; i++)
          server.command(token, 'updateSettings', {
            'thresholds': {'primary': _money(200 + i)},
          }),
      ];
      expect((await server.sync(other)).status, 200);
    });

    expect((await sent.wait).map((reply) => reply.status).toSet(), {200});
  });

  for (final (kind, oks) in [
    ('sign-ins', databaseConnections + 2),
    ('changes of the password', 1),
    ('first requests of a day', databaseConnections + 2),
  ]) {
    test('the $kind of a user wait without connections', () async {
      await server.createUser('eve', _password);
      late final Future<List<Reply>> sent;

      await whileLocked('anna', () async {
        if (kind == 'first requests of a day') {
          server.clock.advance(const Duration(days: 1));
        }

        sent = [
          for (var i = 0; i < databaseConnections + 2; i++)
            switch (kind) {
              'sign-ins' => server.login('anna', _password),
              'first requests of a day' => server.sync(token),
              _ => server.changePassword(token, _password, 'another horse'),
            },
        ].wait;

        // The passwords are hashed in their order, so those before are done. A
        // change needs two, with requests between them.
        for (var i = 0; i < 5; i++) {
          expect((await server.login('eve', _password)).status, 200);
        }
      });

      final statuses = [for (final reply in await sent) reply.status];
      expect(statuses.where((status) => status < 300), hasLength(oks));
      expect(statuses, isNot(contains(503)));
    });
  }

  test('the queue of a user is full of commands, a sign-in, a change of the '
      'password and the end of a session still wait their turn', () async {
    await server.createUser('eve', _password);
    final [stolen, phone, tablet] = [
      token,
      for (final device in [deviceA, deviceB])
        await server.token('anna', _password, deviceId: device),
    ];
    late final Future<List<Reply>> commands;
    late final Future<List<Reply>> own;

    await whileLocked('anna', () async {
      final sent = [
        for (var i = 0; i < maxWaitingCommands + 2; i++)
          server.command(stolen, 'updateSettings', {
            'thresholds': {'primary': _money(200 + i)},
          }),
      ];
      commands = sent.wait;
      expect(await Future.any(sent), isError(429, 'loginBusy'));

      own = [
        server.login('anna', _password),
        server.logout(tablet),
        server.changePassword(phone, _password, 'another horse'),
      ].wait;

      // The passwords are hashed in their order, so those before are done. A
      // change needs two, with requests between them.
      for (var i = 0; i < 5; i++) {
        expect((await server.login('eve', _password)).status, 200);
      }
    });

    expect((await own).map((reply) => reply.status), [200, 204, 204]);
    await commands;
    // The change has ended the stolen session.
    expect((await server.sync(stolen)).status, 401);
  });

  test('only some commands of a user wait, the others are refused', () async {
    late final List<Future<Reply>> sent;

    await whileLocked('anna', () async {
      sent = [
        for (var i = 0; i < maxWaitingCommands + 3; i++)
          server.command(token, 'updateSettings', {
            'thresholds': {'primary': _money(200 + i)},
          }),
      ];
      // Both: one that comes after the lock could find a place.
      expect(
        await Stream.fromFutures(sent).take(2).toList(),
        everyElement(isError(429, 'loginBusy')),
      );
    });

    final statuses = [for (final reply in await sent.wait) reply.status];
    // One of them runs.
    expect(
      statuses.where((status) => status == 200),
      hasLength(maxWaitingCommands + 1),
    );
    expect(statuses.where((status) => status == 429), hasLength(2));
  });

  test('a preview is refused as well when too many commands wait', () async {
    late final Future<List<Reply>> commands;

    await whileLocked('anna', () async {
      final sent = [
        for (var i = 0; i < maxWaitingCommands + 2; i++)
          server.command(token, 'updateSettings', {
            'thresholds': {'primary': _money(200 + i)},
          }),
      ];
      commands = sent.wait;
      expect(await Future.any(sent), isError(429, 'loginBusy'));

      expect(
        await askPreview(statement([line(1, -45, 25)])),
        isError(429, 'loginBusy'),
      );
    });

    await commands;
  });

  test('S-16h: the sum of the lines has the limit of an amount', () async {
    const most = maxAmountMinor / 100;
    final sent = statement([line(1, -most, 25), line(2, -0.01, 25)]);

    await refuses(sent, 'invalidPayload', {'field': 'payload.lines'});
    await refuses(
      statement([for (var i = 0; i < 10000; i++) line(i, -most, 25)]),
      'invalidPayload',
      {'field': 'payload.lines'},
    );
    // Only the whole sum counts.
    final reply = await askPreview(
      statement([
        for (var i = 0; i < 10; i++) line(i, -most, 25),
        for (var i = 10; i < 20; i++) line(i, most, 25),
      ]),
    );
    expect(reply.status, 200);
    expect(reply.json!['total'], _money(0));
  });

  // For zero rows it reads everything of the user to check a reference: a
  // statement could take a minute.
  test('PostgreSQL knows how many rows a large statement has', () async {
    await server.rows('ANALYZE');
    final reply = await askPreview(
      statement([
        for (var i = 0; i <= importChunk; i++) line(i, -1, 25, text: '$i'),
      ]),
    );

    expect(reply.status, 200);
    expect(
      await server.rows(
        "SELECT reltuples::int FROM pg_class WHERE relname = 'transactions'",
      ),
      [
        [importChunk],
      ],
    );
  });

  // A search through all of them for each line took minutes, and the others
  // waited for up to 20 seconds.
  for (final (kind, account, amount) in [
    ('transfers', 'savings', 10000),
    ('duplicates', 'everyday', -10000),
  ]) {
    test('10,000 equal $kind do not hold up the server', () async {
      await server.createUser('eve', _password);
      final other = await server.token('eve', _password);
      await server.rows("""
        INSERT INTO transactions (user_id, id, account_id, amount, occurred_on,
          source, status, kind, rev, recorded_rev)
        SELECT user_id, gen_random_uuid(), id, $amount, '2026-12-25', 'manual',
          'posted', 'everyday', 1, 0
        FROM accounts, generate_series(1, 10000) WHERE type = '$account'
      """);
      final sent = statement([
        for (var i = 0; i < 10000; i++) line(i, -100, 25, text: 'Line $i'),
      ]);

      var isDone = false;
      var longest = Duration.zero;
      final all = Stopwatch()..start();
      final reply = askPreview(sent).whenComplete(() => isDone = true);

      while (!isDone) {
        final one = Stopwatch()..start();
        expect((await server.sync(other)).status, 200);
        if (one.elapsed > longest) longest = one.elapsed;
      }

      expect((await reply).status, 200);
      expect(all.elapsed, lessThan(const Duration(seconds: 60)));
      expect(longest, lessThan(const Duration(seconds: 5)));
    }, timeout: const Timeout(Duration(minutes: 8)));
  }

  // The bank corrects the amount of a line from statement to statement. At the
  // end no entry by hand is left, and only the last words of the bank count.
  for (var seed = 0; seed < 20; seed++) {
    test('entries are deleted in any order between corrected lines, seed '
        '$seed', () async {
      final random = Random(seed);
      const words = [-45, -47, -49];
      final purchases = [
        for (var i = 0; i < 3; i++) (day: 25 + random.nextInt(3), id: 'tx-$i'),
      ];
      final purchaseOf = <String, int>{};
      final said = <int, num>{};

      Future<void> decide() async {
        while (true) {
          final found = await server.rows('''
            SELECT transaction_id::text, other_transaction_id::text
            FROM review_items
            WHERE kind = 'duplicate' AND status = 'waiting' ORDER BY rev
          ''');
          if (found.isEmpty) return;

          final [later, first] = found[random.nextInt(found.length)];
          await resolve(
            later! as String,
            purchaseOf[later] == purchaseOf[first] ? 'merge' : 'different',
          );
        }
      }

      Future<void> delete(String entered) async {
        for (final merged in await transactionsOf(
          "merged_into = '$entered' OR id = '$entered' "
          'AND merged_into IS NOT NULL',
        )) {
          await send('unmerge', {'transactionId': merged});
        }

        await send('deleteTransaction', {'transactionId': entered});
      }

      final steps = <Future<void> Function()>[
        for (final (i, purchase) in purchases.indexed)
          for (var n = random.nextInt(3); n > 0; n--)
            () async {
              final id = await enter(
                words[random.nextInt(2)],
                '${purchase.day} 12:00',
              );
              purchaseOf[id] = i;
            },
      ]..shuffle(random);

      Future<void> deleteOne() async {
        final counted = await transactionsOf("""
          source = 'manual' AND deleted_at IS NULL AND NOT EXISTS (
            SELECT 1 FROM review_items r WHERE r.transaction_id = transactions.id
              AND r.kind = 'duplicate' AND r.status = 'waiting'
          )""");
        if (counted.isEmpty) return;

        await delete(counted[random.nextInt(counted.length)]);
      }

      for (final euros in words) {
        if (steps.isNotEmpty) await steps.removeLast()();
        if (random.nextInt(3) == 0) await decide();

        final sent = <int>[
          for (var i = 0; i < 3; i++)
            if (random.nextInt(4) > 0) i,
        ];
        if (sent.isEmpty) continue;

        final ids = await import(
          statement([
            for (final i in sent)
              line(i, euros, purchases[i].day, id: purchases[i].id),
          ]),
        );
        for (final (n, id) in ids.indexed) {
          purchaseOf[id] = sent[n];
          said[sent[n]] = euros;
        }

        if (random.nextBool()) await decide();
        if (random.nextBool()) await deleteOne();
      }

      while ((await transactionsOf("source = 'manual' AND deleted_at IS NULL"))
          .isNotEmpty) {
        if (random.nextBool()) await decide();
        await deleteOne();
      }
      await decide();

      final spent = -said.values.fold<num>(0, (a, b) => a + b);
      expect(await numbers(), (1000 - spent, spent, 0));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  // The bank knows only the purchases. The user gets notifications, enters some
  // of them and imports statements that overlap, some with other descriptions.
  // At the end everything adds up to the word of the bank.
  for (var seed = 0; seed < 30; seed++) {
    test('any order of records and statements, seed $seed', () async {
      final random = Random(seed);
      final hasBalances = seed.isEven;
      final purchases = [
        for (var i = 0; i < 9; i++)
          (
            euros: [-3.5, -3.5, -12, -45, -250, 60][random.nextInt(6)],
            day: 25 + i ~/ 3,
            time: '${10 + i % 3 * 3}:00',
            hasId: random.nextBool(),
          ),
      ];
      num balanceAt(int count) =>
          purchases.take(count).fold(1000, (sum, p) => sum + p.euros);
      final purchaseOf = <String, int>{};

      Json lineOf(int i, int spelling) => line(
        i,
        purchases[i].euros,
        purchases[i].day,
        text: 'Purchase of the day ${purchases[i].day} v$spelling',
        id: purchases[i].hasId ? 'tx-$i' : null,
      );

      Future<void> bring(
        int from,
        int to,
        int spelling, {
        bool isLast = false,
      }) async {
        final indexes = [for (var i = from; i < to; i++) i];
        if (random.nextBool()) indexes.shuffle(random);
        final sent = statement(
          [
            for (final (n, i) in indexes.indexed)
              {...lineOf(i, spelling), 'lineNo': n},
          ],
          balance: hasBalances && (isLast || random.nextBool())
              ? (balanceAt(to), 24 + to ~/ 3)
              : null,
        );
        final shown = await preview(sent);
        final ids = await import(sent);
        final added = [
          for (final (n, status) in shown.indexed)
            if (status != 'known') indexes[n],
        ];
        for (final (n, id) in ids.indexed) {
          purchaseOf[id] = added[n];
        }
      }

      /// Two equal purchases of one day are one or the other.
      bool isSame(int a, int b) =>
          purchases[a].euros == purchases[b].euros &&
          purchases[a].day == purchases[b].day;

      Future<void> decide() async {
        while (true) {
          final found = await server.rows('''
            SELECT transaction_id::text, other_transaction_id::text
            FROM review_items
            WHERE kind = 'duplicate' AND status = 'waiting' ORDER BY rev
          ''');
          if (found.isEmpty) return;

          final [later, first] = found[random.nextInt(found.length)];
          final (a, b) = (purchaseOf[later], purchaseOf[first]);
          // An unknown one that the user has decided about.
          await resolve(
            later! as String,
            b == null || isSame(a!, b) ? 'merge' : 'different',
          );
        }
      }

      final steps = <Future<void> Function()>[];
      for (final (i, purchase) in purchases.indexed) {
        final at = '${purchase.day} ${purchase.time}';

        if (random.nextInt(3) > 0) {
          final balance = hasBalances && random.nextBool()
              ? balanceAt(i + 1)
              : null;
          steps.add(() async {
            final id = await notify(purchase.euros, at, balance: balance);
            purchaseOf[id] = i;
          });
        } else if (random.nextBool()) {
          steps.add(() async {
            final id = await enter(purchase.euros, at, intent: 'review');
            purchaseOf[id] = i;
          });
        }
      }
      steps.shuffle(random);

      for (final step in steps) {
        await step();
        if (random.nextInt(3) == 0) {
          final from = random.nextInt(3) * 3;
          await bring(from, min(9, from + 3 + random.nextInt(2) * 3), 0);
        }
        if (random.nextInt(3) == 0) await decide();
      }
      await bring(0, 9, 0, isLast: true);
      await decide();
      if (random.nextBool()) {
        await bring(0, 9, 1);
        await decide();
      }

      final total = balanceAt(9);
      final spent = 1000 - total;
      final (balance, everyday, _) = await numbers();
      expect(balance, closeTo(total, 0.001));
      expect(everyday, closeTo(spent, 0.001));
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}
