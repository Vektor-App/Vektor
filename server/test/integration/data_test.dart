import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_context.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/http/export_routes.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';
import '../support/held_timers.dart';
import '../support/test_database.dart';

const _password = 'correct horse';
const _locked = {'until': '2026-12-24T00:15:00.000Z'};
const _timeout = Duration(seconds: 10);

/// UC-25.6, in its order.
const _lists = [
  'settings',
  'accounts',
  'balanceSnapshots',
  'transactions',
  'transactionHistory',
  'transfers',
  'reviewItems',
  'imports',
  'templates',
  'notificationSources',
  'transferRules',
  'planItems',
  'planVersions',
  'periods',
  'payouts',
  'itemMarks',
  'deviations',
  'reserveEntries',
  'savingsEvents',
  'counterparties',
  'debtRecords',
  'exchanges',
  'pairs',
  'sharedExpenses',
  'settlements',
  'sharedHistory',
  'scenarios',
];

/// Passwords are checked only after [release].
class _HeldHasher extends PasswordHasher {
  _HeldHasher() : super(SeededRandomSource(1));

  final _released = Completer<void>();
  final _asked = StreamController<void>();

  Future<void> waitFor(int count) =>
      _asked.stream.take(count).drain<void>().timeout(_timeout);

  void release() => _released.complete();

  @override
  Future<bool> verify(String password, String stored) async {
    _asked.add(null);
    await _released.future;

    return super.verify(password, stored);
  }
}

