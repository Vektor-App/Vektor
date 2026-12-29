import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _bank = 'com.example.bank';
const _unknownId = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
final _key = 'a1' * 32;

typedef Json = Map<String, Object?>;

/// Amounts in the tests are in cents: 20000 is 200.00.
Json _money(int minor, [String currency = 'EUR']) => {
  'minor': minor,
  'currency': currency,
};

Json _template([Json changes = const {}]) => {
  'kind': 'notification',
  'package': _bank,
  'amount': r'(?<amount>\d+)',
  'balanceKind': 'available',
  ...changes,
};

const _ofStatements = <String, Object?>{
  'kind': 'statement',
  'fileType': 'csv',
  'header': 'Date;Text;Amount',
  'encoding': 'utf8',
  'separator': 'semicolon',
  'decimal': 'point',
  'dateFormat': 'yyyy-MM-dd',
  'date': 1,
  'description': [2],
  'amount': 3,
  'sign': 'minusIsExpense',
};

/// 1000.00 is on the card since 2026-12-24 00:00, the threshold is 200.00, and
/// the phone reads the app of the bank for the card. It is 18:00.
void main() {
  late AuthHarness server;
  late String token;
  late String card;
  late String template;

  Future<Object?> send(String type, Json payload, {String? by}) async {
    final reply = await server.command(by ?? token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return reply.json!['result'];
  }

  Future<String> createAccount(String name, {String? by}) async {
    final result = await send('createAccount', {
      'name': name,
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': _money(100000),
    }, by: by);

    return (result! as Json)['accountId']! as String;
  }

  Future<String> saveTemplate({String? by}) async =>
      ((await send('saveTemplate', {'template': _template()}, by: by))!
              as Json)['templateId']!
          as String;

  Future<String> setUpUser(String token) async {
    await send('updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Etc/UTC',
      'thresholds': {'primary': _money(20000)},
    }, by: token);
    final account = await createAccount('Card', by: token);
    await send('updateSettings', {'setupStep': 'done'}, by: token);

    return account;
  }

  Json source({String package = _bank, Json changes = const {}}) => {
    'package': package,
    'appLabel': 'Bank',
    'templateId': template,
    'accountId': card,
    'silenceDays': 3,
    'warningHidden': false,
    ...changes,
  };

  Future<void> bind({Json changes = const {}, String? by}) =>
      send('saveNotificationSource', source(changes: changes), by: by);

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    token = await server.token('anna', _password);
    card = await setUpUser(token);
    template = await saveTemplate();
    await bind();
    server.clock.advance(const Duration(hours: 18));
  });

  Json parsed(
    int amount, {
    int? balance,
    String kind = 'available',
    bool isHold = false,
    String? merchant,
  }) => {
    'amount': _money(amount),
    'isHold': isHold,
    'merchant': ?merchant,
    if (balance != null) 'balance': _money(balance),
    'balanceKind': kind,
  };

  /// A notification of [at], a time of 2026-12-24.
  Json notification(
    Json? parsed, {
    String at = '12:00',
    String? sourceRef,
    String package = _bank,
  }) => {
    'sourceRef': sourceRef ?? server.random.uuid(),
    'notificationKey': _key,
    'package': package,
    'postedAt': '2026-12-24T$at:00.000Z',
    'parsed': ?parsed,
  };

  Future<void> notify(
    Json? parsed, {
    String at = '12:00',
    String? sourceRef,
    String package = _bank,
    String? by,
  }) => send(
    'recordNotification',
    notification(parsed, at: at, sourceRef: sourceRef, package: package),
    by: by,
  );

  Future<List<List<Object?>>> transactions() => server.rows('''
    SELECT amount, kind, status FROM transactions
    WHERE kind <> 'discrepancy' ORDER BY rev
  ''');

  /// What is left of each unknown transaction.
  Future<List<Object?>> unknown() async => [
    for (final row in await server.rows(
      "SELECT remaining FROM transactions WHERE kind = 'discrepancy' "
      'ORDER BY rev',
    ))
      row.single,
  ];

  Future<List<List<Object?>>> items() =>
      server.rows('SELECT kind, reason, status FROM review_items ORDER BY rev');

  /// The balance, "can spend" and the number of items to review.
  Future<(int, int, int)> numbers() async {
    final view = SyncBatch.fromJson(
      (await server.sync(token, feedFor: '2026-12-24')).json,
    ).feed!;

    return (
      view.current.balances.first.available.minor,
      view.canSpend.untilPayout.minor,
      view.current.reviewCount,
    );
  }

  /// [send] is refused and changes nothing.
  Future<void> refuses(
    String type,
    Json payload,
    String code,
    Object params,
  ) async {
    // Any request moves the last use of the session.
    await server.sync(token);
    final before = await server.dump();
    expect(
      await server.command(token, type, payload),
      isError(422, code, params),
      reason: '$type $payload',
    );
    expect(await server.dump(), before);
  }

  group('a parsed notification', () {
    test('S-1c: from the threshold on it waits in the review', () async {
      await notify(parsed(-20000, balance: 80000));

      expect(await transactions(), [
        [-20000, 'large', 'posted'],
      ]);
      expect(await items(), [
        ['large', null, 'waiting'],
      ]);
      expect(await numbers(), (80000, 80000, 1));

      await notify(parsed(-19999, balance: 60001), at: '13:00');

      expect((await transactions()).last, [-19999, 'everyday', 'posted']);
      expect(await items(), hasLength(1));
      expect(await numbers(), (60001, 60001, 1));
      expect(await unknown(), isEmpty);
    });

    test('S-1c: the same edge for what the balance shows', () async {
      await notify(parsed(-5000, balance: 75001));
      expect(await items(), isEmpty);
      expect(await numbers(), (75001, 75001, 0));

      await notify(parsed(-5000, balance: 50001), at: '13:00');
      expect(await unknown(), [-20000]);
      expect(await items(), [
        ['discrepancy', null, 'waiting'],
      ]);
      expect(await numbers(), (50001, 50001, 1));
    });

    test('is stored with what the phone has found', () async {
      final sourceRef = server.random.uuid();

      await notify(
        parsed(-4500, balance: 95500, merchant: 'Corner shop'),
        sourceRef: sourceRef,
      );

      expect(
        await server.rows('''
          SELECT t.source, t.source_ref::text, t.notification_key, t.merchant,
            t.occurred_at, s.source, s.kind, s.amount, s.moment,
            s.transaction_id = t.id
          FROM transactions t, balance_snapshots s
          WHERE s.source = 'notification'
        '''),
        [
          [
            'notification',
            sourceRef,
            _key,
            'Corner shop',
            DateTime.utc(2026, 12, 24, 12),
            'notification',
            'available',
            95500,
            DateTime.utc(2026, 12, 24, 12),
            true,
          ],
        ],
      );
    });

    // Of 1000 - 50.
    for (final (balance, missing) in [
      (95000, <int>[]),
      (70000, [-25000]),
      (90000, <int>[]),
      (125000, [30000]),
    ]) {
      test('S-1m: has its transaction in the balance of $balance', () async {
        await notify(parsed(-5000, balance: balance));

        expect(await unknown(), missing);
        expect(await numbers(), (balance, balance, missing.length));
      });
    }

    test('a hold is marked, a posted balance does not have it', () async {
      await notify(
        parsed(-5000, balance: 100000, kind: 'posted', isHold: true),
      );

      expect(await transactions(), [
        [-5000, 'everyday', 'hold'],
      ]);
      expect(await unknown(), isEmpty);
      expect(await numbers(), (95000, 95000, 0));
    });

    test('one that comes late is in the newer balance already', () async {
      // 900 is after both purchases, the first comes when there is a connection.
      await notify(parsed(-5000, balance: 90000), at: '13:00');
      expect(await numbers(), (90000, 90000, 0));

      await notify(parsed(-5000, balance: 95000), at: '12:00');

      expect(await numbers(), (90000, 90000, 0));
      expect(await unknown(), isEmpty);
    });

    test('one that comes late explains what was unknown', () async {
      await notify(parsed(-5000, balance: 65000), at: '13:00');
      expect(await unknown(), [-30000]);

      await notify(parsed(-30000, balance: 70000), at: '12:00');

      expect(await unknown(), [0]);
      expect(await items(), [
        ['large', null, 'waiting'],
        ['discrepancy', null, 'resolved'],
      ]);
      expect(await numbers(), (65000, 65000, 1));
    });

    test('a clock that is ahead does not lose it', () async {
      await send('recordNotification', {
        ...notification(parsed(-5000, balance: 95000)),
        'postedAt': '2026-12-26T12:00:00.000Z',
      });

      for (final sql in [
        'SELECT occurred_at FROM transactions',
        'SELECT last_notification_at FROM notification_sources',
      ]) {
        expect(await server.rows(sql), [
          [server.clock.now()],
        ]);
      }

      expect(await numbers(), (95000, 95000, 0));
    });

    test('two with the same key and other times are two', () async {
      await notify(parsed(-4500), at: '12:00');
      await notify(parsed(-4500), at: '12:01');

      expect(await numbers(), (91000, 91000, 0));
    });
  });

  test('without a time zone nothing is recorded', () async {
    await server.rows('UPDATE users SET time_zone = NULL');

    await refuses(
      'recordNotification',
      notification(parsed(-4500)),
      'invalidPayload',
      {'field': 'payload.postedAt'},
    );
  });

  group('sent again', () {
    test('it is recorded once', () async {
      final sourceRef = server.random.uuid();
      final id = server.random.uuid();
      final payload = notification(
        parsed(-20000, balance: 80000),
        sourceRef: sourceRef,
      );
      final first = await server.command(
        token,
        'recordNotification',
        payload,
        id: id,
      );
      expect(first.status, 200);
      final before = await server.dump();

      // After a lost answer it is the same command.
      final second = await server.command(
        token,
        'recordNotification',
        payload,
        id: id,
      );
      expect(second.json, first.json);
      expect(await server.dump(), before);

      // A re-run is another one, also with another result.
      await notify(parsed(-1, balance: 1), sourceRef: sourceRef);
      await notify(null, sourceRef: sourceRef);
      expect(await transactions(), hasLength(1));
      expect(await items(), hasLength(1));
      expect(await numbers(), (80000, 80000, 1));
    });

    test('an unrecognized one is in the queue once', () async {
      final sourceRef = server.random.uuid();

      await notify(null, sourceRef: sourceRef);
      await notify(null, sourceRef: sourceRef);

      expect(await items(), [
        ['unrecognized', 'notParsed', 'waiting'],
      ]);
    });

    test('with a better template it leaves the queue', () async {
      final sourceRef = server.random.uuid();
      await notify(null, sourceRef: sourceRef);

      await notify(parsed(-4500), sourceRef: sourceRef);

      expect(await items(), [
        ['unrecognized', 'notParsed', 'resolved'],
      ]);
      expect(await numbers(), (95500, 95500, 0));
    });

    test('a dismissed one does not come back', () async {
      final sourceRef = server.random.uuid();
      await notify(null, sourceRef: sourceRef);
      await server.rows("UPDATE review_items SET status = 'dismissed'");

      await notify(parsed(-4500), sourceRef: sourceRef);
      await notify(null, sourceRef: sourceRef);

      expect(await transactions(), isEmpty);
      expect(await items(), [
        ['unrecognized', 'notParsed', 'dismissed'],
      ]);
    });

    test('a deleted transaction does not come back', () async {
      final sourceRef = server.random.uuid();
      await notify(parsed(-4500), sourceRef: sourceRef);
      await server.rows('UPDATE transactions SET deleted_at = now()');

      await notify(parsed(-4500), sourceRef: sourceRef);

      expect(await transactions(), hasLength(1));
      expect(await numbers(), (100000, 100000, 0));
    });
  });

  group('an unrecognized notification', () {
    test('S-15d: keeps the time and the device, entered by hand it leaves '
        'the queue', () async {
      final sourceRef = server.random.uuid();
      await notify(null, sourceRef: sourceRef);

      final item = (await server.rows('''
        SELECT id::text, reason, package, device_id::text, device_name,
          source_ref::text, posted_at, transaction_id
        FROM review_items
      ''')).single;
      expect(item.skip(1), [
        'notParsed',
        _bank,
        deviceA,
        'Phone',
        sourceRef,
        DateTime.utc(2026, 12, 24, 12),
        null,
      ]);
      expect(await transactions(), isEmpty);
      expect(await numbers(), (100000, 100000, 1));

      final desktop = await server.token('anna', _password, deviceId: deviceB);
      await send('recordTransaction', {
        'accountId': card,
        'amount': _money(-4500),
        'occurredAt': '2026-12-24T12:00:00Z',
        'intent': 'everyday',
        'replacesReviewItemId': item.first,
      }, by: desktop);

      expect(await items(), [
        ['unrecognized', 'notParsed', 'reviewed'],
      ]);
      expect(await numbers(), (95500, 95500, 0));
    });

    test('S-15d: dismissed on a device without its text it is gone', () async {
      final sourceRef = server.random.uuid();
      await notify(null, sourceRef: sourceRef);
      final [[id]] = await server.rows('SELECT id::text FROM review_items');
      final desktop = await server.token('anna', _password, deviceId: deviceB);

      Future<Reply> dismiss(Object? id) =>
          server.command(desktop, 'dismissUnrecognized', {'reviewItemId': id});
      expect((await dismiss(id)).status, 200);

      expect(await items(), [
        ['unrecognized', 'notParsed', 'dismissed'],
      ]);
      expect(await transactions(), isEmpty);
      expect(await numbers(), (100000, 100000, 0));

      // A second tap, and what is not there.
      expect(await dismiss(id), isError(422, 'alreadyReviewed'));
      expect(await dismiss(server.random.uuid()), isError(422, 'notFound'));

      // The phone sends it again, now it is recognized.
      await notify(parsed(-4500), sourceRef: sourceRef);
      expect(await transactions(), isEmpty);
      expect(await numbers(), (100000, 100000, 0));
    });

    test('only what is unrecognized is dismissed', () async {
      await notify(parsed(-30000));
      final [[id]] = await server.rows('SELECT id::text FROM review_items');

      expect(
        await server.command(token, 'dismissUnrecognized', {
          'reviewItemId': id,
        }),
        isError(422, 'notFound'),
      );
    });

    test('a clock that is ahead does not put it in the future', () async {
      await send('recordNotification', {
        ...notification(null),
        'postedAt': '2026-12-26T12:00:00.000Z',
      });

      expect(await server.rows('SELECT posted_at FROM review_items'), [
        [server.clock.now()],
      ]);
    });

    test('without an account it is not bound, whatever was found', () async {
      await bind(changes: {'accountId': null});
      final refs = [server.random.uuid(), server.random.uuid()];
      await notify(parsed(-4500, balance: 95500), sourceRef: refs.first);
      await notify(null, sourceRef: refs.last);

      expect(await items(), [
        ['unrecognized', 'unbound', 'waiting'],
        ['unrecognized', 'unbound', 'waiting'],
      ]);
      expect(await numbers(), (100000, 100000, 2));

      // Now it has an account: one is recorded, the other is not parsed.
      await bind();
      await notify(parsed(-4500, balance: 95500), sourceRef: refs.first);
      await notify(null, sourceRef: refs.last);

      expect(await items(), [
        ['unrecognized', 'unbound', 'resolved'],
        ['unrecognized', 'notParsed', 'waiting'],
      ]);
      expect(await numbers(), (95500, 95500, 1));
    });

    test('an amount that the account cannot take is not parsed', () async {
      for (final wrong in [
        parsed(0),
        {...parsed(-4500), 'amount': _money(-4500, 'USD')},
        {...parsed(-4500), 'balance': _money(95500, 'USD')},
      ]) {
        await notify(wrong);
      }

      expect(await transactions(), isEmpty);
      expect(await items(), [
        for (var i = 0; i < 3; i++) ['unrecognized', 'notParsed', 'waiting'],
      ]);
    });
  });

  group('a source', () {
    Future<List<List<Object?>>> sources() => server.rows('''
      SELECT u.login, n.device_id::text, n.package, n.account_id::text
      FROM notification_sources n JOIN users u ON u.id = n.user_id
      ORDER BY u.login, n.device_id
    ''');

    test('S-13b: another user binds the same app on the same phone', () async {
      final before = await server.rows('SELECT * FROM notification_sources');
      await server.createUser('boris', _password);
      final boris = await server.token('boris', _password);

      // Not his yet: the one of anna on this phone says nothing.
      await notify(parsed(-4500), by: boris);
      expect(await transactions(), isEmpty);
      expect(await items(), isEmpty);

      final account = await setUpUser(boris);
      final own = await saveTemplate(by: boris);
      await bind(
        by: boris,
        changes: {'accountId': account, 'templateId': own, 'silenceDays': 7},
      );

      expect(await sources(), [
        ['anna', deviceA, _bank, card],
        ['boris', deviceA, _bank, account],
      ]);
      expect(
        await server.rows(
          "SELECT * FROM notification_sources WHERE account_id = '$card'",
        ),
        before,
      );
      final seen = SyncBatch.fromJson((await server.sync(boris)).json).changes
          .where((change) => change.entity == 'notification_sources');
      expect(seen.single.row, containsPair('silence_days', 7));

      // Also what has the same ids is recorded for each of them.
      final sourceRef = server.random.uuid();
      await notify(parsed(-4500), sourceRef: sourceRef);
      await notify(parsed(-1200), sourceRef: sourceRef, by: boris);
      expect(
        await server.rows(
          'SELECT account_id::text, amount FROM transactions '
          'ORDER BY amount',
        ),
        [
          [card, -4500],
          [account, -1200],
        ],
      );

      await send('deleteNotificationSource', {'package': _bank}, by: boris);
      expect(await sources(), [
        ['anna', deviceA, _bank, card],
      ]);
    });

    test('every phone of the user has its own', () async {
      final second = await server.token('anna', _password, deviceId: deviceB);
      await notify(parsed(-4500), by: second);
      expect(await transactions(), isEmpty);

      await bind(by: second);
      expect(await sources(), [
        ['anna', deviceA, _bank, card],
        ['anna', deviceB, _bank, card],
      ]);
    });

    test('one notification on two phones counts once', () async {
      final second = await server.token('anna', _password, deviceId: deviceB);
      await bind(by: second);

      await notify(parsed(-4500, balance: 95500));
      await notify(parsed(-4500, balance: 95500), by: second);

      expect(await transactions(), hasLength(2));
      expect(await numbers(), (95500, 95500, 1));
    });

    test('is changed and not added a second time', () async {
      await notify(null);
      await bind(changes: {'appLabel': 'My bank', 'silenceDays': 5});

      expect(
        await server.rows(
          'SELECT app_label, device_name, silence_days, chosen_at, '
          'last_notification_at FROM notification_sources',
        ),
        [
          [
            'My bank',
            'Phone',
            5,
            DateTime.utc(2026, 12, 24),
            DateTime.utc(2026, 12, 24, 12),
          ],
        ],
      );
    });

    test('S-14b: a hidden warning is back after a notification', () async {
      Future<List<Object?>> state() async => (await server.rows(
        'SELECT warning_hidden, last_notification_at '
        'FROM notification_sources',
      )).single;
      final sourceRef = server.random.uuid();
      await notify(null, at: '12:00', sourceRef: sourceRef);
      await bind(changes: {'warningHidden': true});
      expect(await state(), [true, DateTime.utc(2026, 12, 24, 12)]);

      // The same one is no news.
      await notify(null, at: '12:00', sourceRef: sourceRef);
      await notify(parsed(-4500), at: '12:00', sourceRef: sourceRef);
      await notify(parsed(-4500), at: '12:00', sourceRef: sourceRef);
      expect(await state(), [true, DateTime.utc(2026, 12, 24, 12)]);

      await notify(parsed(-4500), at: '13:00');
      expect(await state(), [false, DateTime.utc(2026, 12, 24, 13)]);

      // An older one that comes late does not move the time back.
      await notify(null, at: '11:00');
      expect(await state(), [false, DateTime.utc(2026, 12, 24, 13)]);
    });

    Future<List<(String, String, int)>> silent([String day = '27']) async => [
      for (final warning in SyncBatch.fromJson(
        (await server.sync(token, feedFor: '2026-12-$day')).json,
      ).feed!.warnings)
        if (warning case Silence(:final deviceId, :final appLabel, :final days))
          (deviceId, appLabel, days),
    ];

    test('S-14: is in the feed when it is silent for too long', () async {
      const minute = Duration(minutes: 1);

      // Chosen three days ago. The feed of the same day is kept.
      server.clock.advance(const Duration(hours: 54));
      expect(await silent(), isEmpty);
      server.clock.advance(minute);
      expect(await silent(), [(deviceA, 'Bank', 3)]);

      // It goes with the first notification.
      await notify(null, at: '12:00');
      expect(await silent(), isEmpty);
      server.clock.advance(const Duration(hours: 12) - minute);
      expect(await silent(), isEmpty);
      server.clock.advance(minute);
      expect(await silent(), [(deviceA, 'Bank', 3)]);

      // The days are counted on, and the user hides it.
      server.clock.advance(const Duration(days: 1) - minute * 2);
      expect(await silent('28'), [(deviceA, 'Bank', 3)]);
      server.clock.advance(minute * 2);
      expect(await silent('28'), [(deviceA, 'Bank', 4)]);
      await bind(changes: {'warningHidden': true});
      expect(await silent('28'), isEmpty);
    });

    test(
      'S-14: the time before its phone signed in again is no silence',
      () async {
        await notify(null);
        await server.logout(token);
        server.clock.advance(const Duration(days: 4));
        token = await server.token('anna', _password);
        expect(await silent('28'), isEmpty);
        server.clock.advance(const Duration(days: 3));
        expect(await silent('31'), isEmpty);
        server.clock.advance(const Duration(minutes: 1));
        expect(await silent('31'), [(deviceA, 'Bank', 3)]);
      },
    );

    test('S-14: an old time of the first notification is no silence', () async {
      server.clock.advance(const Duration(days: 5));
      await send('deleteNotificationSource', {'package': _bank});
      await bind();

      // `Notification.when` can be anything.
      await notify(null);

      expect(await silent('29'), isEmpty);
    });

    test('a removed app records nothing, what it has recorded stays', () async {
      await notify(parsed(-4500));

      await send('deleteNotificationSource', {'package': _bank});
      await notify(parsed(-4500), at: '13:00');
      await notify(null, at: '14:00');

      expect(await transactions(), hasLength(1));
      expect(await items(), isEmpty);
      expect(await numbers(), (95500, 95500, 0));
      await refuses(
        'deleteNotificationSource',
        {'package': _bank},
        'notFound',
        isEmpty,
      );
    });

    test('is not bound after its account is deleted', () async {
      final other = await createAccount('Other');
      await bind(changes: {'accountId': other});

      await send('deleteAccount', {'accountId': other});
      await notify(parsed(-4500));

      expect(await sources(), [
        ['anna', deviceA, _bank, null],
      ]);
      expect(await items(), [
        ['unrecognized', 'unbound', 'waiting'],
      ]);
    });

    test('refers only to what the user has', () async {
      for (final changes in [
        {'accountId': _unknownId},
        {'templateId': _unknownId},
      ]) {
        await refuses(
          'saveNotificationSource',
          source(changes: changes),
          'notFound',
          isEmpty,
        );
      }

      await server.rows("UPDATE accounts SET status = 'archived'");
      await refuses('saveNotificationSource', source(), 'notFound', isEmpty);
    });
  });

  group('a template', () {
    Future<List<List<Object?>>> templates() =>
        server.rows('SELECT id::text, kind, body, version FROM templates');

    test('is saved, changed and seen on every device', () async {
      final changed = _template({'merchant': r'at (?<merchant>\w+)'});

      final result = await send('saveTemplate', {
        'templateId': template,
        'template': changed,
      });

      expect(result, {'templateId': template});
      expect(await templates(), [
        [template, 'notification', changed, 2],
      ]);
      final desktop = await server.token('anna', _password, deviceId: deviceB);
      final row = SyncBatch.fromJson((await server.sync(desktop)).json).changes
          .singleWhere((change) => change.entity == 'templates')
          .row!;
      expect(row, containsPair('body', changed));
    });

    test('one with an error is not saved', () async {
      await refuses(
        'saveTemplate',
        {
          'template': _template({'amount': '('}),
        },
        'templateInvalid',
        {
          'fields': ['amount'],
        },
      );
      await refuses(
        'saveTemplate',
        {'templateId': _unknownId, 'template': _template()},
        'notFound',
        isEmpty,
      );
    });

    test('of statements reads no app, and none becomes another kind', () async {
      final result = await send('saveTemplate', {'template': _ofStatements});
      final other = (result! as Json)['templateId']! as String;
      expect(
        await server.rows("SELECT kind FROM templates WHERE id = '$other'"),
        [
          ['statement'],
        ],
      );

      await refuses(
        'saveNotificationSource',
        source(changes: {'templateId': other}),
        'notFound',
        isEmpty,
      );

      for (final (id, body) in [
        (template, _ofStatements),
        (other, _template()),
      ]) {
        await refuses(
          'saveTemplate',
          {'templateId': id, 'template': body},
          'notFound',
          isEmpty,
        );
      }

      await send('saveTemplate', {
        'templateId': other,
        'template': {..._ofStatements, 'decimal': 'comma'},
      });
      await send('deleteTemplate', {'templateId': other});
    });

    test('its transactions stay after it is deleted', () async {
      await notify(parsed(-4500));

      await send('deleteTemplate', {'templateId': template});

      expect(await templates(), isEmpty);
      expect(await transactions(), hasLength(1));
      expect(await numbers(), (95500, 95500, 0));
      // The app stays chosen, its notifications are not recognized.
      await notify(null, at: '13:00');
      expect(await items(), [
        ['unrecognized', 'notParsed', 'waiting'],
      ]);
      final changes = SyncBatch.fromJson((await server.sync(token)).json)
          .changes;
      expect(
        changes
            .singleWhere((change) => change.entity == 'notification_sources')
            .row,
        containsPair('template_id', null),
      );
      expect(
        changes.singleWhere((change) => change.entity == 'templates').op,
        ChangeOp.delete,
      );
      await refuses(
        'deleteTemplate',
        {'templateId': template},
        'notFound',
        isEmpty,
      );
    });
  });
}
