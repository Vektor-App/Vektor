import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/store/db.dart';

import '../support/auth_harness.dart';
import '../support/database_proxy.dart';
import '../support/server_process.dart';
import '../support/test_database.dart';

void main() {
  late Db db;

  setUpAll(ServerProcess.build);

  setUp(() async {
    db = Db(testDatabaseUrl());
    addTearDown(db.close);
    await resetDatabase(db);
  });

  test('S-29d: server starts while the database is down', () async {
    final proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.drop);
    addTearDown(proxy.close);

    final server = await ServerProcess.start(proxy.url);
    await server.waitFor(RegExp('attempt 1 of 3'));
    proxy.mode = ProxyMode.forward;

    final response = await http.get((await server.url).resolve('/health'));
    expect(response.statusCode, 200);
    expect(response.body, '{"status":"up"}');

    final migrations = await db.transaction(
      (tx) =>
          tx.execute("SELECT to_regclass('public.schema_migrations')::text"),
    );
    expect(migrations.single.single, 'schema_migrations');
  });

  test('server starts after a first attempt that hangs', () async {
    final proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.hang);
    addTearDown(proxy.close);

    final server = await ServerProcess.start(proxy.url);
    await server.waitFor(RegExp('attempt 1 of 3'));
    proxy.mode = ProxyMode.forward;

    final response = await http.get((await server.url).resolve('/health'));
    expect(response.statusCode, 200);
  });

  test('server stops with an error when the database stays down', () async {
    final proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.drop);
    addTearDown(proxy.close);

    final server = await ServerProcess.start(proxy.url);

    expect(await server.exitCode, 1);
    expect(server.output, contains('attempt 3 of 3'));
    expect(server.output, isNot(contains('listening')));
  });

  test('a request the server cannot parse has the security headers', () async {
    final server = await ServerProcess.start(testDatabaseUrl());

    // The path is not valid UTF-8, so it never reaches the handler.
    final response = await http.get((await server.url).replace(path: '/%FF'));

    expect(response.statusCode, 400);
    expect(
      response.headers,
      containsPair(
        'content-security-policy',
        startsWith("default-src 'none';"),
      ),
    );
    expect(response.headers, containsPair('cache-control', 'no-store'));
  });

  test('server purges old rows before it listens', () async {
    // The first start creates the tables.
    final first = await ServerProcess.start(testDatabaseUrl());
    await first.url;
    first.terminate();
    await first.exitCode;
    await db.transaction(
      (tx) => tx.execute(
        'INSERT INTO auth_events (at, kind, login) '
        "VALUES ('2020-01-01', 'login_failed', 'anna')",
      ),
    );

    final second = await ServerProcess.start(testDatabaseUrl());
    await second.url;

    final events = await db.transaction(
      (tx) => tx.execute('SELECT login FROM auth_events'),
    );
    expect(events, isEmpty);
  });

  test('server starts when the purge fails', () async {
    final first = await ServerProcess.start(testDatabaseUrl());
    await first.url;
    first.terminate();
    await first.exitCode;
    await db.transaction((tx) => tx.execute('DROP TABLE auth_events'));

    final second = await ServerProcess.start(testDatabaseUrl());

    final response = await http.get((await second.url).resolve('/health'));
    expect(response.statusCode, 200);
    expect(second.output, contains('error purge: DbException 42P01'));
  });

  test('server takes the client address from VEKTOR_TRUSTED_PROXY', () async {
    final server = await ServerProcess.start(
      testDatabaseUrl(),
      environment: {'VEKTOR_TRUSTED_PROXY': '127.0.0.1'},
    );
    final response = await http.post(
      (await server.url).resolve('/v1/auth/login'),
      headers: {'x-forwarded-for': '203.0.113.7'},
      body:
          '{"login": "anna", "password": "wrong horse", "deviceName": "Phone", '
          '"deviceId": "3f2504e0-4f89-41d3-9a0c-0305e82c3301"}',
    );
    expect(response.statusCode, 401);

    final events = await db.transaction(
      (tx) => tx.execute('SELECT ip FROM auth_events'),
    );
    expect(events.single.single, '203.0.113.7');
  });

  test('server does not start with a wrong VEKTOR_TRUSTED_PROXY', () async {
    final server = await ServerProcess.start(
      testDatabaseUrl(),
      environment: {'VEKTOR_TRUSTED_PROXY': 'nginx'},
    );

    expect(await server.exitCode, 1);
    expect(server.output, contains('VEKTOR_TRUSTED_PROXY'));
  });

  test('server stops cleanly on SIGTERM', () async {
    final server = await ServerProcess.start(testDatabaseUrl());
    final client = http.Client();
    addTearDown(client.close);
    // Leaves an idle keep-alive connection open.
    await client.get((await server.url).resolve('/health'));

    server.terminate();

    expect(await server.exitCode, 0);
  });

  test('server answers an open request before it stops', () async {
    final proxy = await DatabaseProxy.start(
      testDatabaseUrl(),
      ProxyMode.forward,
    );
    addTearDown(proxy.close);
    final server = await ServerProcess.start(proxy.url);
    final url = await server.url;

    // The check of a database that hangs takes 2 s.
    proxy.mode = ProxyMode.hang;
    final checkStarted = proxy.nextConnection;
    final response = http.get(url.resolve('/health'));
    await checkStarted;
    server.terminate();

    expect((await response).statusCode, 503);
    expect(await server.exitCode, 0);
  });

  test('server answers a waiting sync before it stops', () async {
    final server = await ServerProcess.start(testDatabaseUrl());
    final url = await server.url;
    final password = await testAuthService(
      db,
      const SystemClock(),
    ).createUser('anna');

    Future<http.Response> post(
      String path,
      Map<String, Object?> body, [
      String? token,
    ]) => http.post(
      url.resolve(path),
      headers: {if (token != null) 'authorization': 'Bearer $token'},
      body: jsonEncode(body),
    );
    final login = await post('/v1/auth/login', {
      'login': 'anna',
      'password': password,
      'deviceId': deviceA,
      'deviceName': 'Phone',
    });
    final token =
        (jsonDecode(login.body) as Map<String, Object?>)['token']! as String;
    await post('/v1/auth/password', {
      'current': password,
      'next': 'correct horse',
    }, token);

    // Stops the sync after it has begun to wait for changes.
    late Future<http.Response> response;
    await db.transaction((tx) async {
      final rev = await tx.execute('SELECT rev FROM users');
      await tx.execute('LOCK TABLE change_log IN ACCESS EXCLUSIVE MODE');
      response = http.get(
        url.resolve('/v1/sync?since=${rev.single.single}&wait=25'),
        headers: {'authorization': 'Bearer $token'},
      );
      await waitForLock(db);
      server.terminate();
      await server.waitFor(RegExp('stopping'));
    });

    expect((await response).statusCode, 200);
    expect(await server.exitCode, 0);
  });

  test('server stops on SIGTERM with an unfinished request', () async {
    final server = await ServerProcess.start(testDatabaseUrl());
    final url = await server.url;
    final socket = await Socket.connect(url.host, url.port);
    addTearDown(socket.destroy);
    // Announces a body that never comes.
    socket.write(
      'POST /v1/commands HTTP/1.1\r\n'
      'Host: localhost\r\nContent-Length: 10\r\n\r\n',
    );
    await socket.flush();
    await server.waitFor(RegExp('POST /v1/commands 401'));

    server.terminate();

    expect(await server.exitCode, 0);
  });

  test(
    'server stops on SIGTERM with an unfinished body over the limit',
    () async {
      final server = await ServerProcess.start(testDatabaseUrl());
      final url = await server.url;
      final socket = await Socket.connect(url.host, url.port);
      addTearDown(socket.destroy);
      socket.write(
        'POST /v1/auth/login HTTP/1.1\r\n'
        'Host: localhost\r\nContent-Length: ${3 * maxBodyBytes}\r\n\r\n',
      );
      // More than the buffers of the system hold, so the server has begun to
      // read when it is sent.
      socket.add(List.filled(2 * maxBodyBytes, 0x20));
      await socket.flush();

      final waited = Stopwatch()..start();
      server.terminate();

      expect(await server.exitCode, 0);
      expect(waited.elapsed, lessThan(httpStopTimeout + databaseStopTimeout));
    },
  );

  test('server stops cleanly on SIGTERM while it waits', () async {
    final proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.drop);
    addTearDown(proxy.close);
    final server = await ServerProcess.start(proxy.url);
    await server.waitFor(RegExp('attempt 1 of 3'));

    server.terminate();

    expect(await server.exitCode, 0);
    expect(server.output, contains('stopping'));
    expect(server.output, isNot(contains('attempt 2')));
  });
}
