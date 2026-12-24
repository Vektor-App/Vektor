import 'dart:async';
import 'dart:io';

import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/commands/command_service.dart';
import 'package:vektor_server/src/http/http_api.dart';
import 'package:vektor_server/src/http/security_headers.dart';
import 'package:vektor_server/src/limits.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/command_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/migrator.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';
import 'package:vektor_server/src/store/sync_store.dart';

void main() {
  const clock = SystemClock();
  final log = Log(clock, stdout);

  // Without the zone, Dart and shelf print an uncaught error with its text.
  runZonedGuarded(
    () => _run(clock, log),
    (error, _) => log.error('uncaught', error),
  );
}

Future<void> _run(Clock clock, Log log) async {
  final databaseUrl = Platform.environment['DATABASE_URL'] ?? '';
  final port = int.tryParse(Platform.environment['VEKTOR_HTTP_PORT'] ?? '8080');

  if (databaseUrl.isEmpty || port == null) {
    log.info('DATABASE_URL and a numeric VEKTOR_HTTP_PORT are required');
    exitCode = 1;
    return;
  }

  final proxy = Platform.environment['VEKTOR_TRUSTED_PROXY'] ?? '';
  final trustedProxy = InternetAddress.tryParse(proxy);

  if (proxy.isNotEmpty && trustedProxy == null) {
    log.info('VEKTOR_TRUSTED_PROXY must be an IP address');
    exitCode = 1;
    return;
  }

  // From here on SIGTERM ends the server in order, also during the start.
  var isStopping = false;
  final stop = ProcessSignal.sigterm.watch().first.then((_) {
    isStopping = true;
    log.info('stopping');
  });
  Db? db;

  try {
    db = Db(databaseUrl);
    // bin/server, migrations/ and web/ lie side by side in the image,
    // build/server and migrations/ in the sources.
    final migrations = Directory.fromUri(
      Platform.script.resolve('../migrations'),
    );
    final random = SecureRandomSource();
    final revs = RevNotifier();
    final auth = AuthService(
      AuthStore(db, revs),
      PasswordHasher(random),
      clock,
      random,
    );

    // Old rows are no reason to stop: the next purge deletes them.
    Future<void> purge() async {
      try {
        await auth.purge();
      } catch (e) {
        log.error('purge', e);
      }
    }

    await Future.any([
      Migrator(db, migrations, log).run().then((_) => purge()),
      stop,
    ]);

    if (!isStopping) {
      final web = Directory.fromUri(Platform.script.resolve('../web'));
      final hasWeb = web.existsSync();
      if (!hasWeb) log.info('no web build, only the API is served');

      final api = HttpApi(
        checkDatabase: db.ping,
        auth: auth,
        commands: CommandService(CommandStore(db, revs), clock, random),
        sync: SyncStore(db),
        revs: revs,
        clock: clock,
        log: log,
        web: hasWeb ? web : null,
        trustedProxy: trustedProxy,
      );
      final server = await shelf_io.serve(
        api.handler,
        InternetAddress.anyIPv4,
        port,
        poweredByHeader: null,
      );
      // For requests shelf answers itself, before they reach the handler.
      ({
        ...securityHeaders,
        'cache-control': 'no-store',
      }).forEach(server.defaultResponseHeaders.set);
      log.info('listening on port ${server.port}');

      final purges = Timer.periodic(purgeInterval, (_) => purge());

      await stop;
      purges.cancel();
      await _close(server, revs);
    }
  } catch (e) {
    log.error('server', e);
    exitCode = 1;
  }

  await db?.close().timeout(databaseStopTimeout, onTimeout: () {});
  await stdout.flush();
  // The wait for the database or a hung connection may still be running.
  exit(exitCode);
}

/// Lets open requests finish within [httpStopTimeout], then cuts them:
/// [HttpServer.close] does not wait for them itself. Those that wait for changes
/// are answered at once.
Future<void> _close(HttpServer server, RevNotifier revs) async {
  await server.close();
  await revs.close();
  final waited = Stopwatch()..start();

  while (server.connectionsInfo().total > 0 &&
      waited.elapsed < httpStopTimeout) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  await server.close(force: true);
}
