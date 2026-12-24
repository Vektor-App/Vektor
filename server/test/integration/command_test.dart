import 'dart:async';

import 'package:test/test.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/change_log.dart';
import 'package:vektor_server/src/store/db.dart';

import '../support/auth_harness.dart';
import '../support/database_proxy.dart';
import '../support/test_database.dart';

const _password = 'correct horse';
const _commandId = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';

void main() {
  /// The entries of the change log of [login], without the ids.
  Future<List<List<Object?>>> changes(AuthHarness server, String login) =>
      server.rows('''
        SELECT c.entity, c.op, c.rev FROM change_log c
        JOIN users u ON u.id = c.user_id
        WHERE u.login = '$login' ORDER BY c.rev
      ''');

  Future<Object?> value(AuthHarness server, String sql) async =>
      (await server.rows(sql)).single.single;

  test('a command answers with its rev and is in the change log', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await value(server, 'SELECT rev FROM users') as int;
    final bumps = <int>[];
    final subscription = server.revs.changes.listen(
      (change) => bumps.add(change.rev),
    );
    addTearDown(subscription.cancel);

    final reply = await server.command(token, 'updateSettings', {
      'language': 'ru',
      'timeZone': 'Europe/Berlin',
      'modules': ['debts', 'scenarios'],
      'setupStep': 'accounts',
    });

    expect(reply.status, 200);
    expect(reply.json, {'rev': before + 1, 'result': null});
    expect(bumps, [before + 1]);
    expect((await changes(server, 'anna')).last, [
      'users',
      'upsert',
      before + 1,
    ]);

    // An absent field does not change.
    await server.command(token, 'updateSettings', {'language': 'en'});
    expect(
      await server.rows(
        'SELECT language, time_zone, modules, setup_step, rev FROM users',
      ),
      [
        [
          'en',
          'Europe/Berlin',
          ['debts', 'scenarios'],
          'accounts',
          before + 2,
        ],
      ],
    );

    // Compacted: one entry per entity, with its last rev.
    final users = (await changes(
      server,
      'anna',
    )).where((change) => change.first == 'users');
    expect(users, [
      ['users', 'upsert', before + 2],
    ]);
  });

  test('a new rev is reported after the commit', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    // The commit waits for a lock that the test holds.
    await server.rows('''
      CREATE FUNCTION wait() RETURNS trigger LANGUAGE plpgsql AS
        'BEGIN PERFORM pg_advisory_xact_lock(1, 1); RETURN NULL; END'
    ''');
    await server.rows('''
      CREATE CONSTRAINT TRIGGER wait AFTER INSERT OR UPDATE ON change_log
        DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION wait()
    ''');
    final listener = Db(testDatabaseUrl());
    addTearDown(listener.close);

    for (final send in [
      () => server.command(token, 'updateSettings', {'language': 'ru'}),
      () => server.login('anna', _password),
    ]) {
      final reported = <int>[];
      final seen = server.revs.changes.first.then((change) async {
        reported.add(change.rev);
        final rows = await listener.transaction(
          (tx) => tx.execute('SELECT rev FROM users'),
        );

        return (reported: change.rev, stored: rows.single.single);
      });

      final reply = await server.overtake(
        send,
        [],
        hold: 'SELECT pg_advisory_xact_lock(1, 1)',
        meanwhile: () => expect(reported, isEmpty),
      );

      expect(reply.status, 200);
      final result = await seen;
      expect(result.stored, result.reported);
    }
  });

  test('a change does not touch the row of another user', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    await server.token('boris', _password, deviceId: deviceB);
    final id = await server.sessionId('boris', deviceB);
    final anna = await value(
      server,
      "SELECT id::text FROM users WHERE login = 'anna'",
    );
    Future<Object?> rev() =>
        value(server, "SELECT rev FROM sessions WHERE id = '$id'");
    final before = await rev();

    // Raises the rev of anna above the one of the session.
    for (var i = 0; i < 3; i++) {
      await server.db.transaction(
        (tx) => ChangeLog.record(
          tx,
          [UserId(anna! as String)],
          Entity.sessions,
          id,
          ChangeOp.upsert,
        ),
      );
    }

    expect(await rev(), before);
  });

  test('the time zone is an IANA name', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    Future<Reply> send(String name) =>
        server.command(token, 'updateSettings', {'timeZone': name});

    for (final name in [
      'UTC',
      'Etc/UTC',
      'Europe/Berlin',
      'America/Argentina/Buenos_Aires',
    ]) {
      expect((await send(name)).status, 200, reason: name);
    }

    // PostgreSQL itself lists the first four.
    for (final name in [
      'localtime',
      'posixrules',
      'Factory',
      'GMT',
      'europe/berlin',
      'posix/Europe/Berlin',
      'Europe/Nowhere',
      'UTC+3',
    ]) {
      expect(
        await send(name),
        isError(422, 'invalidPayload', {'field': 'payload.timeZone'}),
        reason: name,
      );
    }
  });

  test('a repeated command returns the first answer', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    final anna = await server.token('anna', _password);
    final boris = await server.token('boris', _password);

    Future<Reply> send(String token, String language) => server.command(
      token,
      'updateSettings',
      {'language': language},
      id: _commandId,
    );

    final first = await send(anna, 'ru');
    expect(first.status, 200);
    await server.command(anna, 'updateSettings', {'language': 'en'});
    final before = await server.dump();
    final bumps = <Object>[];
    final subscription = server.revs.changes.listen(bumps.add);
    addTearDown(subscription.cancel);

    final again = await send(anna, 'ru');
    expect(again.status, 200);
    expect(again.json, first.json);
    expect(await server.dump(), before);
    expect(bumps, isEmpty);

    // The id is known only for its user.
    expect((await send(boris, 'ru')).status, 200);
    expect(
      await value(server, "SELECT language FROM users WHERE login = 'boris'"),
      'ru',
    );
  });

  test('two equal commands at once are applied once', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await value(server, 'SELECT rev FROM users') as int;

    final replies = await server.overtake(
      () => Future.wait([
        for (var i = 0; i < 2; i++)
          server.command(token, 'updateSettings', {
            'language': 'ru',
          }, id: _commandId),
      ]),
      [],
      requests: 2,
    );

    for (final reply in replies) {
      expect(reply.status, 200);
      expect(reply.json, {'rev': before + 1, 'result': null});
    }
    expect(await value(server, 'SELECT rev FROM users'), before + 1);
    expect(await value(server, 'SELECT count(*) FROM applied_commands'), 1);
  });

  test('commands of one user at once get different revs', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await value(server, 'SELECT rev FROM users') as int;

    final replies = await Future.wait([
      for (var i = 0; i < 5; i++)
        server.command(token, 'updateSettings', {'language': 'ru'}),
    ]);

    expect([
      for (final reply in replies) reply.json!['rev'],
    ], unorderedEquals([for (var i = 1; i <= 5; i++) before + i]));
  });

  test('S-28f: database error during a command', () async {
    final proxy = await DatabaseProxy.start(
      testDatabaseUrl(),
      ProxyMode.forward,
    );
    final server = await AuthHarness.start(databaseUrl: proxy.url);
    // Runs before the pool is closed.
    addTearDown(proxy.close);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    Future<Reply> send() => server.command(token, 'updateSettings', {
      'language': 'ru',
    }, id: _commandId);

    // The last statement of the transaction fails.
    await server.rows(
      'ALTER TABLE applied_commands ADD CONSTRAINT broken CHECK (false)',
    );
    final before = await server.dump();
    expect((await send()).status, 503);
    expect(await server.dump(), before);
    expect('${server.log}', contains('POST /v1/commands: DbException 23514'));
    await server.rows('ALTER TABLE applied_commands DROP CONSTRAINT broken');

    // The database goes away.
    proxy.mode = ProxyMode.drop;
    expect((await send()).status, 503);
    proxy.mode = ProxyMode.forward;

    final reply = await send();
    expect(reply.status, 200);

    // The answer is lost, the client sends the command again.
    final again = await send();
    expect(again.json, reply.json);
    expect(await value(server, 'SELECT rev FROM users'), reply.json!['rev']);
    expect(await value(server, 'SELECT count(*) FROM applied_commands'), 1);
  });

  test('a connection lost inside a command is 503', () async {
    final proxy = await DatabaseProxy.start(
      testDatabaseUrl(),
      ProxyMode.forward,
    );
    final server = await AuthHarness.start(databaseUrl: proxy.url);
    addTearDown(proxy.close);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    // Not through the proxy, so it keeps its connection.
    final direct = Db(testDatabaseUrl());
    addTearDown(direct.close);

    final reply = await server.overtake(
      () => server.command(token, 'updateSettings', {'language': 'ru'}),
      [],
      blocker: direct,
      meanwhile: () => proxy.mode = ProxyMode.drop,
    );

    expect(reply.status, 503);
    proxy.mode = ProxyMode.forward;
    expect(await value(server, 'SELECT language FROM users'), isNull);
  });

  test('a database that is down is 503', () async {
    final proxy = await DatabaseProxy.start(
      testDatabaseUrl(),
      ProxyMode.forward,
    );
    final server = await AuthHarness.start(databaseUrl: proxy.url);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    // The first request finds its connection lost, the second is refused one.
    await proxy.close();
    for (var i = 0; i < 2; i++) {
      final reply = await server.command(token, 'updateSettings', {});
      expect(reply.status, 503);
    }

    expect('${server.log}', contains('POST /v1/commands: SocketException'));
  });

  test('all connections busy for longer than 2 s is 503', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final release = Completer<void>();
    final started = <Future<void>>[];
    final transactions = <Future<void>>[];

    for (var i = 0; i < 10; i++) {
      final isStarted = Completer<void>();
      started.add(isStarted.future);
      transactions.add(
        server.db.transaction((tx) async {
          await tx.execute('SELECT 1');
          isStarted.complete();
          await release.future;
        }),
      );
    }
    await Future.wait(started);

    Future<Reply> send() => server.command(token, 'updateSettings', {
      'language': 'ru',
    }, id: _commandId);

    final busy = await send();
    final login = await server.login('anna', _password);
    release.complete();
    await Future.wait(transactions);

    expect(busy.status, 503);
    expect(login.status, 503);
    expect('${server.log}', contains('POST /v1/commands: TimeoutException'));
    expect((await send()).status, 200);
  });

  test('a refused command leaves nothing', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await server.dump();
    const money = {'minor': 1, 'currency': 'EUR'};

    for (final (type, payload, field)
        in <(String, Map<String, Object?>, String)>[
          ('dropEverything', {}, 'type'),
          ('updateSettings', {'login': 'boris'}, 'payload.login'),
          (
            'updateSettings',
            {'language': 'ru', 'timeZone': 'Europe/Nowhere'},
            'payload.timeZone',
          ),
          (
            'updateSettings',
            {
              'language': 'ru',
              'thresholds': {'primary': money},
            },
            'payload.thresholds.primary',
          ),
          (
            'createAccount',
            {
              'name': 'Card',
              'type': 'everyday',
              'currencyRole': 'primary',
              'balance': money,
            },
            'payload.balance',
          ),
        ]) {
      expect(
        await server.command(token, type, payload),
        isError(422, 'invalidPayload', {'field': field}),
      );
    }

    expect(
      await server.request('POST', '/v1/commands', token: token, body: '{'),
      isError(422, 'invalidPayload', {'field': ''}),
    );
    expect(await server.dump(), before);
  });

  test('sessions are in the change log', () async {
    final server = await AuthHarness.start();
    final temporary = await server.auth.createUser('anna');
    // The settings come with the first sync.
    expect(await changes(server, 'anna'), [
      ['users', 'upsert', 1],
    ]);
    final bumps = <int>[];
    final subscription = server.revs.changes.listen(
      (change) => bumps.add(change.rev),
    );
    addTearDown(subscription.cancel);

    final a = await server.token('anna', temporary);
    final b = await server.token('anna', temporary, deviceId: deviceB);
    expect(await changes(server, 'anna'), [
      ['users', 'upsert', 1],
      ['sessions', 'upsert', 2],
      ['sessions', 'upsert', 3],
    ]);

    // Ends the session of b.
    await server.changePassword(a, temporary, _password);
    await server.logout(b);
    expect(await changes(server, 'anna'), [
      ['users', 'upsert', 1],
      ['sessions', 'upsert', 2],
      ['sessions', 'delete', 4],
    ]);

    await server.logout(a);
    await server.token('anna', _password);
    await server.auth.resetPassword('anna');
    expect(await changes(server, 'anna'), [
      ['users', 'upsert', 1],
      ['sessions', 'delete', 4],
      ['sessions', 'delete', 5],
      ['sessions', 'delete', 7],
    ]);
    expect(await value(server, 'SELECT rev FROM users'), 7);
    expect(bumps, [2, 3, 4, 5, 6, 7]);
    expect(await server.rows('SELECT rev FROM sessions ORDER BY rev'), [
      [4],
      [5],
      [7],
    ]);
  });

  test('a terminated session is in the change log', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.token('anna', _password, deviceId: deviceB);
    final bumps = <int>[];
    final subscription = server.revs.changes.listen(
      (change) => bumps.add(change.rev),
    );
    addTearDown(subscription.cancel);

    final reply = await server.command(token, 'terminateSession', {
      'sessionId': await server.sessionId('anna', deviceB),
    });

    final rev = reply.json!['rev'];
    expect(bumps, [rev]);
    expect((await changes(server, 'anna')).last, ['sessions', 'delete', rev]);
  });

  test('last_seen_at moves every 10 min without a rev', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    Future<Object?> lastSeen() => value(
      server,
      "SELECT last_seen_at FROM sessions WHERE token_hash = "
      "sha256('$token')",
    );
    final start = server.clock.now();
    final before = await value(server, 'SELECT rev FROM users');

    server.clock.advance(const Duration(minutes: 9, seconds: 59));
    await server.request('GET', '/v1/unknown', token: token);
    expect(await lastSeen(), start);

    server.clock.advance(const Duration(seconds: 1));
    await server.request('GET', '/v1/unknown', token: token);
    expect(await lastSeen(), start.add(const Duration(minutes: 10)));
    expect(await value(server, 'SELECT rev FROM users'), before);
  });

  test('last_seen_at on another day of the user is one change', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password, deviceId: deviceB);
    await server.command(token, 'updateSettings', {
      'timeZone': 'Europe/Berlin',
    });
    final id = await server.sessionId('anna', deviceB);
    Future<Object?> rev() => value(server, 'SELECT rev FROM users');
    final before = (await rev())! as int;
    Future<void> use() async {
      for (var i = 0; i < 2; i++) {
        await server.request('GET', '/v1/unknown', token: token);
      }
    }

    // In UTC it is another day only an hour later.
    server.clock.advance(const Duration(hours: 22, minutes: 59));
    await use();
    expect(await rev(), before);
    server.clock.advance(const Duration(minutes: 10));
    await use();
    expect(await rev(), before + 1);
    server.clock.advance(const Duration(hours: 1));
    await use();
    expect(await rev(), before + 1);

    final changes = (await server.sync(token, since: before)).json!['changes'];
    expect(changes, [
      containsPair('row', containsPair('last_seen_at', anything)),
    ]);
    expect(((changes! as List).single as Map)['id'], id);
  });

  test('two requests at once on a new day are one change', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final rev = (await value(server, 'SELECT rev FROM users'))! as int;
    server.clock.advance(const Duration(days: 1));

    await server.overtake(
      () => Future.wait([
        for (var i = 0; i < 2; i++)
          server.request('GET', '/v1/unknown', token: token),
      ]),
      const [],
      requests: 2,
    );

    expect(await value(server, 'SELECT rev FROM users'), rev + 1);
  });

  test('a new day does not bring back a session that has ended', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final rev = await value(server, 'SELECT rev FROM users');
    server.clock.advance(const Duration(days: 1));

    await server.overtake(
      () => server.request('GET', '/v1/unknown', token: token),
      ["UPDATE sessions SET ended_at = now(), end_reason = 'logout'"],
    );

    expect(await value(server, 'SELECT rev FROM users'), rev);
  });
}
