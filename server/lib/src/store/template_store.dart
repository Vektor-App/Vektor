import 'package:postgres/postgres.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// With [kind] only one of this kind.
Future<bool> hasTemplate(ScopedDb db, String id, {String? kind}) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM templates
    WHERE user_id = $1::uuid AND id = $2::uuid AND kind = coalesce($3, kind)
    ''',
    [db.userId.value, id, kind],
  );

  return rows.isNotEmpty;
}

/// Adds the template or replaces the content of the one with this [id].
Future<void> saveTemplate(
  ScopedDb db,
  String id, {
  required Map<String, Object?> body,
}) async {
  await db.query(
    r'''
    INSERT INTO templates AS t (user_id, id, kind, body, version)
    VALUES ($1::uuid, $2::uuid, $3, $4, 1)
    ON CONFLICT (user_id, id) DO UPDATE
      SET kind = excluded.kind, body = excluded.body, version = t.version + 1
    ''',
    [db.userId.value, id, body['kind'], TypedValue(Type.jsonb, body)],
  );
  await db.record(Entity.templates, id, ChangeOp.upsert);
}

Future<void> deleteTemplate(ScopedDb db, String id) async {
  await db.query(
    r'DELETE FROM templates WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );
  await db.record(Entity.templates, id, ChangeOp.delete);
}
