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
    await Future.any([Migrator(db, migrations, log).run(), stop]);

    if (!isStopping) {
      final web = Directory.fromUri(Platform.script.resolve('../web'));
      final hasWeb = web.existsSync();
      if (!hasWeb) log.info('no web build, only the API is served');

      final random = SecureRandomSource();
      final revs = RevNotifier();
      final api = HttpApi(
        checkDatabase: db.ping,
        auth: AuthService(
          AuthStore(db, revs),
          PasswordHasher(random),
          clock,
          random,
        ),
        commands: CommandService(CommandStore(db, revs), clock),
        clock: clock,
        log: log,
        web: hasWeb ? web : null,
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

      await stop;
      await _close(server);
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
/// [HttpServer.close] does not wait for them itself.
Future<void> _close(HttpServer server) async {
  await server.close();
  final waited = Stopwatch()..start();

  while (server.connectionsInfo().total > 0 &&
      waited.elapsed < httpStopTimeout) {
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }

  await server.close(force: true);
}
