import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// Opens the initial period, which has no payout.
Future<void> insertInitialPeriod(
  ScopedDb db, {
  required String id,
  required LocalDate start,
  required LocalDate? nextExpected,
}) async {
  await db.query(
    r'''
    INSERT INTO periods (user_id, id, kind, status, start_date,
      next_expected_date)
    VALUES ($1::uuid, $2::uuid, 'initial', 'open', $3::text::date,
      $4::text::date)
    ''',
    [db.userId.value, id, '$start', nextExpected?.toString()],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}

/// The date of the payout that will close the period, null without a schedule.
Future<void> setNextExpected(
  ScopedDb db,
  String periodId,
  LocalDate? date,
) async {
  await db.query(
    r'''
    UPDATE periods SET next_expected_date = $3::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, periodId, date?.toString()],
  );
  await db.record(Entity.periods, periodId, ChangeOp.upsert);
}

/// Sets the mark of the item on [occurrence]: there is one for each date.
/// Without [periodId] the period of the item is not open yet.
Future<void> setItemMark(
  ScopedDb db, {
  required String id,
  required String itemId,
  required LocalDate occurrence,
  required String? periodId,
  required String mark,
  required String? transactionId,
}) async {
  final rows = await db.query(
    r'''
    INSERT INTO item_marks (user_id, id, item_id, occurrence, period_id, mark,
      transaction_id)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4::text::date, $5::uuid, $6,
      $7::uuid)
    ON CONFLICT (user_id, item_id, occurrence) DO UPDATE
      SET period_id = excluded.period_id, mark = excluded.mark,
        transaction_id = excluded.transaction_id
    RETURNING id::text
    ''',
    [db.userId.value, id, itemId, '$occurrence', periodId, mark, transactionId],
  );
  await db.record(
    Entity.itemMarks,
    rows.single.single! as String,
    ChangeOp.upsert,
  );
}

/// The payment that was paid with the transaction is not paid any more.
Future<void> deleteItemMarkOf(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    DELETE FROM item_marks
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
    RETURNING id::text
    ''',
    [db.userId.value, transactionId],
  );

  for (final row in rows) {
    await db.record(Entity.itemMarks, row.single! as String, ChangeOp.delete);
  }
}

Future<void> deleteItemMark(
  ScopedDb db,
  String itemId,
  LocalDate occurrence,
) async {
  final rows = await db.query(
    r'''
    DELETE FROM item_marks
    WHERE user_id = $1::uuid AND item_id = $2::uuid
      AND occurrence = $3::text::date
    RETURNING id::text
    ''',
    [db.userId.value, itemId, '$occurrence'],
  );
  await db.record(
    Entity.itemMarks,
    rows.single.single! as String,
    ChangeOp.delete,
  );
}
