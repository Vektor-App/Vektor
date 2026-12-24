import 'package:postgres/postgres.dart';

import 'change_log.dart';
import 'scoped_db.dart';

Future<String?> findTransactionBySource(ScopedDb db, String sourceRef) async {
  final rows = await db.query(
    r'''
    SELECT id::text FROM transactions
    WHERE user_id = $1::uuid AND source_ref = $2::uuid
    ''',
    [db.userId.value, sourceRef],
  );

  return rows.firstOrNull?.single as String?;
}

/// With [discrepancyOf], the snapshot it was found by, nothing of [amount] is
/// explained yet.
Future<void> insertTransaction(
  ScopedDb db, {
  required String id,
  required String accountId,
  required int amount,
  required DateTime occurredAt,
  required String occurredOn,
  required String source,
  String? sourceRef,
  required String kind,
  String? discrepancyOf,
}) async {
  await db.query(
    r'''
    INSERT INTO transactions (user_id, id, account_id, amount, occurred_at,
      occurred_on, source, source_ref, status, kind, discrepancy_of_snapshot,
      remaining)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6::text::date, $7, $8::uuid,
      'posted', $9, $10::uuid, CASE WHEN $10::uuid IS NOT NULL THEN $4 END)
    ''',
    [
      db.userId.value,
      id,
      accountId,
      TypedValue(Type.bigInteger, amount),
      occurredAt,
      occurredOn,
      source,
      sourceRef,
      kind,
      discrepancyOf,
    ],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// An item that waits for the user to say what the transaction was.
Future<void> insertReviewItem(
  ScopedDb db, {
  required String id,
  required String kind,
  required String transactionId,
}) async {
  await db.query(
    r'''
    INSERT INTO review_items (user_id, id, kind, status, transaction_id)
    VALUES ($1::uuid, $2::uuid, $3, 'waiting', $4::uuid)
    ''',
    [db.userId.value, id, kind, transactionId],
  );
  await db.record(Entity.reviewItems, id, ChangeOp.upsert);
}

/// Sets what is left of the discrepancy [transactionId]. At 0 its review item
/// leaves the queue.
Future<void> setRemaining(
  ScopedDb db,
  String transactionId,
  int remaining,
) async {
  await db.query(
    r'''
    UPDATE transactions SET remaining = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, transactionId, remaining],
  );
  await db.record(Entity.transactions, transactionId, ChangeOp.upsert);
  if (remaining != 0) return;

  final items = await db.query(
    r'''
    UPDATE review_items SET status = 'resolved'
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND kind = 'discrepancy' AND status = 'waiting'
    RETURNING id::text
    ''',
    [db.userId.value, transactionId],
  );

  for (final item in items) {
    await db.record(
      Entity.reviewItems,
      item.single! as String,
      ChangeOp.upsert,
    );
  }
}

/// Null if the user has no such unrecognized notification.
Future<String?> findUnrecognizedStatus(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT status FROM review_items
    WHERE user_id = $1::uuid AND id = $2::uuid AND kind = 'unrecognized'
    ''',
    [db.userId.value, id],
  );

  return rows.firstOrNull?.single as String?;
}

Future<void> setReviewed(ScopedDb db, String id) async {
  await db.query(
    r'''
    UPDATE review_items SET status = 'reviewed'
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  await db.record(Entity.reviewItems, id, ChangeOp.upsert);
}
