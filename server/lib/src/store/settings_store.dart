import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart' show Module;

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

/// The settings that limit what a command may do. Currencies are ISO codes.
typedef Settings = ({
  String? primaryCurrency,
  String? secondCurrency,
  int? thresholdPrimary,
  int? thresholdSecond,
  bool hasSecondCurrency,
  bool hasDebts,
  Set<Module> modules,
  String setupStep,
});

Future<Settings> loadSettings(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT primary_currency, second_currency, threshold_primary,
      threshold_second, 'secondCurrency' = ANY(modules), setup_step,
      'debts' = ANY(modules), modules
    FROM users WHERE id = $1::uuid
    ''',
    [db.userId.value],
  );
  final row = rows.single;

  return (
    primaryCurrency: row[0] as String?,
    secondCurrency: row[1] as String?,
    thresholdPrimary: row[2] as int?,
    thresholdSecond: row[3] as int?,
    hasSecondCurrency: row[4]! as bool,
    setupStep: row[5]! as String,
    hasDebts: row[6]! as bool,
    modules: {
      for (final name in row[7]! as List<Object?>)
        Module.values.byName(name! as String),
    },
  );
}

/// A null value does not change.
Future<void> updateSettings(
  ScopedDb db, {
  String? language,
  String? timeZone,
  String? primaryCurrency,
  String? secondCurrency,
  int? thresholdPrimary,
  int? thresholdSecond,
  List<String>? modules,
  String? setupStep,
}) async {
  await db.query(
    r'''
    UPDATE users SET
      language = coalesce($2, language),
      time_zone = coalesce($3, time_zone),
      modules = coalesce($4, modules),
      setup_step = coalesce($5, setup_step),
      primary_currency = coalesce($6, primary_currency),
      second_currency = coalesce($7, second_currency),
      threshold_primary = coalesce($8, threshold_primary),
      threshold_second = coalesce($9, threshold_second)
    WHERE id = $1::uuid
    ''',
    [
      db.userId.value,
      TypedValue(Type.text, language),
      TypedValue(Type.text, timeZone),
      TypedValue(Type.textArray, modules),
      TypedValue(Type.text, setupStep),
      TypedValue(Type.text, primaryCurrency),
      TypedValue(Type.text, secondCurrency),
      TypedValue(Type.bigInteger, thresholdPrimary),
      TypedValue(Type.bigInteger, thresholdSecond),
    ],
  );
  await db.record(Entity.users, db.userId.value, ChangeOp.upsert);
}
