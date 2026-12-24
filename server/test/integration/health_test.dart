import 'dart:async';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:vektor_core/testing.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';
import '../support/database_proxy.dart';
import '../support/test_database.dart';

void main() {
  late DatabaseProxy proxy;
  late Db db;
  late FakeClock clock;
  late StringBuffer output;
  late Handler handler;

  setUp(() async {
    proxy = await DatabaseProxy.start(testDatabaseUrl(), ProxyMode.forward);
    db = Db(proxy.url);
    addTearDown(db.close);
    // Runs first: closing the pool waits for a connection that hangs.
    addTearDown(proxy.close);

    clock = FakeClock(DateTime.utc(2026, 12, 24));
    output = StringBuffer();
    handler = HttpApi(
      checkDatabase: db.ping,
      auth: testAuthService(db, clock),
      commands: testCommandService(db, clock),
      sync: SyncStore(db),
      revs: RevNotifier(),
      clock: clock,
      log: Log(clock, output),
    ).handler;
  });

  Future<(int, String)> health() async {
    final response = await handler(
      Request('GET', Uri.parse('http://localhost/health')),
    );
    expect(response.headers['content-type'], 'application/json');
    expect(response.headers['cache-control'], 'no-store');

    return (response.statusCode, await response.readAsString());
  }

  const up = (200, '{"status":"up"}');
  const down = (503, '{"status":"down"}');

  test('health follows the database, with the result cached for 5 s', () async {
    expect(await health(), up);

    proxy.mode = ProxyMode.drop;
    clock.advance(const Duration(milliseconds: 4999));
    expect(await health(), up);

    clock.advance(const Duration(milliseconds: 1));
    expect(await health(), down);
    expect(output.toString(), contains('error health check:'));

    proxy.mode = ProxyMode.forward;
    clock.advance(const Duration(seconds: 5));
    expect(await health(), up);
  });

  test('health is up during a long transaction', () async {
    final started = Completer<void>();
    final release = Completer<void>();
    final transaction = db.transaction((tx) async {
      await tx.execute('SELECT 1');
      started.complete();
      await release.future;
    });
    await started.future;

    final result = await health();
    release.complete();
    await transaction;

    expect(result, up);
  });

  test('health is down when the database does not answer in 2 s', () async {
    proxy.mode = ProxyMode.hang;
    final elapsed = Stopwatch()..start();

    expect(await health(), down);
    expect(elapsed.elapsed, lessThan(const Duration(seconds: 4)));
    expect(output.toString(), contains('TimeoutException'));
  });
}
