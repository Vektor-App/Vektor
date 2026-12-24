import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_server/src/store/db.dart';

import '../support/admin_process.dart';
import '../support/auth_harness.dart';
import '../support/server_process.dart';
import '../support/test_database.dart';

final _temporaryPassword = RegExp(
  r'^Temporary password for anna, valid for 72 hours: (\w{16})\n$',
);

void main() {
  late Db db;
  late ServerProcess server;
  late Uri url;

  setUpAll(() async {
    await ServerProcess.build();
    await AdminProcess.build();
  });

  setUp(() async {
    db = Db(testDatabaseUrl());
    addTearDown(db.close);
    await resetDatabase(db);
    server = await ServerProcess.start(testDatabaseUrl());
    url = await server.url;
  });

  Future<AdminResult> admin(List<String> args) =>
      AdminProcess.run(testDatabaseUrl(), args);

  Future<Reply> post(String path, Object? body, [String? token]) async {
    final response = await http.post(
      url.resolve(path),
      headers: {if (token != null) 'authorization': 'Bearer $token'},
      body: jsonEncode(body),
    );

    return (
      status: response.statusCode,
      json: response.body.isEmpty
          ? null
          : jsonDecode(response.body) as Map<String, Object?>,
    );
  }

  Future<Reply> login(String password) => post('/v1/auth/login', {
    'login': 'anna',
    'password': password,
    'deviceId': deviceA,
    'deviceName': 'Phone',
  });

  Future<List<List<Object?>>> rows(String sql) =>
      db.transaction((tx) => tx.execute(sql));

  test('S-29: administrator creates a user and resets a password', () async {
    // A password cannot be an argument, and is not repeated.
    final refused = await admin(['create-user', 'anna', 'made-up-secret']);
    expect(refused.exitCode, 1);
    expect(refused.err, startsWith('Usage:'));
    expect(refused.err, isNot(contains('made-up-secret')));

    final created = await admin(['create-user', 'anna']);
    expect(created.exitCode, 0);
    expect(created.err, isEmpty);
    final temporary = _temporaryPassword.firstMatch(created.out)![1]!;

    final listed = await admin(['list-users']);
    expect(listed.out, 'anna\tnever\n');

    final first = await login(temporary);
    expect(first.status, 200);
    expect(first.json!['mustChangePassword'], true);
    final token = first.json!['token']! as String;
    expect(
      await post('/v1/commands', {}, token),
      isError(403, 'passwordChangeRequired'),
    );
    final changed = await post('/v1/auth/password', {
      'current': temporary,
      'next': 'correct horse',
    }, token);
    expect(changed.status, 204);

    // The command may run on the other side of midnight.
    final dates = [_today()];
    final after = await admin(['list-users']);
    dates.add(_today());
    expect(after.out, isIn([for (final date in dates) 'anna\t$date\n']));

    final reset = await admin(['reset-password', 'anna']);
    expect(reset.exitCode, 0);
    final second = _temporaryPassword.firstMatch(reset.out)![1]!;
    expect(second, isNot(temporary));
    expect(
      await post('/v1/auth/logout', null, token),
      isError(401, 'sessionTerminated'),
    );
    expect(await login('correct horse'), isError(401, 'wrongCredentials'));
    expect((await login(second)).json!['mustChangePassword'], true);

    final events = await rows(
      "SELECT login FROM auth_events WHERE kind = 'user_created'",
    );
    expect(events, [
      ['anna'],
    ]);

    for (final secret in [temporary, second, 'correct horse', token]) {
      expect(server.output, isNot(contains(secret)));
    }
  });

  test('S-29a: reset for a missing login', () async {
    expect(await admin(['reset-password', 'anna']), (
      exitCode: 1,
      out: '',
      err: 'user not found\n',
    ));
  });

  test('S-29b: login already exists', () async {
    final created = await admin(['create-user', 'anna']);
    final before = await rows('SELECT users::text FROM users');

    expect(await admin(['create-user', 'anna']), (
      exitCode: 1,
      out: '',
      err: 'login already exists\n',
    ));

    expect(await rows('SELECT users::text FROM users'), before);
    final temporary = _temporaryPassword.firstMatch(created.out)![1]!;
    expect((await login(temporary)).status, 200);
  });

  test('vektor-admin without the database prints no URL', () async {
    final result = await AdminProcess.run(
      'postgres://vektor:made-up-secret@127.0.0.1:1/vektor_test',
      ['list-users'],
    );

    expect(result.exitCode, 1);
    expect(result.err, contains('error vektor-admin: SocketException'));
    expect(result.err, isNot(contains('made-up-secret')));
  });
}

String _today() => DateTime.timestamp().toIso8601String().substring(0, 10);
