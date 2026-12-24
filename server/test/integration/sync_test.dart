import 'dart:async';

import 'package:test/test.dart';
import 'package:vektor_server/src/ids.dart';

import '../support/auth_harness.dart';
import '../support/held_timers.dart';

const _password = 'correct horse';
const _maxWait = Duration(seconds: 25);
const _answerTimeout = Duration(seconds: 10);

/// Holds a sync between the check of its session and the changes.
const _holdChanges = 'LOCK TABLE change_log IN ACCESS EXCLUSIVE MODE';

/// What a command of the only user does to the database.
const _changeLanguage = [
  "UPDATE users SET rev = rev + 1, language = 'en'",
  'UPDATE change_log SET rev = (SELECT rev FROM users) '
      "WHERE entity = 'users'",
];

void main() {
  Future<int> revOf(AuthHarness server, String login) async =>
      (await server.rows("SELECT rev FROM users WHERE login = '$login'"))
              .single
              .single!
          as int;

  Future<UserId> idOf(AuthHarness server, String login) async => UserId(
    (await server.rows("SELECT id::text FROM users WHERE login = '$login'"))
            .single
            .single!
        as String,
  );

  List<Map<String, Object?>> changesOf(Reply reply) =>
      (reply.json!['changes']! as List<Object?>).cast();

  Map<String, Object?> rowOf(Map<String, Object?> change) =>
      change['row']! as Map<String, Object?>;

  test('since=0 returns the full replica', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final gone = await server.token('anna', _password, deviceId: deviceB);
    final goneId = await server.sessionId('anna', deviceB);
    await server.logout(gone);
    final sessions = await server.rows(
      'SELECT id::text FROM sessions WHERE ended_at IS NULL ORDER BY rev',
    );
    await server.command(token, 'updateSettings', {
      'language': 'ru',
      'timeZone': 'Europe/Berlin',
      'modules': ['debts'],
    });

    final reply = await server.sync(token);

    expect(reply.status, 200);
    // Without the hashes of the password and the tokens.
    expect(reply.json, {
      'rev': await revOf(server, 'anna'),
      'changes': [
        for (final [id] in sessions)
          {
            'entity': 'sessions',
            'id': id,
            'op': 'upsert',
            'row': {
              'id': id,
              'device_id': deviceA,
              'device_name': 'Phone',
              'created_at': '2026-12-24T00:00:00.000Z',
              'last_seen_at': '2026-12-24T00:00:00.000Z',
            },
          },
        {'entity': 'sessions', 'id': goneId, 'op': 'delete'},
        {
          'entity': 'users',
          'id': (await idOf(server, 'anna')).value,
          'op': 'upsert',
          'row': {
            'login': 'anna',
            'language': 'ru',
            'primary_currency': null,
            'second_currency': null,
            'time_zone': 'Europe/Berlin',
            'threshold_primary': null,
            'threshold_second': null,
            'modules': ['debts'],
            'setup_step': 'language',
          },
        },
      ],
      'hasMore': false,
    });
  });

  test('changes come in pages of 1000', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final start = await revOf(server, 'anna');
    await server.rows('''
      INSERT INTO sessions
        (id, token_hash, user_id, temporary, created_at, last_seen_at)
      SELECT gen_random_uuid(), sha256(n::text::bytea), u.id, false, now(),
        now()
      FROM users u, generate_series(1, 2500) n
    ''');
    await server.rows('''
      INSERT INTO change_log (user_id, rev, entity, entity_id, op)
      SELECT user_id, $start + row_number() OVER (), 'sessions', id, 'upsert'
      FROM sessions WHERE device_id IS NULL
    ''');
    await server.rows('UPDATE users SET rev = rev + 2500');
    final end = start + 2500;

    final sizes = <int>[];
    final ids = <Object?>[];
    var since = start;
    var hasMore = true;

    while (hasMore) {
      final reply = await server.sync(token, since: since);
      sizes.add(changesOf(reply).length);
      ids.addAll(changesOf(reply).map((change) => rowOf(change)['id']));
      since = reply.json!['rev']! as int;
      hasMore = reply.json!['hasMore']! as bool;
    }

    expect(sizes, [1000, 1000, 500]);
    expect(ids.toSet(), hasLength(2500));
    expect(since, end);

    final exact = await server.sync(token, since: end - 1000);
    expect(changesOf(exact), hasLength(1000));
    expect(exact.json!['hasMore'], isFalse);
  });

  test('an entity changed many times comes once, as it is now', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final since = await revOf(server, 'anna');

    for (final language in ['ru', 'en', 'ru']) {
      await server.command(token, 'updateSettings', {'language': language});
    }

    final reply = await server.sync(token, since: since);
    expect(rowOf(changesOf(reply).single)['language'], 'ru');
    expect(reply.json!['rev'], since + 3);
  });

  test('a sync without changes is empty after the wait', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final since = await revOf(server, 'anna');
    final empty = {'rev': since, 'changes': <Object?>[], 'hasMore': false};

    expect((await server.sync(token, since: since)).json, empty);

    // A longer wait than 25 s is cut to it.
    for (final wait in [25, 60]) {
      final timers = HeldTimers(_maxWait);
      final reply = timers.run(
        () => server.sync(token, since: since, wait: wait),
      );
      await timers.waitFor(1);
      timers.fire();

      expect((await reply).json, empty, reason: '$wait');
    }

    expect(server.revs.hasListeners, isFalse);
  });

  test('only a change of the user ends the wait', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    final anna = await server.token('anna', _password);
    final boris = await server.token('boris', _password);
    final since = await revOf(server, 'anna');
    final timers = HeldTimers(_maxWait);
    final reply = timers.run(() => server.sync(anna, since: since, wait: 25));
    await timers.waitFor(1);

    // The client already has this rev.
    server.revs.bump(await idOf(server, 'anna'), since);

    // The rev of boris goes above the one of anna.
    for (var i = 0; i < 5; i++) {
      await server.command(boris, 'updateSettings', {'language': 'en'});
    }
    expect(timers.active, 1);

    await server.command(anna, 'updateSettings', {'language': 'ru'});
    final changes = changesOf(await reply.timeout(_answerTimeout));
    expect(rowOf(changes.single), containsPair('language', 'ru'));
    expect(timers.active, 0);
    expect(server.revs.hasListeners, isFalse);
  });

  test('a commit between wait and the read of rev is not missed', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final anna = await idOf(server, 'anna');
    final since = await revOf(server, 'anna');
    final timers = HeldTimers(_maxWait);
    late Future<Reply> reply;

    // The snapshot of the sync is older than the change. The bump comes while
    // the sync still reads, so only a wait that already listens gets it.
    await server.overtake(
      () async {
        reply = timers.run(() => server.sync(token, since: since, wait: 25));
      },
      _changeLanguage,
      hold: _holdChanges,
      meanwhile: () => server.revs.bump(anna, since + 1),
    );

    final changes = changesOf(await reply.timeout(_answerTimeout));
    expect(rowOf(changes.single), containsPair('language', 'en'));
  });

  test('an answer is one snapshot of the database', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await server.sync(token);

    final during = await server.overtake(
      () => server.sync(token),
      _changeLanguage,
      hold: _holdChanges,
    );

    expect(during.json, before.json);
    expect((await server.sync(token)).json, isNot(before.json));
  });

  test('waiting requests hold no connection to the database', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    // More than there are connections.
    final tokens = [
      for (var i = 0; i < 11; i++) await server.token('anna', _password),
    ];
    final since = await revOf(server, 'anna');
    final timers = HeldTimers(_maxWait);
    final replies = timers.run(
      () => Future.wait([
        for (final token in tokens) server.sync(token, since: since, wait: 25),
      ]),
    );
    await timers.waitFor(tokens.length);

    final command = await server.command(tokens.first, 'updateSettings', {
      'language': 'ru',
    });

    expect(command.status, 200);
    for (final reply in await replies.timeout(_answerTimeout)) {
      expect(changesOf(reply), hasLength(1));
    }
  });

  test('a failed sync leaves no wait behind', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.rows('ALTER TABLE change_log RENAME TO broken');
    final timers = HeldTimers(_maxWait);

    final reply = await timers.run(() => server.sync(token, wait: 25));

    expect(reply.status, 503);
    expect(timers.active, 0);
    expect(server.revs.hasListeners, isFalse);
  });

  test('a server that stops still finishes the open requests', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.revs.close();

    final command = await server.command(token, 'updateSettings', {
      'language': 'ru',
    });
    expect(command.status, 200);

    final rev = command.json!['rev']! as int;
    final reply = await server
        .sync(token, since: rev, wait: 25)
        .timeout(_answerTimeout);
    expect(reply.json, {'rev': rev, 'changes': isEmpty, 'hasMore': false});
  });

  test('a wrong since or wait is invalidPayload', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    for (final (query, field) in [
      ('', 'since'),
      ('?wait=0', 'since'),
      ('?since=-1&wait=0', 'since'),
      ('?since=all&wait=0', 'since'),
      ('?since=0', 'wait'),
      ('?since=0&wait=-1', 'wait'),
      ('?since=0&wait=1.5', 'wait'),
    ]) {
      expect(
        await server.request('GET', '/v1/sync$query', token: token),
        isError(422, 'invalidPayload', {'field': field}),
        reason: query,
      );
    }
  });
}