void main() {
  late AuthHarness server;

  setUp(() async => server = await AuthHarness.start());

  Future<Object?> countUsers() async =>
      (await server.rows('SELECT count(*)::int FROM users')).single.single;

  Future<Map<String, Object?>> send(
    String token,
    String type,
    Map<String, Object?> payload,
  ) async {
    final reply = await server.command(token, type, payload);
    expect(reply.status, 200, reason: '$type ${reply.json}');

    return switch (reply.json!['result']) {
      final Map<String, Object?> result => result,
      _ => const {},
    };
  }

  /// With a payout, so that there are periods.
  Future<String> withData(String login) async {
    const amount = {'minor': 5000, 'currency': 'EUR'};
    await server.createUser(login, _password);
    final token = await server.token(login, _password);
    await send(token, 'updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
    final account = await send(token, 'createAccount', {
      'name': 'Card of $login',
      'type': 'everyday',
      'currencyRole': 'primary',
      'balance': amount,
    });
    await send(token, 'addPlanItem', {
      'kind': 'incomeSchedule',
      'data': {
        'type': 'incomeSchedule',
        'day': 24,
        'accountId': account['accountId'],
      },
      'effectiveFrom': '2026-12-24',
    });
    await send(token, 'updateSettings', {'setupStep': 'done'});
    await send(token, 'recordTransaction', {
      'accountId': account['accountId'],
      'amount': {'minor': -700, 'currency': 'EUR'},
      'occurredAt': server.clock.now().toIso8601String(),
      'intent': 'everyday',
    });
    await send(token, 'confirmPayout', {
      'expectedDate': '2026-12-24',
      'amount': amount,
      'actualDate': '2026-12-24',
      'closingMarks': <Object?>[],
    });

    return token;
  }

  test('S-27a: export contents', () async {
    final token = await withData('anna');
    final response = await server.handler(
      Request(
        'GET',
        Uri.parse('http://localhost/v1/export'),
        headers: {'authorization': 'Bearer $token'},
      ),
    );
    final text = await response.readAsString();
    final file = jsonDecode(text) as Map<String, Object?>;

    expect(response.statusCode, 200);
    expect(response.headers, containsPair('cache-control', 'no-store'));
    expect(file.keys, ['formatVersion', 'exportedAt', ..._lists]);
    expect(file['formatVersion'], 1);
    expect(file['exportedAt'], '2026-12-24T00:00:00.000Z');
    List<Map<String, Object?>> list(String name) =>
        (file[name]! as List).cast<Map<String, Object?>>();

    expect(list('settings').single, containsPair('login', 'anna'));
    expect(list('accounts').single, containsPair('name', 'Card of anna'));
    expect(
      list('transactions'),
      contains(
        allOf(
          containsPair('amount', -700),
          containsPair('occurred_on', '2026-12-24'),
        ),
      ),
    );
    for (final (name, count) in [
      ('balanceSnapshots', 1),
      ('planItems', 1),
      ('planVersions', 1),
      ('periods', 2),
      ('payouts', 1),
    ]) {
      expect(list(name), hasLength(count), reason: name);
    }

    for (final (name, column) in [
      ('transactions', 'recorded_rev'),
      ('payouts', 'command_id'),
    ]) {
      expect(list(name).first, isNot(contains(column)));
    }

    // What a new device gets, but for the sessions and what only the app needs.
    final batch = SyncBatch.fromJson((await server.sync(token)).json);
    expect(
      [for (final name in _lists) ...list(name)],
      unorderedEquals([
        for (final change in batch.changes)
          if (change.entity != 'sessions')
            if (change.row case final row?)
              {...row}
                ..remove('recorded_rev')
                ..remove('command_id'),
      ]),
    );
    for (final secret in [token, 'argon2', 'token', 'hash', 'password']) {
      expect(text, isNot(contains(secret)));
    }
    expect(server.log.toString(), isNot(contains('Card of anna')));
  });

  test('S-27a: a new user has every list too', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    final file = (await server.request(
      'GET',
      '/v1/export',
      token: token,
    )).json!;

    for (final name in _lists.skip(1)) {
      expect(file[name], isEmpty, reason: name);
    }
  });

  test('the export has more than one page of the sync', () async {
    final token = await withData('anna');
    await server.rows('''
      WITH added AS (
        INSERT INTO transactions
          (user_id, id, account_id, amount, occurred_on, source, status, kind)
        SELECT user_id, gen_random_uuid(), id, -n, '2026-12-24', 'manual',
          'posted', 'everyday'
        FROM accounts, generate_series(1, 1500) n
        RETURNING user_id, id
      )
      INSERT INTO change_log (user_id, rev, entity, entity_id, op)
      SELECT user_id, 1000 + row_number() OVER (), 'transactions', id, 'upsert'
      FROM added
    ''');

    final file = (await server.request(
      'GET',
      '/v1/export',
      token: token,
    )).json!;

    expect(file['transactions'], hasLength(1501));
  });

  test('S-27b: wrong password', () async {
    final token = await withData('anna');
    final before = await server.dump();

    for (final body in [
      <String, Object?>{},
      {'password': null},
      {'password': 1},
    ]) {
      expect(
        await server.request('DELETE', '/v1/me', token: token, body: body),
        isError(422, 'invalidPayload', {'field': 'password'}),
      );
    }
    expect(await server.dump(), before);

    expect(
      await server.deleteMe(token, 'wrong horse'),
      isError(422, 'wrongPassword'),
    );

    final events = await server.rows(
      "SELECT login FROM auth_events WHERE kind = 'password_failed'",
    );
    expect(events, [
      ['anna'],
    ]);
    expect((await server.login('anna', _password)).status, 200);
    final data = await server.request('GET', '/v1/export', token: token);
    expect(data.json!['accounts'], hasLength(1));
  });

  test('a temporary password does not delete the account', () async {
    final temporary = await server.auth.createUser('anna');
    final token = await server.token('anna', temporary);

    expect(
      await server.deleteMe(token, temporary),
      isError(403, 'passwordChangeRequired'),
    );
    expect(await countUsers(), 1);
  });

  test('S-2d: wrong current password 5 times', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    Future<Reply> change(String current) =>
        server.changePassword(token, current, 'another horse');

    for (final send in [
      () => change('wrong horse'),
      () => server.deleteMe(token, 'wrong horse'),
      () => change('wrong horse'),
      () => server.deleteMe(token, 'wrong horse'),
      () => server.deleteMe(token, 'wrong horse'),
    ]) {
      expect(await send(), isError(422, 'wrongPassword'));
    }

    server.clock.advance(const Duration(minutes: 14, seconds: 59));
    for (final send in [
      () => server.deleteMe(token, _password),
      () => change(_password),
      () => server.login('anna', _password),
    ]) {
      expect(await send(), isError(429, 'loginLocked', _locked));
    }
    expect(await countUsers(), 1);

    server.clock.advance(const Duration(seconds: 1));
    expect((await server.deleteMe(token, _password)).status, 204);
    expect(await countUsers(), 0);
  });

  test('S-2d: "server busy" is not counted', () async {
    server = await AuthHarness.start(slotWait: Duration.zero);
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    // 4 wrong passwords and 4 that were not checked.
    for (var round = 0; round < 2; round++) {
      final replies = await Future.wait([
        for (var i = 0; i < 4; i++) server.deleteMe(token, 'wrong horse'),
      ]);
      expect(
        replies,
        unorderedEquals([
          for (var i = 0; i < 2; i++) isError(422, 'wrongPassword'),
          for (var i = 0; i < 2; i++) isError(429, 'loginBusy', isEmpty),
        ]),
      );
    }

    expect((await server.login('anna', _password)).status, 200);
  });

  test('S-2n: failed-attempt count after success or after a lock', () async {
    await server.createUser('anna', _password);
    var token = await server.token('anna', _password);
    Future<void> fail(int count) async {
      for (var i = 0; i < count; i++) {
        expect(
          await server.deleteMe(token, 'wrong horse'),
          isError(422, 'wrongPassword'),
          reason: '${i + 1}',
        );
      }
    }

    // After a sign-in.
    await fail(4);
    token = await server.token('anna', _password);

    // After a correct password in a password change.
    await fail(4);
    final changed = await server.changePassword(token, _password, _password);
    expect(changed.status, 204);

    // After a lock.
    await fail(5);
    server.clock.advance(const Duration(minutes: 15));
    await fail(4);

    // After a correct password in a deletion that has not happened.
    final overtaken = await server.overtake(
      () => server.deleteMe(token, _password),
      ["UPDATE users SET password_hash = password_hash || ' '"],
    );
    expect(overtaken, isError(422, 'wrongPassword'));
    await server.rows('UPDATE users SET password_hash = trim(password_hash)');
    await fail(4);
    expect((await server.login('anna', _password)).status, 200);
  });

  test('a session that ended meanwhile deletes nothing', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);

    final reply = await server.overtake(
      () => server.deleteMe(token, _password),
      ["UPDATE sessions SET ended_at = now(), end_reason = 'terminated'"],
    );

    expect(reply, isError(401, 'sessionTerminated'));
    expect(await countUsers(), 1);
  });

  test('a session that ended meanwhile gets no export', () async {
    final token = await withData('anna');
    // The request is past the check of its token.
    final auth = await server.auth.authenticate(token, ip: null);
    await server.logout(token);

    await expectLater(
      ExportRoutes(
        SyncStore(server.db),
        server.clock,
      ).export(Request('GET', Uri.parse('http://localhost/v1/export')), auth),
      throwsA(isA<SessionTerminated>()),
    );
  });

  test('an export keeps its place until its file is ready', () async {
    final timers = HeldTimers(exportSlotWait);
    final encoding = Completer<void>();
    final isEncoding = Completer<void>();
    final routes = ExportRoutes(
      SyncStore(server.db),
      server.clock,
      encode: (file) async {
        isEncoding.complete();
        await encoding.future;

        return utf8.encode(jsonEncode(file));
      },
    );
    final request = Request('GET', Uri.parse('http://localhost/v1/export'));
    final [anna, boris] = [
      for (final login in ['anna', 'boris'])
        await server.auth.authenticate(await withData(login), ip: null),
    ];
    final isBusy = throwsA(
      isA<DomainError>().having(
        (error) => error.code,
        'code',
        DomainErrorCode.loginBusy,
      ),
    );

    final first = routes.export(request, anna);
    await isEncoding.future.timeout(_timeout);

    // One user cannot fill the queue of all.
    await expectLater(
      timers.run(() => routes.export(request, anna)).timeout(_timeout),
      isBusy,
    );
    expect(timers.active, 0);
    final other = expectLater(
      timers.run(() => routes.export(request, boris)),
      isBusy,
    );
    await timers.waitFor(1);
    timers.fire();
    await other;

    encoding.complete();
    expect(await (await first).readAsString(), contains('Card of anna'));
  });

  group('an export that is being sent', () {
    final request = Request('GET', Uri.parse('http://localhost/v1/export'));
    late AuthContext anna;

    setUp(() async {
      anna = await server.auth.authenticate(await withData('anna'), ip: null);
    });

    Future<bool> isFree(ExportRoutes routes) async {
      try {
        await (await routes.export(request, anna)).read().drain<void>();

        return true;
      } on DomainError catch (error) {
        expect(error.code, DomainErrorCode.loginBusy);

        return false;
      }
    }

    test('is the only one of its user', () async {
      final routes = ExportRoutes(SyncStore(server.db), server.clock);

      final reply = await routes.export(request, anna);
      expect(await isFree(routes), isFalse);

      final json = await reply.readAsString();
      expect(json, contains('Card of anna'));
      expect(reply.contentLength, utf8.encode(json).length);
      expect(await isFree(routes), isTrue);
    });

    test('does not hold up its user for good', () async {
      final timers = HeldTimers(exportSendLimit);
      final routes = ExportRoutes(SyncStore(server.db), server.clock);
      final slow = await timers.run(() => routes.export(request, anna));
      expect(timers.active, 1);

      timers.fire();
      final next = await routes.export(request, anna);

      // The end of the first one is not that of the second.
      await slow.read().drain<void>();
      expect(await isFree(routes), isFalse);
      await next.read().drain<void>();
      expect(await isFree(routes), isTrue);
    });

    test('counts until a client that reads slowly has it all', () async {
      final routes = ExportRoutes(
        SyncStore(server.db),
        server.clock,
        // More than the buffers of a connection take.
        encode: (_) async => Uint8List(32 * 1024 * 1024),
      );
      final http = await shelf_io.serve(
        (request) => routes.export(request, anna),
        '127.0.0.1',
        0,
      );
      addTearDown(() => http.close(force: true));
      final client = await Socket.connect('127.0.0.1', http.port);
      addTearDown(client.destroy);
      client.write('GET / HTTP/1.1\r\nHost: localhost\r\n\r\n');
      final started = Completer<void>();
      late final StreamSubscription<List<int>> reading;
      reading = client.listen((_) {
        reading.pause();
        started.complete();
      });
      await started.future.timeout(_timeout);

      expect(await isFree(routes), isFalse);

      client.destroy();
      final waited = Stopwatch()..start();
      while (!await isFree(routes)) {
        expect(waited.elapsed, lessThan(_timeout));
        await pumpEventQueue();
      }
    });
  });

  test('the devices that wait for changes learn it at once', () async {
    await server.createUser('anna', _password);
    final timers = HeldTimers(const Duration(seconds: 25));
    final tokens = [
      await server.token('anna', _password),
      await server.token('anna', _password, deviceId: deviceB),
    ];
    final since = (await server.sync(tokens.first)).json!['rev']! as int;
    final waiting = [
      for (final token in tokens)
        timers.run(() => server.sync(token, since: since, wait: 25)),
    ];
    await timers.waitFor(2);

    expect((await server.deleteMe(tokens.first, _password)).status, 204);

    expect(
      await Future.wait(waiting).timeout(_timeout),
      everyElement(isError(401, 'sessionTerminated')),
    );
  });

  test('what waits for the deletion writes nothing after it', () async {
    final token = await withData('anna');
    // Of one server they would wait for their turn without a connection.
    final [commands, signIns, ends] = [
      for (var i = 0; i < 3; i++) Db(testDatabaseUrl()),
    ];
    for (final db in [commands, signIns, ends]) {
      addTearDown(db.close);
    }
    final auth = await server.auth.authenticate(token, ip: null);
    final [[user]] = await server.rows('SELECT id::text FROM users');
    late Future<Reply> deletion;
    late List<Future<Object?>> waiting;

    await commands.transaction((tx) async {
      await tx.execute(
        "SELECT pg_advisory_xact_lock(hashtextextended('$user', 0))",
      );
      deletion = server.deleteMe(token, _password);
      await waitForLock(server.db);

      waiting = [
        testCommandService(commands, server.clock).execute(
          auth,
          UpdateSettings(
            CommandId.parse('3f2504e0-4f89-41d3-9a0c-0305e82c3302'),
            language: Language.ru,
          ),
        ),
        testAuthService(
          signIns,
          server.clock,
        ).login('anna', _password, DeviceId.parse(deviceB), 'Phone', ip: null),
        testAuthService(ends, server.clock).logout(auth),
        testAuthService(server.db, server.clock).resetPassword('anna'),
      ];
      for (final request in waiting) {
        request.ignore();
      }
      await waitForLock(server.db, 5);
    });

    expect((await deletion).status, 204);
    await expectLater(waiting[0], throwsA(isA<SessionTerminated>()));
    await expectLater(
      waiting[1],
      throwsA(
        isA<DomainError>().having(
          (error) => error.code,
          'code',
          DomainErrorCode.wrongCredentials,
        ),
      ),
    );
    await expectLater(waiting[2], throwsA(isA<SessionTerminated>()));
    // No password of a user who is gone.
    await expectLater(
      waiting[3],
      throwsA(
        isA<DomainError>().having(
          (error) => error.code,
          'code',
          DomainErrorCode.userNotFound,
        ),
      ),
    );
    expect(await server.dump(), isNot(contains('anna')));
    expect(await countUsers(), 0);
  });

  /// Of the deleted user, but for the tombstones of the sessions.
  Future<void> expectNoTrace() async {
    for (final table in ['auth_events', 'login_throttle']) {
      expect(await server.rows('SELECT * FROM $table'), isEmpty, reason: table);
    }
  }

  for (final when in ['before', 'during']) {
    test(
      'a wrong password checked $when the deletion leaves nothing',
      () async {
        await server.createUser('anna', _password);
        final token = await server.token('anna', _password);
        final hasher = _HeldHasher();
        // Of one server they would share the places of the hasher.
        final late = AuthService(
          AuthStore(server.db, RevNotifier()),
          hasher,
          server.clock,
          server.random,
        );
        final auth = await server.auth.authenticate(token, ip: null);
        final waiting = [
          late.login(
            'anna',
            'wrong horse',
            DeviceId.parse(deviceB),
            'Phone',
            ip: '10.0.0.7',
          ),
          late.changePassword(auth, 'wrong horse', 'another horse'),
        ];
        for (final request in waiting) {
          request.ignore();
        }
        await hasher.waitFor(2);

        Future<Reply> delete() => server.deleteMe(token, _password);
        final reply = when == 'before'
            ? await delete()
            // It has the row of the user and waits for its sign-in log.
            : await server.overtake(
                () async {
                  final deletion = delete();
                  await waitForLock(server.db);
                  hasher.release();

                  return deletion;
                },
                const [],
                hold: 'SELECT 1 FROM auth_events FOR UPDATE',
                requests: 3,
              );
        expect(reply.status, 204);
        if (when == 'before') hasher.release();

        await expectLater(
          waiting[0],
          throwsA(
            isA<DomainError>().having(
              (error) => error.code,
              'code',
              DomainErrorCode.wrongCredentials,
            ),
          ),
        );
        await expectLater(waiting[1], throwsA(isA<SessionTerminated>()));
        await expectNoTrace();
      },
    );
  }

  // Else the time of the answer would tell which login exists.
  test('a locked login is refused without a write, existing or not', () async {
    await server.createUser('anna', _password);
    for (final login in ['anna', 'nobody']) {
      // The first refusal of a lock is logged.
      for (var i = 0; i < 6; i++) {
        await server.login(login, 'wrong horse');
      }
    }

    await server.db.transaction((tx) async {
      // Nobody else can write or lock a row, only read.
      await tx.execute(
        'LOCK TABLE users, login_throttle, auth_events IN EXCLUSIVE MODE',
      );

      for (final login in ['anna', 'nobody']) {
        expect(
          await server.login(login, _password).timeout(_timeout),
          isError(429, 'loginLocked'),
        );
      }
    });
  });

  test('the count of a login goes with its user, not that of others', () async {
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.login('nobody', 'wrong horse');
    final [[before]] = await server.rows(
      'SELECT login_throttle::text FROM login_throttle',
    );
    // The right password that deletes was checked before this one.
    final reply = await server.overtake(
      () => server.deleteMe(token, _password),
      [
        'INSERT INTO login_throttle '
            '(login_hash, failed_count, last_failed_at, lock_logged) '
            "SELECT sha256('anna'::bytea), failed_count, last_failed_at, "
            'lock_logged FROM login_throttle',
      ],
    );
    expect(reply.status, 204);

    expect(
      await server.rows('SELECT login_throttle::text FROM login_throttle'),
      [
        [before],
      ],
    );
    // An unknown login is counted as before.
    for (var i = 0; i < 5; i++) {
      expect((await server.login('anna', 'wrong horse')).status, 401);
    }
    expect(await server.login('anna', _password), isError(429, 'loginLocked'));
  });

  Future<Reply> signIn(String token) => server.login('anna', 'wrong horse');
  Future<Reply> changePassword(String token) =>
      server.changePassword(token, 'wrong horse', 'another horse');

  for (final (name, isLocked, send, code) in [
    ('a wrong sign-in', false, signIn, 'wrongCredentials'),
    ('a sign-in after a lock', true, signIn, 'wrongCredentials'),
    ('a wrong current password', false, changePassword, 'sessionTerminated'),
    ('a password after a lock', true, changePassword, 'sessionTerminated'),
  ]) {
    test('$name during the deletion neither fails nor stops it', () async {
      await server.createUser('anna', _password);
      final token = await server.token('anna', _password);
      late Future<Reply> meanwhile;

      // The deletion has the row of the user and waits for its sign-in log.
      final deletion = server.db.transaction((tx) async {
        await tx.execute('SELECT 1 FROM auth_events FOR UPDATE');
        final reply = server.deleteMe(token, _password);
        await waitForLock(server.db);

        if (isLocked) {
          await server.rows(
            'INSERT INTO login_throttle (login_hash, failed_count, '
            'last_failed_at, locked_until, lock_logged) VALUES '
            "(sha256('anna'::bytea), 5, '2026-12-24', '2100-01-01', false)",
          );
        }

        meanwhile = send(token);
        await waitForLock(server.db, 2);

        return (reply,);
      });

      final (reply,) = await deletion;
      expect((await reply).status, 204);
      expect(await meanwhile, isError(401, code));
      expect(await server.dump(), isNot(contains('anna')));
      await expectNoTrace();
    });
  }
}
