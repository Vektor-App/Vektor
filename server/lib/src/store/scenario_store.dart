import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// Whether there is one, on or off.
Future<bool> hasScenarios(ScopedDb db) async {
  final rows = await db.query(
    r'SELECT 1 FROM scenarios WHERE user_id = $1::uuid LIMIT 1',
    [db.userId.value],
  );

  return rows.isNotEmpty;
}

Future<int> countScenarios(ScopedDb db) async {
  final rows = await db.query(
    r'SELECT count(*) FROM scenarios WHERE user_id = $1::uuid',
    [db.userId.value],
  );

  return rows.single.single! as int;
}

/// Null if the user has no such scenario.
Future<({bool isEnabled, List<ScenarioChange> changes})?> findScenario(
  ScopedDb db,
  String id,
) async {
  final rows = await db.query(
    r'''
    SELECT enabled, changes FROM scenarios
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  if (rows.isEmpty) return null;

  final [isEnabled, changes] = rows.single;

  return (isEnabled: isEnabled! as bool, changes: readScenarioChanges(changes));
}

List<ScenarioChange> readScenarioChanges(Object? json) => [
  for (final change in json! as List<Object?>) ScenarioChange.fromJson(change),
];

/// Adds the scenario, which is off, or replaces the content of the one with this
/// [id].
Future<void> saveScenario(
  ScopedDb db,
  String id, {
  required String name,
  required List<ScenarioChange> changes,
}) async {
  await db.query(
    r'''
    INSERT INTO scenarios (user_id, id, name, enabled, changes)
    VALUES ($1::uuid, $2::uuid, $3, false, $4)
    ON CONFLICT (user_id, id) DO UPDATE
      SET name = excluded.name, changes = excluded.changes
    ''',
    [
      db.userId.value,
      id,
      name,
      TypedValue(Type.jsonb, [for (final change in changes) change.toJson()]),
    ],
  );
  await db.record(Entity.scenarios, id, ChangeOp.upsert);
}

/// False if the user has no such scenario.
Future<bool> setScenarioEnabled(
  ScopedDb db,
  String id, {
  required bool isEnabled,
}) async {
  final rows = await db.query(
    r'''
    UPDATE scenarios SET enabled = $3
    WHERE user_id = $1::uuid AND id = $2::uuid RETURNING 1
    ''',
    [db.userId.value, id, isEnabled],
  );
  if (rows.isEmpty) return false;

  await db.record(Entity.scenarios, id, ChangeOp.upsert);

  return true;
}

/// False if the user has no such scenario.
Future<bool> deleteScenario(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    DELETE FROM scenarios WHERE user_id = $1::uuid AND id = $2::uuid RETURNING 1
    ''',
    [db.userId.value, id],
  );
  if (rows.isEmpty) return false;

  await db.record(Entity.scenarios, id, ChangeOp.delete);

  return true;
}
