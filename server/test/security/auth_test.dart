import 'dart:convert';

import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

void main() {
  test('S-29e: test_no_signup_or_admin_routes', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final before = await server.dump();

    for (final path in [
      '/v1/auth/signup',
      '/v1/auth/register',
      '/v1/auth/reset',
      '/v1/auth/users',
      '/v1/users',
      '/v1/admin',
      '/v1/admin/users',
      '/v1/admin/reset-password',
      '/admin',
      '/signup',
      '/users',
    ]) {
      for (final method in ['GET', 'POST', 'PUT', 'DELETE']) {
        for (final sender in [null, token]) {
          final reply = await server.request(
            method,
            path,
            token: sender,
            body: {'login': 'boris', 'password': _password},
          );
          expect(reply.status, 404, reason: '$method $path');
        }
      }
    }

    expect(await server.dump(), before);
  });

  test('every session route refuses a request without a session', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);

    for (final (method, path) in [
      ('POST', '/v1/auth/password'),
      ('POST', '/v1/auth/logout'),
      ('POST', '/v1/commands'),
      ('GET', '/v1/sync?since=0&wait=0'),
      ('GET', '/v1/export'),
      ('DELETE', '/v1/me'),
    ]) {
      for (final token in [null, '', 'unknown']) {
        expect(
          await server.request(
            method,
            path,
            token: token,
            body: {
              'current': _password,
              'next': 'another horse',
              'password': _password,
            },
          ),
          isError(401, 'sessionTerminated'),
          reason: '$path $token',
        );
      }
    }

    expect((await server.login('anna', _password)).status, 200);
  });

  test('an ended session answers by its reason', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    // No route: only the check of the token can refuse it.
    Future<Reply> send() => server.request('GET', '/v1/unknown', token: token);
    expect((await send()).status, 404);

    for (final (reason, code) in [
      ('idle', 'sessionExpired'),
      ('logout', 'sessionTerminated'),
      ('terminated', 'sessionTerminated'),
      ('password_changed', 'sessionTerminated'),
      ('reset', 'sessionTerminated'),
      ('user_deleted', 'sessionTerminated'),
      ('temp_expired', 'sessionTerminated'),
    ]) {
      await server.rows(
        "UPDATE sessions SET ended_at = '2026-12-24', end_reason = '$reason'",
      );
      expect(await send(), isError(401, code), reason: reason);
    }

    // The tombstone of a deleted user.
    await server.rows(
      'UPDATE sessions SET user_id = NULL, device_id = NULL, '
      "device_name = NULL, end_reason = 'user_deleted'",
    );
    expect(await send(), isError(401, 'sessionTerminated'));
  });

  test('test_session_end_reasons', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final keeper = await server.token('anna', _password);
    Future<Reply> send(String token) =>
        server.request('GET', '/v1/unknown', token: token);

    final loggedOut = await server.token('anna', _password);
    await server.logout(loggedOut);

    final terminated = await server.token('anna', _password, deviceId: deviceB);
    final reply = await server.command(keeper, 'terminateSession', {
      'sessionId': await server.sessionId('anna', deviceB),
    });
    expect(reply.status, 200);

    final reasons = await server.rows(
      'SELECT end_reason FROM sessions WHERE ended_at IS NOT NULL '
      'ORDER BY end_reason',
    );
    expect(reasons, [
      ['logout'],
      ['terminated'],
    ]);
    final logged = await server.rows(
      'SELECT login, user_id IS NOT NULL, session_id IS NOT NULL, '
      "device_id::text FROM auth_events WHERE end_reason = 'terminated'",
    );
    expect(logged, [
      ['anna', true, true, deviceB],
    ]);

    // Keeps the reason for 180 days; without a reason the answer is the same.
    Future<Object?> count(String reason) async => (await server.rows(
      "SELECT count(*) FROM sessions WHERE end_reason = '$reason'",
    )).single.single;

    server.clock.advance(const Duration(days: 179, hours: 23));
    expect(await send(keeper), isError(401, 'sessionExpired'));
    await server.auth.purge();
    expect([await count('logout'), await count('terminated')], [1, 1]);

    server.clock.advance(const Duration(hours: 1));
    await server.auth.purge();
    expect([await count('logout'), await count('terminated')], [0, 0]);

    for (final token in [loggedOut, terminated]) {
      expect(await send(token), isError(401, 'sessionTerminated'));
    }

    // An idle session is never purged.
    server.clock.advance(const Duration(days: 400));
    await server.auth.purge();
    expect(await send(keeper), isError(401, 'sessionExpired'));
  });

  test('test_raw_token_never_stored', () async {
    final server = await AuthHarness.start();
    final temporary = await server.auth.createUser('anna');
    final tokens = [await server.token('anna', temporary)];
    await server.changePassword(tokens.single, temporary, _password);
    tokens.add(await server.token('anna', _password, deviceId: deviceB));

    final dump = await server.dump();

    for (final token in tokens) {
      final bytes = base64Url.decode(base64Url.normalize(token));
      expect(bytes, hasLength(32));

      for (final form in [token, _hex(bytes), _hex(utf8.encode(token))]) {
        expect(dump, isNot(contains(form)));
      }

      // PostgreSQL computes the hash itself.
      final stored = await server.rows(
        "SELECT count(*) FROM sessions WHERE token_hash = sha256('$token')",
      );
      expect(stored.single.single, 1);
    }
  });

  test('test_hash_semaphore_returns_login_busy', () async {
    final server = await AuthHarness.start(slotWait: Duration.zero);

    for (var round = 0; round < 2; round++) {
      final replies = await Future.wait([
        for (var i = 0; i < 3; i++) server.login('anna', _password),
      ]);
      expect(
        replies,
        unorderedEquals([
          isError(401, 'wrongCredentials'),
          isError(401, 'wrongCredentials'),
          isError(429, 'loginBusy'),
        ]),
      );
    }

    final events = await server.rows(
      'SELECT kind, count(*) FROM auth_events GROUP BY kind ORDER BY kind',
    );
    expect(events, [
      ['login_failed', 4],
    ]);
  });

  test('a password that is too long is wrong and takes no hash slot', () async {
    final server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    final long = 'a' * 1001;

    for (final login in ['anna', 'boris']) {
      expect(
        await Future.wait([
          for (var i = 0; i < 3; i++) server.login(login, long),
        ]),
        everyElement(isError(401, 'wrongCredentials', isEmpty)),
      );
    }

    // Starts the count of wrong passwords again.
    await server.token('anna', _password);
    expect(
      await Future.wait([
        for (var i = 0; i < 3; i++)
          server.changePassword(token, long, 'another horse'),
      ]),
      everyElement(isError(422, 'wrongPassword')),
    );

    final failed = await server.rows(
      "SELECT count(*) FROM auth_events WHERE kind = 'login_failed'",
    );
    expect(failed.single.single, 6);
  });

  test('a sign-in to a locked login takes no hash slot', () async {
    final server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);
    await server.failLogin('anna', 5);

    expect(
      await Future.wait([
        for (var i = 0; i < 3; i++) server.login('anna', _password),
      ]),
      everyElement(isError(429, 'loginLocked')),
    );
  });

  test('a password change of a locked login takes no hash slot', () async {
    final server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.failLogin('anna', 5);

    expect(
      await Future.wait([
        for (var i = 0; i < 3; i++)
          server.changePassword(token, _password, 'another horse'),
      ]),
      everyElement(isError(429, 'loginLocked')),
    );
  });

  test('test_unknown_login_same_response', () async {
    final server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);
    final answers = <String, List<Reply>>{};

    for (final login in ['anna', 'nobody']) {
      // A hash takes a slot for both, so both answers take as long.
      final parallel = await Future.wait([
        for (var i = 0; i < 3; i++) server.login(login, 'wrong horse'),
      ]);
      expect(
        parallel,
        unorderedEquals([
          isError(401, 'wrongCredentials', isEmpty),
          isError(401, 'wrongCredentials', isEmpty),
          isError(429, 'loginBusy', isEmpty),
        ]),
      );
      answers[login] = [
        for (var i = 0; i < 5; i++) await server.login(login, 'wrong horse'),
      ];
    }

    expect(
      [for (final reply in answers['nobody']!) reply.status],
      [401, 401, 401, 429, 429],
    );

    for (var i = 0; i < 5; i++) {
      final (:status, :json) = answers['anna']![i];
      expect(answers['nobody']![i].status, status);
      expect(answers['nobody']![i].json, json);
    }
  });

  test('test_session_end_reasons: password, time and unknown token', () async {
    const day = Duration(days: 1);

    Future<String> replaced(AuthHarness server) async {
      await server.createUser('anna', _password);

      return server.token('anna', _password);
    }

    for (final (name, code, end)
        in <(String, String, Future<String> Function(AuthHarness server))>[
          (
            'password changed',
            'sessionTerminated',
            (server) async {
              final token = await replaced(server);
              final other = await server.token('anna', _password);
              await server.changePassword(other, _password, 'another horse');

              return token;
            },
          ),
          (
            'reset',
            'sessionTerminated',
            (server) async {
              final token = await replaced(server);
              await server.auth.resetPassword('anna');

              return token;
            },
          ),
          (
            'temporary password expired',
            'sessionTerminated',
            (server) async {
              final temporary = await server.auth.createUser('anna');
              final token = await server.token('anna', temporary);
              // Also longer than an idle session lives.
              server.clock.advance(day * 90);

              return token;
            },
          ),
          (
            'user deleted',
            'sessionTerminated',
            (server) async {
              final token = await replaced(server);
              final other = await server.token('anna', _password);
              await server.deleteMe(other, _password);

              return token;
            },
          ),
          (
            'user deleted while the session was idle',
            'sessionTerminated',
            (server) async {
              final token = await replaced(server);
              server.clock.advance(day * 90);
              await server.request('GET', '/v1/unknown', token: token);
              final other = await server.token('anna', _password);
              await server.deleteMe(other, _password);

              return token;
            },
          ),
          ('unknown token', 'sessionTerminated', (_) async => 'unknown'),
          (
            'idle',
            'sessionExpired',
            (server) async {
              final token = await replaced(server);
              server.clock.advance(day * 90);

              return token;
            },
          ),
          (
            'idle, back after 400 days',
            'sessionExpired',
            (server) async {
              final token = await replaced(server);
              server.clock.advance(day * 400);

              return token;
            },
          ),
          (
            'idle, back again 400 days after its end',
            'sessionExpired',
            (server) async {
              final token = await replaced(server);
              server.clock.advance(day * 90);
              await server.request('GET', '/v1/unknown', token: token);
              server.clock.advance(day * 400);
              await server.auth.purge();

              return token;
            },
          ),
        ]) {
      final server = await AuthHarness.start();
      final token = await end(server);
      expect(
        await server.request('GET', '/v1/unknown', token: token),
        isError(401, code),
        reason: name,
      );
    }
  });

  test('test_auth_events_purged_after_90_days', () async {
    final server = await AuthHarness.start();
    await server.login('anna', _password);
    server.clock.advance(const Duration(seconds: 1));
    await server.login('anna', _password);
    server.clock.advance(const Duration(days: 90));

    await server.auth.purge();

    expect(await server.rows('SELECT at FROM auth_events'), [
      [DateTime.utc(2026, 12, 24, 0, 0, 1)],
    ]);
  });

  test('a request waits for a free hash slot', () async {
    final server = await AuthHarness.start();

    final replies = await Future.wait([
      for (var i = 0; i < 4; i++) server.login('anna', _password),
    ]);

    expect(replies, everyElement(isError(401, 'wrongCredentials')));
  });

  test('test_auth_log_has_no_secrets', () async {
    final server = await AuthHarness.start();
    final temporary = await server.auth.createUser('anna');
    await server.login('anna', 'wrong horse');
    // No such user: what was typed may be a password.
    await server.failLogin('typed secret', 5);
    await server.login('typed secret', 'wrong horse');
    final a = await server.token('anna', temporary);
    await server.changePassword(a, 'wrong horse', _password);
    await server.changePassword(a, temporary, 'short pwd');
    await server.changePassword(a, temporary, _password);
    final b = await server.token('anna', _password, deviceId: deviceB);
    await server.changePassword(a, _password, 'another horse');
    await server.logout(a);
    final c = await server.token('anna', 'another horse');
    final reset = await server.auth.resetPassword('anna');

    final events = await server.rows('''
      SELECT kind, login, user_id IS NOT NULL, session_id IS NOT NULL,
        end_reason, device_id::text
      FROM auth_events ORDER BY id
    ''');
    expect(events, [
      ['user_created', 'anna', true, false, null, null],
      ['login_failed', 'anna', true, false, null, deviceA],
      for (var i = 0; i < 5; i++)
        ['login_failed', null, false, false, null, deviceA],
      ['login_locked', null, false, false, null, deviceA],
      ['login_ok', 'anna', true, true, null, deviceA],
      ['password_failed', 'anna', true, true, null, null],
      ['password_changed', 'anna', true, true, null, null],
      ['login_ok', 'anna', true, true, null, deviceB],
      ['password_changed', 'anna', true, true, null, null],
      ['session_ended', 'anna', true, true, 'password_changed', deviceB],
      ['session_ended', 'anna', true, true, 'logout', deviceA],
      ['login_ok', 'anna', true, true, null, deviceA],
      ['password_reset', 'anna', true, false, null, null],
      ['session_ended', 'anna', true, true, 'reset', deviceA],
    ]);

    final written = '${await server.dump()}\n${server.log}';

    for (final secret in [
      temporary,
      reset,
      _password,
      'typed secret',
      'wrong horse',
      'another horse',
      'short pwd',
      a,
      b,
      c,
    ]) {
      expect(written, isNot(contains(secret)));
      // As bytes.
      expect(written, isNot(contains(_hex(utf8.encode(secret)))));
    }
  });

  for (final (name, random) in <(String, RandomSource)>[
    ('SecureRandomSource', SecureRandomSource()),
    ('SeededRandomSource', SeededRandomSource(1)),
  ]) {
    test('$name gives temporary passwords and tokens', () async {
      final server = await AuthHarness.start(random: random);
      final password = await server.auth.createUser('anna');
      final reset = await server.auth.resetPassword('anna');
      final tokens = [
        await server.token('anna', reset),
        await server.token('anna', reset),
      ];

      expect({password, reset}, hasLength(2));
      expect([
        password,
        reset,
      ], everyElement(matches(RegExp(r'^[2-9A-HJ-NP-Za-km-z]{16}$'))));
      expect(tokens.toSet(), hasLength(2));
      expect(tokens, everyElement(matches(RegExp(r'^[\w-]{43}$'))));
    });
  }
}

String _hex(List<int> bytes) =>
    [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
