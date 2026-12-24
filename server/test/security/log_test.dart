import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/http/request_log.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';
import '../support/database_proxy.dart';
import '../support/server_process.dart';
import '../support/test_database.dart';

const _secret = 'made-up-secret';

void main() {
  late FakeClock clock;
  late StringBuffer output;
  late Log log;

  setUp(() {
    clock = FakeClock(DateTime.utc(2026, 12, 24));
    output = StringBuffer();
    log = Log(clock, output);
  });

  Future<int> post(Handler handler) async {
    final server = await shelf_io.serve(handler, '127.0.0.1', 0);
    addTearDown(server.close);

    final response = await http.post(
      Uri.parse('http://127.0.0.1:${server.port}/v1/commands?q=$_secret'),
      headers: {'authorization': 'Bearer $_secret'},
      body: '{"password":"$_secret"}',
    );
    expect(response.body, isNot(contains(_secret)));

    return response.statusCode;
  }

  test('test_request_log_has_no_body', () async {
    final server = await AuthHarness.start();
    final api = HttpApi(
      checkDatabase: () async {},
      auth: server.auth,
      commands: testCommandService(server.db, clock),
      sync: SyncStore(server.db),
      revs: server.revs,
      clock: clock,
      log: log,
    );

    expect(await post(api.handler), 401);
    expect(
      output.toString(),
      '2026-12-24T00:00:00.000Z info POST /v1/commands 401 0ms user=-\n',
    );
  });

  test('test_request_log_has_no_body: a handler throws', () async {
    final handler = requestLog(clock, log)(
      (request) async => throw StateError(await request.readAsString()),
    );

    expect(await post(handler), 500);
    expect(
      output.toString(),
      '2026-12-24T00:00:00.000Z error POST /v1/commands: StateError\n'
      '2026-12-24T00:00:00.000Z info POST /v1/commands 500 0ms user=-\n',
    );
  });

  test('test_error_log_redacts_db_url', () async {
    await ServerProcess.build();
    final proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.drop);
    addTearDown(proxy.close);
    final url = Uri.parse(proxy.url).replace(userInfo: 'vektor:$_secret');

    final server = await ServerProcess.start('$url');

    expect(await server.exitCode, 1);
    expect(server.output, contains('postgres://vektor:***@127.0.0.1:'));
    expect(server.output, isNot(contains(_secret)));
  });

  test('test_error_log_redacts_db_url: a URL that cannot be parsed', () async {
    await ServerProcess.build();

    final server = await ServerProcess.start('postgres://u:$_secret/1@db:x/v');

    expect(await server.exitCode, 1);
    expect(server.output, contains('FormatException'));
    expect(server.output, isNot(contains(_secret)));
  });

  test('test_error_log_redacts_db_url: no detail of PostgreSQL', () async {
    final db = Db(testDatabaseUrl());
    addTearDown(db.close);
    await resetDatabase(db);
    final directory = Directory.systemTemp.createTempSync('vektor_migrations');
    addTearDown(() => directory.deleteSync(recursive: true));
    // The detail of a unique violation repeats the value.
    File('${directory.path}/001_duplicate.sql').writeAsStringSync('''
      CREATE TABLE logins (login text PRIMARY KEY);
      INSERT INTO logins VALUES ('$_secret'), ('$_secret');
    ''');

    try {
      await Migrator(db, directory, log).run();
      fail('The migration must fail');
    } on DbException catch (e) {
      log.error('start', e);
    }

    expect(output.toString(), endsWith('error start: DbException 23505\n'));
    expect(output.toString(), isNot(contains(_secret)));
  });
}
