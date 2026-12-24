import 'dart:convert';
import 'dart:io';

import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/change_log.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';

import 'test_database.dart';

/// Prepares data for the e2e tests of the app, which have no access to the
/// database. `tool/with_server.sh` starts it next to the server under test.
/// Anybody who reaches it can create users, so it is on this computer only and
/// never in the image.
///
/// `POST /users {"login": …}` → `{"temporaryPassword": …}`
/// `POST /reserve-entries {"login": …, "amount": …}`: the reserve is empty and
/// gets the amount in minor units.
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
    if (request.method != 'POST') return Response.notFound(null);

    final body = jsonDecode(await request.readAsString()) as Map;

    switch (request.url.path) {
      case 'users':
        final password = await auth.createUser(body['login'] as String);

        return Response.ok(jsonEncode({'temporaryPassword': password}));
      case 'reserve-entries':
        await _addReserveEntry(
          db,
          random.uuid(),
          body['login'] as String,
          body['amount'] as int,
        );

        return Response.ok(null);
      default:
        return Response.notFound(null);
    }
  }

  final server = await shelf_io.serve(handle, InternetAddress.loopbackIPv4, 0);
  stdout.writeln('listening on port ${server.port}');

  await ProcessSignal.sigterm.watch().first;
  await server.close(force: true);
  await db.close();
  // The signal is still being listened to.
  exit(0);
}

/// Only the closing of a period makes one, and that comes with phase 41.
Future<void> _addReserveEntry(Db db, String id, String login, int amount) =>
    db.transaction((tx) async {
      final users = await tx.execute(
        r'''
        INSERT INTO reserve_entries (user_id, id, kind, amount, was, became, at)
        SELECT id, $2::uuid, 'replenish', $3, 0, $3, now() FROM users
        WHERE login = $1
        RETURNING user_id::text
        ''',
        parameters: [login, id, amount],
      );
      await ChangeLog.record(
        tx,
        [UserId(users.single.single! as String)],
        Entity.reserveEntries,
        id,
        ChangeOp.upsert,
      );
    });
