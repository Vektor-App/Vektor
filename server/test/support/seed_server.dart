import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';

import 'test_database.dart';

/// Prepares data for the e2e tests of the app, which have no access to the
/// database. `tool/with_server.sh` starts it next to the server under test.
/// Anybody who reaches it can create users, so it is on this computer only and
/// never in the image.
///
/// `POST /users {"login": …}` → `{"temporaryPassword": …}`
Future<void> main() async {
  final db = Db(testDatabaseUrl());
  final random = SecureRandomSource();
  final auth = AuthService(
    AuthStore(db, RevNotifier()),
    PasswordHasher(random),
    const SystemClock(),
    random,
  );

  Future<Response> handle(Request request) async {
    if (request.method != 'POST' || request.url.path != 'users') {
      return Response.notFound(null);
    }

    final body = jsonDecode(await request.readAsString()) as Map;
    final password = await auth.createUser(body['login'] as String);

    return Response.ok(jsonEncode({'temporaryPassword': password}));
  }

  final server = await shelf_io.serve(handle, InternetAddress.loopbackIPv4, 0);
  stdout.writeln('listening on port ${server.port}');

  await ProcessSignal.sigterm.watch().first;
  await server.close(force: true);
  await db.close();
  // The signal is still being listened to.
  exit(0);
}
