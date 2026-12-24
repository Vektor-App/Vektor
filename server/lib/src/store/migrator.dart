import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:postgres/postgres.dart';

import '../limits.dart';
import '../log.dart';
import 'db.dart';

/// Applies the `NNN_name.sql` files of a directory (`docs/deploy.md` §3).
class Migrator {
  Migrator(this._db, this._directory, this._log);

  final Db _db;
  final Directory _directory;
  final Log _log;

  /// Waits for the database, then applies all pending migrations in one
  /// transaction. Applied migrations without a file are ignored, so the
  /// previous version starts after a rollback.
  Future<void> run() async {
    await _waitForDatabase();

    final files = [
      for (final file in _directory.listSync().whereType<File>())
        if (p.extension(file.path) == '.sql') file,
    ]..sort((a, b) => a.path.compareTo(b.path));

    await _db.transaction((tx) async {
      // Another server that starts at the same time waits here. Locks with two
      // keys are apart from the locks of users, which have one.
      await tx.execute('SELECT pg_advisory_xact_lock(0, 0)');
      await tx.execute(
        'CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY)',
      );
      final rows = await tx.execute('SELECT name FROM schema_migrations');
      final applied = {for (final row in rows) row.single};

      for (final file in files) {
        final name = p.basenameWithoutExtension(file.path);
        if (applied.contains(name)) continue;

        // The simple mode allows several statements in one file.
        await tx.execute(file.readAsStringSync(), queryMode: QueryMode.simple);
        await tx.execute(
          r'INSERT INTO schema_migrations (name) VALUES ($1)',
          parameters: [name],
        );
        _log.info('migration $name applied');
      }
    });
  }

  Future<void> _waitForDatabase() async {
    for (var attempt = 1; ; attempt++) {
      try {
        return await _db.ping();
      } catch (e) {
        _log.error(
          'database ${_db.redactedUrl}, attempt $attempt of $databaseAttempts',
          e,
        );
        if (attempt == databaseAttempts) rethrow;
      }

      await Future<void>.delayed(databaseRetryDelay);
    }
  }
}
