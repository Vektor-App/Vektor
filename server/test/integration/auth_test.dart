import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_context.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';
const _locked = {'until': '2026-12-24T00:15:00.000Z'};

void main() {
  late AuthHarness server;

  setUp(() async => server = await AuthHarness.start());

  test('S-29c: sign-in on a server without users', () async {
    expect(
      await server.login('anna', _password),
      isError(401, 'wrongCredentials', isEmpty),
    );

    // The same answer as for a wrong password of a user that exists.
    await server.auth.createUser('anna');
    expect(
      await server.login('anna', _password),
      isError(401, 'wrongCredentials', isEmpty),
    );
  });

  test('S-2e: new password too weak', () async {
    const login = 'anna-maria-k';
    final temporary = await server.auth.createUser(login);
    final reply = await server.login(login, temporary);
    expect(reply.json!['mustChangePassword'], true);
    final token = reply.json!['token']! as String;

    for (final (next, reason) in [
      ('123456789', 'tooShort'),
      // 9 characters in 18 UTF-16 units.
      ('😀' * 9, 'tooShort'),
      (login, 'sameAsLogin'),
      (temporary, 'sameAsTemporary'),
      ('a' * 1001, 'tooLong'),
    ]) {
      expect(
        await server.changePassword(token, temporary, next),
        isError(422, 'weakPassword', {'reason': reason}),
      );
      expect(
        await server.request('GET', '/v1/sync', token: token),
        isError(403, 'passwordChangeRequired'),
      );
      expect(
        await server.request('POST', '/v1/commands', token: token),
        isError(403, 'passwordChangeRequired'),
      );
    }

    final changed = await server.changePassword(token, temporary, '1234567890');
    expect(changed.status, 204);

    // The same session goes on, and the gate is open.
    final after = await server.request('GET', '/v1/unknown', token: token);
    expect(after.status, 404);

    expect(
      await server.login(login, temporary),
      isError(401, 'wrongCredentials'),
    );
    final again = await server.login(login, '1234567890');
    expect(again.status, 200);
    expect(again.json!['mustChangePassword'], false);
  });

  test('S-2g: session terminated in the device list or idle 90 days', () async {
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    final a = await server.token('anna', _password);
    final b = await server.token('anna', _password, deviceId: deviceB);
    final boris = await server.token('boris', _password, deviceId: deviceB);
    final idOfB = await server.sessionId('anna', deviceB);
    final idOfBoris = await server.sessionId('boris', deviceB);

    Future<Reply> terminate(String id) =>
        server.command(a, 'terminateSession', {'sessionId': id});
    Future<Reply> send(String token) =>
        server.request('GET', '/v1/unknown', token: token);

    expect((await terminate(idOfB)).status, 200);
    expect(await send(b), isError(401, 'sessionTerminated'));
    expect((await send(a)).status, 404);
    final signedIn = await server.login('anna', _password, deviceId: deviceB);
    expect(signedIn.status, 200);

    // The session of another user, an ended one and an unknown one.
    final before = await server.dump();
    for (final id in [idOfBoris, idOfB, deviceA]) {
      expect(await terminate(id), isError(422, 'notFound'));
    }
    expect(await server.dump(), before);
    expect((await send(boris)).status, 404);

    // A request on the 90th day keeps the session.
    server.clock.advance(const Duration(days: 89, hours: 23));
    expect((await send(a)).status, 404);
    server.clock.advance(const Duration(hours: 1));
    expect((await send(a)).status, 404);
    expect(await send(boris), isError(401, 'sessionExpired'));
    expect(await send(boris), isError(401, 'sessionExpired'));
    expect((await server.login('boris', _password)).status, 200);
  });

  for (final (name, reason, end) in [
    (
      'a password reset',
      'reset',
      (AuthHarness server, String _, String _) =>
          server.auth.resetPassword('anna'),
    ),
    (
      'a password change',
      'password_changed',
      (AuthHarness server, String token, String _) async => expect(
        (await server.changePassword(token, _password, 'another horse')).status,
        204,
      ),
    ),
    (
      'the device list',
      'terminated',
      (AuthHarness server, String token, String other) async => expect(
        (await server.command(token, 'terminateSession', {
          'sessionId': other,
        })).status,
        200,
      ),
    ),
  ]) {
    test('AC-150: $name keeps the data of a device idle for 90 days', () async {
      for (final (idle, endReason, code) in [
        (const Duration(days: 90), 'idle', 'sessionExpired'),
        (const Duration(days: 89, hours: 23), reason, 'sessionTerminated'),
      ]) {
        final server = await AuthHarness.start();
        await server.createUser('anna', _password);
        final other = await server.token('anna', _password, deviceId: deviceB);
        final otherId = await server.sessionId('anna', deviceB);
        server.clock.advance(idle);
        final token = await server.token('anna', _password);

        await end(server, token, otherId);

        expect(
          await server.request('GET', '/v1/unknown', token: other),
          isError(401, code),
        );
        final logged = await server.rows(
          'SELECT end_reason, device_id::text FROM auth_events '
          "WHERE session_id = '$otherId' AND kind = 'session_ended'",
        );
        expect(logged, [
          [endReason, deviceB],
        ]);
      }
    });
  }

  test(
    'a session used by another request at the last moment goes on',
    () async {
      await server.createUser('anna', _password);
      final token = await server.token('anna', _password);
      server.clock.advance(const Duration(days: 90));

      final reply = await server.overtake(
        () => server.request('GET', '/v1/unknown', token: token),
        ["UPDATE sessions SET last_seen_at = '2027-03-24'"],
      );

      expect(reply.status, 404);
    },
  );

  test('S-2h: password changed on another device', () async {
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    final a = await server.token('anna', _password);
    final b = await server.token('anna', _password, deviceId: deviceB);
    final boris = await server.token('boris', _password);

    final reply = await server.changePassword(a, _password, 'another horse');
    expect(reply.status, 204);

    expect(await server.logout(b), isError(401, 'sessionTerminated'));
    expect((await server.logout(a)).status, 204);
    expect((await server.logout(boris)).status, 204);
  });

  test('a password of 1000 characters works', () async {
    // 4 bytes and 2 UTF-16 units each.
    final password = '😀' * 1000;
    await server.createUser('anna', password);

    expect((await server.login('anna', password)).status, 200);
  });

  test('a wrong current password changes nothing', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    expect(
      await server.changePassword(token, 'wrong horse', 'another horse'),
      isError(422, 'wrongPassword'),
    );
    expect((await server.login('anna', _password)).status, 200);
  });

  test('of two password changes in one session one wins', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    final replies = await Future.wait([
      server.changePassword(token, _password, 'first password'),
      server.changePassword(token, _password, 'second password'),
    ]);

    expect(
      replies,
      unorderedEquals([
        isA<Reply>().having((reply) => reply.status, 'status', 204),
        isError(422, 'wrongPassword'),
      ]),
    );
  });

  test('a session ended during its request changes nothing', () async {
    await server.createUser('anna', _password);

    for (final send in [
      (String token) =>
          server.changePassword(token, _password, 'another horse'),
      server.logout,
      (String token) =>
          server.command(token, 'updateSettings', {'language': 'ru'}),
    ]) {
      final token = await server.token('anna', _password);
      const terminate =
          "UPDATE sessions SET ended_at = '2026-12-23', "
          "end_reason = 'terminated' WHERE ended_at IS NULL";
      final reply = await server.overtake(() => send(token), [terminate]);

      expect(reply, isError(401, 'sessionTerminated'));
      final logged = await server.rows(
        "SELECT 1 FROM auth_events WHERE kind = 'session_ended'",
      );
      expect(logged, isEmpty);
      final languages = await server.rows('SELECT language FROM users');
      expect(languages.single.single, isNull);
      expect((await server.login('anna', _password)).status, 200);
    }
  });

  test('a session made permanent at the last moment goes on', () async {
    final temporary = await server.auth.createUser('anna');
    final token = await server.token('anna', temporary);
    server.clock.advance(const Duration(hours: 72));

    final reply = await server.overtake(
      () => server.request('GET', '/v1/unknown', token: token),
      [
        'UPDATE users SET password_temporary = false, '
            'temp_password_expires_at = NULL',
        'UPDATE sessions SET temporary = false',
      ],
    );

    expect(reply.status, 404);
  });

  test('a password replaced during a sign-in starts no session', () async {
    await server.createUser('anna', _password);

    final reply = await server.overtake(() => server.login('anna', _password), [
      "UPDATE users SET password_hash = 'replaced'",
    ]);

    expect(reply, isError(401, 'wrongCredentials'));
    final open = await server.rows(
      'SELECT count(*) FROM sessions WHERE ended_at IS NULL',
    );
    // The one from createUser.
    expect(open.single.single, 1);
  });

  test(
    'S-2i: a temporary password and its session end after 72 hours',
    () async {
      final temporary = await server.auth.createUser('anna');
      server.clock.advance(const Duration(hours: 71, minutes: 59));
      final token = await server.token('anna', temporary);

      server.clock.advance(const Duration(seconds: 59));
      expect(
        await server.request('GET', '/v1/sync', token: token),
        isError(403, 'passwordChangeRequired'),
      );

      server.clock.advance(const Duration(seconds: 1));
      expect(
        await server.request('GET', '/v1/sync', token: token),
        isError(401, 'sessionTerminated'),
      );
      expect(
        await server.login('anna', temporary),
        isError(401, 'temporaryPasswordExpired'),
      );
      expect(
        await server.login('anna', 'wrong horse'),
        isError(401, 'wrongCredentials'),
      );

      final ended = await server.rows('SELECT end_reason FROM sessions');
      expect(ended.single.single, 'temp_expired');
    },
  );

  test('a session goes on after its temporary password would expire', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    server.clock.advance(const Duration(hours: 73));

    expect((await server.logout(token)).status, 204);
  });

  test('logout ends only its own session', () async {
    await server.createUser('anna', _password);
    final a = await server.token('anna', _password);
    final b = await server.token('anna', _password, deviceId: deviceB);

    expect((await server.logout(a)).status, 204);
    expect(await server.logout(a), isError(401, 'sessionTerminated'));
    expect((await server.logout(b)).status, 204);
  });

  test('the request log names the user', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    server.log.clear();
    await server.logout(token);

    final id = (await server.rows('SELECT id::text FROM users')).single.single;
    expect('${server.log}', endsWith('/v1/auth/logout 204 0ms user=$id\n'));
  });

  test('a login with spaces, an empty or a long one is not created', () async {
    for (final login in ['', ' ', 'an na', 'anna\n', 'an\u0000na', 'a' * 201]) {
      await expectLater(
        server.auth.createUser(login),
        throwsA(
          isA<DomainError>().having((e) => e.params, 'params', {
            'field': 'login',
          }),
        ),
        reason: login,
      );
    }

    await server.auth.createUser('a' * 200);
    await expectLater(
      server.auth.createUser('a' * 200),
      throwsA(isA<LoginAlreadyExists>()),
    );
  });

  test('a wrong sign-in request is invalidPayload', () async {
    const valid = {
      'login': 'anna',
      'password': _password,
      'deviceId': deviceA,
      'deviceName': 'Phone',
    };

    for (final (body, field) in <(Object, String)>[
      ('{', ''),
      ('[]', ''),
      ({...valid, 'login': null}, 'login'),
      ({...valid, 'login': 'a' * 201}, 'login'),
      ({...valid, 'login': 'an\u0000na'}, 'login'),
      ({...valid, 'password': 1}, 'password'),
      ({...valid, 'deviceId': 'phone'}, 'deviceId'),
      ({...valid, 'deviceName': ' '}, 'deviceName'),
      ({...valid, 'deviceName': 'a' * 201}, 'deviceName'),
    ]) {
      expect(
        await server.request('POST', '/v1/auth/login', body: body),
        isError(422, 'invalidPayload', {'field': field}),
        reason: '$body',
      );
    }
  });

  test('S-2a: wrong password 5 times', () async {
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);

    for (final login in ['anna', 'nobody']) {
      await server.failLogin(login, 5);
      expect(
        await server.login(login, _password),
        isError(429, 'loginLocked', _locked),
      );
    }

    // An attempt during the lock does not make it longer.
    server.clock.advance(const Duration(minutes: 10));
    for (final password in ['wrong horse', _password]) {
      expect(
        await server.login('anna', password),
        isError(429, 'loginLocked', _locked),
      );
    }

    expect((await server.login('boris', _password)).status, 200);

    // The next lock.
    server.clock.advance(const Duration(minutes: 5));
    await server.failLogin('anna', 5);
    for (var i = 0; i < 2; i++) {
      expect(
        await server.login('anna', _password),
        isError(429, 'loginLocked', {'until': '2026-12-24T00:30:00.000Z'}),
      );
    }

    // Each lock is logged once, at the first refusal.
    final events = await server.rows(
      "SELECT kind, count(*) FROM auth_events WHERE login = 'anna' "
      "AND kind LIKE 'login_%' AND kind <> 'login_ok' "
      'GROUP BY kind ORDER BY kind',
    );
    expect(events, [
      ['login_failed', 10],
      ['login_locked', 2],
    ]);
  });

  test('S-2c: server busy hashing other passwords', () async {
    server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);

    // 4 wrong passwords and 2 that were not checked.
    for (var round = 0; round < 2; round++) {
      final replies = await Future.wait([
        for (var i = 0; i < 3; i++) server.login('anna', 'wrong horse'),
      ]);
      expect(
        replies,
        unorderedEquals([
          isError(401, 'wrongCredentials'),
          isError(401, 'wrongCredentials'),
          isError(429, 'loginBusy', isEmpty),
        ]),
      );
    }

    expect((await server.login('anna', _password)).status, 200);
  });

  test('S-2f: temporary password older than 72 h', () async {
    final temporary = await server.auth.createUser('anna');
    server.clock.advance(const Duration(hours: 73));

    // It is not a wrong password, so it is not counted.
    for (var i = 0; i < 6; i++) {
      expect(
        await server.login('anna', temporary),
        isError(401, 'temporaryPasswordExpired'),
      );
    }

    final next = await server.auth.resetPassword('anna');
    expect((await server.login('anna', next)).status, 200);
  });

  test('S-2i: a lock ends after 15 minutes', () async {
    await server.createUser('anna', _password);
    await server.failLogin('anna', 5);

    server.clock.advance(const Duration(minutes: 14, seconds: 59));
    expect(
      await server.login('anna', _password),
      isError(429, 'loginLocked', _locked),
    );

    server.clock.advance(const Duration(seconds: 1));
    expect((await server.login('anna', _password)).status, 200);
  });

  test('S-2i: a session ends after 90 days without requests', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    Future<Reply> send() => server.request('GET', '/v1/unknown', token: token);

    // The second time counts from the first request.
    for (var i = 0; i < 2; i++) {
      server.clock.advance(const Duration(days: 89, hours: 23));
      expect((await send()).status, 404);
    }

    server.clock.advance(const Duration(days: 90));
    expect(await send(), isError(401, 'sessionExpired'));
    expect(await send(), isError(401, 'sessionExpired'));
    expect((await server.login('anna', _password)).status, 200);

    final logged = await server.rows(
      "SELECT end_reason FROM auth_events WHERE kind = 'session_ended'",
    );
    expect(logged, [
      ['idle'],
    ]);
  });

  test('S-2i: a sign-in log entry is deleted after 90 days', () async {
    await server.failLogin('anna', 1);
    Future<Object?> count() async =>
        (await server.rows('SELECT count(*) FROM auth_events')).single.single;

    server.clock.advance(const Duration(days: 89));
    await server.auth.purge();
    expect(await count(), 1);

    server.clock.advance(const Duration(days: 1, seconds: 1));
    await server.auth.purge();
    expect(await count(), 0);
  });

  test('S-2i: a lock is deleted 1 day after its end', () async {
    await server.failLogin('anna', 5);
    await server.failLogin('boris', 4);
    Future<Object?> counts() async => (await server.rows(
      "SELECT string_agg(failed_count::text, ' ' ORDER BY failed_count) "
      'FROM login_throttle',
    )).single.single;

    server.clock.advance(const Duration(days: 1, minutes: 15));
    await server.auth.purge();
    expect(await counts(), '4 5');

    server.clock.advance(const Duration(seconds: 1));
    await server.auth.purge();
    expect(await counts(), '4');
  });

  test(
    'a count without a lock is deleted 90 days after its last failure',
    () async {
      await server.failLogin('anna', 1);
      server.clock.advance(const Duration(days: 1));
      await server.failLogin('anna', 1);
      Future<Object?> count() async => (await server.rows(
        'SELECT sum(failed_count)::int FROM login_throttle',
      )).single.single;

      server.clock.advance(const Duration(days: 90));
      await server.auth.purge();
      expect(await count(), 2);

      server.clock.advance(const Duration(seconds: 1));
      await server.auth.purge();
      expect(await count(), isNull);
    },
  );

  test('test_wrong_current_password_locks_sign_in', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    Future<Reply> change(String current) =>
        server.changePassword(token, current, 'another horse');

    // Both count toward the same limit.
    await server.failLogin('anna', 2);
    for (var i = 0; i < 3; i++) {
      expect(await change('wrong horse'), isError(422, 'wrongPassword'));
    }

    expect(await change(_password), isError(429, 'loginLocked', _locked));
    expect(
      await server.login('anna', _password),
      isError(429, 'loginLocked', _locked),
    );

    // The first refusal is the one of the password change.
    final locks = await server.rows(
      'SELECT login, session_id IS NOT NULL, device_id::text '
      "FROM auth_events WHERE kind = 'login_locked'",
    );
    expect(locks, [
      ['anna', true, null],
    ]);

    // The lock does not end the session.
    final reply = await server.request('GET', '/v1/unknown', token: token);
    expect(reply.status, 404);

    server.clock.advance(const Duration(minutes: 15));
    expect((await change(_password)).status, 204);
  });

  test('test_reset_password_lifts_lock', () async {
    await server.createUser('anna', _password);
    await server.failLogin('anna', 5);

    final temporary = await server.auth.resetPassword('anna');

    expect((await server.login('anna', temporary)).status, 200);
  });

  test('a lock from before its user was created does not hold', () async {
    await server.failLogin('anna', 5);

    final temporary = await server.auth.createUser('anna');

    expect((await server.login('anna', temporary)).status, 200);
  });

  test('test_failed_count_resets', () async {
    await server.createUser('anna', _password);

    await server.failLogin('anna', 4);
    final token = await server.token('anna', _password);

    // The current password is correct, even if the new one is refused.
    await server.failLogin('anna', 4);
    expect(
      await server.changePassword(token, _password, 'short'),
      isError(422, 'weakPassword'),
    );

    await server.failLogin('anna', 5);
    server.clock.advance(const Duration(minutes: 15));
    await server.failLogin('anna', 4);
    expect((await server.login('anna', _password)).status, 200);
  });

  test('parallel wrong passwords do not pass the limit', () async {
    server = await AuthHarness.start(slotWait: const Duration(minutes: 1));
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    for (final (send, wrong) in [
      (
        () => server.login('anna', 'wrong horse'),
        isError(401, 'wrongCredentials'),
      ),
      (
        () => server.changePassword(token, 'wrong horse', 'another horse'),
        isError(422, 'wrongPassword'),
      ),
    ]) {
      expect(
        await Future.wait([for (var i = 0; i < 8; i++) send()]),
        unorderedEquals([
          for (var i = 0; i < 5; i++) wrong,
          for (var i = 0; i < 3; i++) isError(429, 'loginLocked'),
        ]),
      );
      server.clock.advance(const Duration(minutes: 15));
    }
  });

  test('a lock hides that a password checked meanwhile is correct', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    for (final send in [
      () => server.login('anna', _password),
      () => server.changePassword(token, _password, 'another horse'),
    ]) {
      await server.rows('DELETE FROM login_throttle');
      await server.failLogin('anna', 4);

      final reply = await server.overtake(
        send,
        const [],
        hold:
            'UPDATE login_throttle SET failed_count = 5, '
            "locked_until = '2026-12-24T00:15:00Z'",
      );

      expect(reply, isError(429, 'loginLocked', _locked));
    }
  });

  test('a lock hides that an expired temporary password is correct', () async {
    final temporary = await server.auth.createUser('anna');
    server.clock.advance(const Duration(hours: 73));
    await server.failLogin('anna', 4);

    final reply = await server.overtake(() => server.login('anna', temporary), [
      'UPDATE login_throttle SET failed_count = 5, '
          "locked_until = '2026-12-27T01:15:00Z'",
    ]);

    expect(
      reply,
      isError(429, 'loginLocked', {'until': '2026-12-27T01:15:00.000Z'}),
    );
  });

  test('a session ended before its password check counts no failure', () async {
    await server.createUser('anna', _password);
    final a = await server.token('anna', _password);
    final b = await server.token('anna', _password, deviceId: deviceB);

    // The request of B is past the check of its token when A is done.
    final auth = await server.auth.authenticate(b, ip: null);
    final reply = await server.changePassword(a, _password, 'another horse');
    expect(reply.status, 204);

    await expectLater(
      server.auth.changePassword(auth, _password, 'third password'),
      throwsA(isA<SessionTerminated>()),
    );
    expect(
      await server.rows('SELECT failed_count FROM login_throttle'),
      isEmpty,
    );
  });
}
