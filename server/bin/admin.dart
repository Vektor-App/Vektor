import 'dart:io';

import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/admin/admin_cli.dart';
import 'package:vektor_server/src/auth/auth_service.dart';
import 'package:vektor_server/src/auth/password_hasher.dart';
import 'package:vektor_server/src/log.dart';
import 'package:vektor_server/src/store/auth_store.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/rev_notifier.dart';

Future<void> main(List<String> args) async {
  const clock = SystemClock();
  final databaseUrl = Platform.environment['DATABASE_URL'] ?? '';

  if (databaseUrl.isEmpty) {
    stderr.writeln('DATABASE_URL is required');
    exitCode = 1;
    return;
  }

  Db? db;

  try {
    db = Db(databaseUrl);
    final random = SecureRandomSource();
    final auth = AuthService(
      // Not the one of the server: its devices see the change at their next
      // sync request.
      AuthStore(db, RevNotifier()),
      PasswordHasher(random),
      clock,
      random,
    );
    exitCode = await AdminCli(auth, stdout, stderr).run(args);
  } catch (e) {
    // Without the text of the error, as in the log of the server.
    Log(clock, stderr).error('vektor-admin', e);
    exitCode = 1;
  }

  await db?.close();
}
