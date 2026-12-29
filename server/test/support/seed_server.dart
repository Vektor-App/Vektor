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
/// `POST /payouts {"login": …, "date": …}`: the payout of that day has come,
/// so the period from it is a regular one.
/// `POST /earlier-sign-ins {"login": …, "days": …}`: the user signed in and
/// chose the banking apps so many days earlier.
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
      case 'payouts':
        await _addPayout(
          db,
          random.uuid(),
          random.uuid(),
          body['login'] as String,
          LocalDate.parse(body['date'] as String),
        );

        return Response.ok(null);
      case 'earlier-sign-ins':
        await _moveSignIns(db, body['login'] as String, body['days'] as int);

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

/// A silent app needs it: the time before the sign-in is no silence.
Future<void> _moveSignIns(Db db, String login, int days) =>
    db.transaction((tx) async {
      for (final (table, column) in [
        ('sessions', 'created_at'),
        ('notification_sources', 'chosen_at'),
      ]) {
        await tx.execute(
          'UPDATE $table SET $column = $column - make_interval(days => \$2) '
          'WHERE user_id = (SELECT id FROM users WHERE login = \$1)',
          parameters: [login, days],
        );
      }
    });

/// Only a confirmed payout opens a regular period, and that comes later.
Future<void> _addPayout(
  Db db,
  String payoutId,
  String periodId,
  String login,
  LocalDate date,
) => db.transaction((tx) async {
  final closed = await tx.execute(
    r'''
    UPDATE periods SET start_date = LEAST(start_date, $2::text::date - 1),
      end_date = $2::text::date, status = 'closed', closed_at = now()
    WHERE status = 'open'
      AND user_id = (SELECT id FROM users WHERE login = $1)
    RETURNING user_id::text, id::text
    ''',
    parameters: [login, '$date'],
  );
  final [user as String, period as String] = closed.single;
  await tx.execute(
    r'''
    INSERT INTO payouts
      (user_id, id, expected_date, actual_date, amount, no_payout)
    VALUES ($1::uuid, $2::uuid, $3::text::date, $3::text::date, 1, false)
    ''',
    parameters: [user, payoutId, '$date'],
  );
  await tx.execute(
    r'''
    INSERT INTO periods (user_id, id, kind, status, start_date, payout_id)
    VALUES ($1::uuid, $2::uuid, 'regular', 'open', $3::text::date, $4::uuid)
    ''',
    parameters: [user, periodId, '$date', payoutId],
  );

  for (final (entity, id) in [
    (Entity.periods, period),
    (Entity.payouts, payoutId),
    (Entity.periods, periodId),
  ]) {
    await ChangeLog.record(tx, [UserId(user)], entity, id, ChangeOp.upsert);
  }
});
