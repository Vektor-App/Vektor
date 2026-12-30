import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// Deleted items count too: their versions stay.
Future<bool> hasPlanItems(ScopedDb db) async {
  final rows = await db.query(
    r'SELECT 1 FROM plan_items WHERE user_id = $1::uuid LIMIT 1',
    [db.userId.value],
  );

  return rows.isNotEmpty;
}

Future<void> insertPlanItem(
  ScopedDb db, {
  required String id,
  required String kind,
}) async {
  await db.query(
    r'''
    INSERT INTO plan_items (user_id, id, kind, status)
    VALUES ($1::uuid, $2::uuid, $3, 'active')
    ''',
    [db.userId.value, id, kind],
  );
  await db.record(Entity.planItems, id, ChangeOp.upsert);
}

Future<void> setPlanItemStatus(ScopedDb db, String id, String status) async {
  final rows = await db.query(
    r'''
    UPDATE plan_items SET status = $3
    WHERE user_id = $1::uuid AND id = $2::uuid AND status <> $3
    RETURNING 1
    ''',
    [db.userId.value, id, status],
  );

  if (rows.isNotEmpty) await db.record(Entity.planItems, id, ChangeOp.upsert);
}

/// It is in no calculation until it is restored.
Future<void> archivePlanItem(
  ScopedDb db,
  String id, {
  required DateTime at,
}) async {
  await db.query(
    r'''
    UPDATE plan_items SET status = 'archived', archived_at = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, at],
  );
  await db.record(Entity.planItems, id, ChangeOp.upsert);
}

Future<void> restorePlanItem(ScopedDb db, String id) async {
  await db.query(
    r'''
    UPDATE plan_items SET status = 'active', archived_at = NULL
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  await db.record(Entity.planItems, id, ChangeOp.upsert);
}

/// Adds the next version of the item. [was] and [data] are the content before
/// and after it on [effectiveFrom], null when there is none. [goalDates] is what
/// it does to the forecast of a goal or of the cushion.
Future<void> insertPlanVersion(
  ScopedDb db, {
  required String id,
  required String itemId,
  required String kind,
  required LocalDate effectiveFrom,
  String? reason,
  PlanItemData? was,
  PlanItemData? data,
  GoalDates? goalDates,
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO plan_versions (user_id, id, item_id, seq, kind, effective_from,
      reason, was, data, goal_dates, created_at)
    SELECT $1::uuid, $2::uuid, $3::uuid, coalesce(max(seq), 0) + 1, $4,
      $5::text::date, $6, $7, $8, $9, $10
    FROM plan_versions WHERE user_id = $1::uuid AND item_id = $3::uuid
    ''',
    [
      db.userId.value,
      id,
      itemId,
      kind,
      '$effectiveFrom',
      reason,
      TypedValue(Type.jsonb, was?.toJson()),
      TypedValue(Type.jsonb, data?.toJson()),
      TypedValue(Type.jsonb, goalDates?.toJson()),
      at,
    ],
  );
  await db.record(Entity.planVersions, id, ChangeOp.upsert);
}
