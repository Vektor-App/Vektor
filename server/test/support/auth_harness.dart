import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/commands/command_service.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/command_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import 'test_database.dart';

const deviceA = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const deviceB = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

typedef Reply = ({int status, Map<String, Object?>? json});

AuthService testAuthService(
  Db db,
  Clock clock, [
  RandomSource? random,
  Duration slotWait = hashSlotWait,
  RevNotifier? revs,
]) {
  final source = random ?? SeededRandomSource(1);

  return AuthService(
    AuthStore(db, revs ?? RevNotifier()),
    PasswordHasher(source, slotWait: slotWait),
    clock,
    source,
  );
}

CommandService testCommandService(
  Db db,
  Clock clock, [
  RandomSource? random,
  RevNotifier? revs,
]) => CommandService(
  CommandStore(db, revs ?? RevNotifier()),
  clock,
  random ?? SeededRandomSource(1),
);

/// The HTTP interface of a server on an empty migrated database.
class AuthHarness {
  AuthHarness._(this.db, this.random, Duration slotWait) {
    auth = testAuthService(db, clock, random, slotWait, revs);
    handler = HttpApi(
      checkDatabase: db.ping,
      auth: auth,
      commands: testCommandService(db, clock, random, revs),
      sync: SyncStore(db),
      revs: revs,
      clock: clock,
      log: Log(clock, log),
    ).handler;
  }

  static Future<AuthHarness> start({
    RandomSource? random,
    Duration slotWait = hashSlotWait,
    String? databaseUrl,
  }) async {
    final db = Db(databaseUrl ?? testDatabaseUrl());
    addTearDown(db.close);
    await resetDatabase(db);
    final harness = AuthHarness._(
      db,
      random ?? SeededRandomSource(1),
      slotWait,
    );
    await Migrator(
      db,
      Directory('migrations'),
      Log(harness.clock, StringBuffer()),
    ).run();

    return harness;
  }

  final Db db;
  final RandomSource random;
  final revs = RevNotifier();
  final clock = FakeClock(DateTime.utc(2026, 12, 24));

  /// The log of the server.
  final log = StringBuffer();
  late final AuthService auth;
  late final Handler handler;

  Future<Reply> request(
    String method,
    String path, {
    String? token,
    Object? body,
  }) async {
    final response = await handler(
      Request(
        method,
        Uri.parse('http://localhost$path'),
        headers: {if (token != null) 'authorization': 'Bearer $token'},
        body: body is String ? body : jsonEncode(body),
      ),
    );
    // With a charset when the body has other characters than ASCII.
    final isJson = response.mimeType == 'application/json';
    final text = await response.readAsString();

    return (
      status: response.statusCode,
      json: isJson ? jsonDecode(text) as Map<String, Object?> : null,
    );
  }

  Future<Reply> login(
    String login,
    String password, {
    String deviceId = deviceA,
  }) => request(
    'POST',
    '/v1/auth/login',
    body: {
      'login': login,
      'password': password,
      'deviceId': deviceId,
      'deviceName': 'Phone',
    },
  );

  /// Signs in and returns the token.
  Future<String> token(
    String login,
    String password, {
    String deviceId = deviceA,
  }) async {
    final reply = await this.login(login, password, deviceId: deviceId);
    expect(reply.status, 200);

    return reply.json!['token']! as String;
  }

  /// Sends [count] wrong passwords one after another. Each is answered as wrong.
  Future<void> failLogin(String login, int count) async {
    for (var i = 0; i < count; i++) {
      expect(
        await this.login(login, 'wrong horse'),
        isError(401, 'wrongCredentials', isEmpty),
        reason: '$login ${i + 1}',
      );
    }
  }

  Future<Reply> changePassword(String token, String current, String next) =>
      request(
        'POST',
        '/v1/auth/password',
        token: token,
        body: {'current': current, 'next': next},
      );

  Future<Reply> logout(String token) =>
      request('POST', '/v1/auth/logout', token: token);

  Future<Reply> deleteMe(String token, String password) =>
      request('DELETE', '/v1/me', token: token, body: {'password': password});

  Future<Reply> command(
    String token,
    String type,
    Map<String, Object?> payload, {
    String? id,
  }) => request(
    'POST',
    '/v1/commands',
    token: token,
    body: {'id': id ?? random.uuid(), 'type': type, 'payload': payload},
  );

  /// [wait] is in seconds. Without [feedFor] the answer has no feed.
  Future<Reply> sync(
    String token, {
    int since = 0,
    int wait = 0,
    String? feedFor,
  }) => request(
    'GET',
    '/v1/sync?since=$since&wait=$wait'
        '${feedFor == null ? '' : '&feedFor=$feedFor'}',
    token: token,
  );

  /// The id of the open session of [login] on [deviceId].
  Future<String> sessionId(String login, String deviceId) async {
    final found = await rows(
      'SELECT s.id::text FROM sessions s JOIN users u ON u.id = s.user_id '
      "WHERE u.login = '$login' AND s.device_id = '$deviceId' "
      'AND s.ended_at IS NULL',
    );

    return found.single.single! as String;
  }

  /// Creates a user who has already replaced the temporary password.
  Future<void> createUser(String login, String password) async {
    final temporary = await auth.createUser(login);
    final reply = await changePassword(
      await token(login, temporary),
      temporary,
      password,
    );
    expect(reply.status, 204);
  }

  /// Sends [requests] requests that wait for the lock of the only user, or for
  /// the one taken by [hold], runs [change] before they go on, and returns the
  /// answer. The lock is held in [blocker], by default the database of the
  /// server.
  Future<T> overtake<T>(
    Future<T> Function() send,
    List<String> change, {
    String hold =
        'SELECT pg_advisory_xact_lock(hashtextextended(id::text, 0)) '
        'FROM users',
    int requests = 1,
    Db? blocker,
    void Function()? meanwhile,
  }) async {
    late Future<T> reply;

    await (blocker ?? db).transaction((tx) async {
      await tx.execute(hold);
      reply = send();
      await waitForLock(db, requests);

      for (final sql in change) {
        await tx.execute(sql);
      }

      meanwhile?.call();
    });

    return reply;
  }

  Future<List<List<Object?>>> rows(String sql) =>
      db.transaction((tx) => tx.execute(sql));

  /// Every row of every table as text.
  Future<String> dump() async {
    final tables = await rows(
      "SELECT tablename FROM pg_tables WHERE schemaname = 'public'",
    );
    final content = [
      for (final table in tables)
        ...await rows('SELECT t::text FROM ${table.single} t'),
    ];

    return content.map((row) => row.single).join('\n');
  }
}

/// Completes when [requests] transactions of the database wait for a lock.
Future<void> waitForLock(Db db, [int requests = 1]) async {
  final waited = Stopwatch()..start();

  while ((await db.transaction(
        (tx) => tx.execute(
          "SELECT 1 FROM pg_stat_activity WHERE wait_event_type = 'Lock' "
          'AND datname = current_database()',
        ),
      )).length <
      requests) {
    if (waited.elapsed > const Duration(seconds: 10)) {
      fail('The request does not wait for a lock');
    }
  }
}

Matcher isError(int status, String code, [Object params = anything]) =>
    isA<Reply>()
        .having((reply) => reply.status, 'status', status)
        .having((reply) => reply.json?['code'], 'code', code)
        .having((reply) => reply.json?['params'], 'params', params);
