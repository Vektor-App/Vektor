import 'package:postgres/postgres.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// PostgreSQL also lists names of its own system, such as `localtime` and
/// `posix/Europe/Berlin`; a client knows only the IANA ones.
Future<bool> isTimeZone(ScopedDb db, String name) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM pg_timezone_names
    WHERE name = $1 AND (name = 'UTC' OR split_part(name, '/', 1) IN (
      'Africa', 'America', 'Antarctica', 'Arctic', 'Asia', 'Atlantic',
      'Australia', 'Etc', 'Europe', 'Indian', 'Pacific'
    ))
    ''',
    [name],
  );

  return rows.isNotEmpty;
}

/// A null value does not change.
Future<void> updateSettings(
  ScopedDb db, {
  String? language,
  String? timeZone,
  List<String>? modules,
  String? setupStep,
}) async {
  await db.query(
    r'''
    UPDATE users SET
      language = coalesce($2, language),
      time_zone = coalesce($3, time_zone),
      modules = coalesce($4, modules),
      setup_step = coalesce($5, setup_step)
    WHERE id = $1::uuid
    ''',
    [
      db.userId.value,
      TypedValue(Type.text, language),
      TypedValue(Type.text, timeZone),
      TypedValue(Type.textArray, modules),
      TypedValue(Type.text, setupStep),
    ],
  );
  await db.record(Entity.users, db.userId.value, ChangeOp.upsert);
}
