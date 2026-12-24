import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';

import 'test_database.dart';

const deviceA = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const deviceB = '9b2d7c1a-6e5f-4a3b-8c9d-1e2f3a4b5c6d';

typedef Reply = ({int status, Map<String, Object?>? json});

AuthService testAuthService(
  Db db,
  Clock clock, [
  RandomSource? random,
  Duration slotWait = hashSlotWait,
]) {
  final source = random ?? SeededRandomSource(1);

  return AuthService(
    AuthStore(db),
    PasswordHasher(source, slotWait: slotWait),
    clock,
    source,
  );
}

/// The HTTP interface of a server on an empty migrated database.
class AuthHarness {
  AuthHarness._(this.db, this.random, Duration slotWait) {
    auth = testAuthService(db, clock, random, slotWait);
    handler = HttpApi(
      checkDatabase: db.ping,
      auth: auth,
      clock: clock,
      log: Log(clock, log),
    ).handler;
  }

  static Future<AuthHarness> start({
    RandomSource? random,
    Duration slotWait = hashSlotWait,
  }) async {
    final db = Db(testDatabaseUrl());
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
    final isJson = response.headers['content-type'] == 'application/json';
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

  Future<Reply> changePassword(String token, String current, String next) =>
      request(
        'POST',
        '/v1/auth/password',
        token: token,
        body: {'current': current, 'next': next},
      );

  Future<Reply> logout(String token) =>
      request('POST', '/v1/auth/logout', token: token);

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

  /// Sends a request that waits for the lock of the only user, runs [change]
  /// before it goes on, and returns its answer.
  Future<Reply> overtake(
    Future<Reply> Function() send,
    List<String> change,
  ) async {
    late Future<Reply> reply;

    await db.transaction((tx) async {
      await tx.execute(
        'SELECT pg_advisory_xact_lock(hashtextextended(id::text, 0)) FROM users',
      );
      reply = send();
      final waited = Stopwatch()..start();

      while ((await rows(
        "SELECT 1 FROM pg_locks WHERE locktype = 'advisory' AND NOT granted "
        'AND database = (SELECT oid FROM pg_database '
        'WHERE datname = current_database())',
      )).isEmpty) {
        if (waited.elapsed > const Duration(seconds: 10)) {
          fail('The request does not take the lock of the user');
        }
      }

      for (final sql in change) {
        await tx.execute(sql);
      }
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

Matcher isError(int status, String code, [Object params = anything]) =>
    isA<Reply>()
        .having((reply) => reply.status, 'status', status)
        .having((reply) => reply.json?['code'], 'code', code)
        .having((reply) => reply.json?['params'], 'params', params);
