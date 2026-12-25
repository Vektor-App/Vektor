import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart' show Assignment;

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

typedef StoredTransaction = ({
  String accountId,
  int amount,

  /// Null for a line of a statement.
  DateTime? occurredAt,
  bool isManual,
  bool isPosted,
  String kind,
  Object? assignment,

  /// A side of a transfer, merged into another one or with others in it.
  bool isJoined,
});

/// Null if the user has no such transaction or has deleted it.
Future<StoredTransaction?> findTransaction(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT account_id::text, amount, occurred_at, source = 'manual',
      status = 'posted', kind, assignment,
      transfer_id IS NOT NULL OR merged_into IS NOT NULL OR EXISTS (
        SELECT 1 FROM transactions
        WHERE user_id = $1::uuid AND merged_into = $2::uuid
      )
    FROM transactions
    WHERE user_id = $1::uuid AND id = $2::uuid AND deleted_at IS NULL
    ''',
    [db.userId.value, id],
  );
  final row = rows.firstOrNull;

  return row == null
      ? null
      : (
          accountId: row[0]! as String,
          amount: row[1]! as int,
          occurredAt: row[2] as DateTime?,
          isManual: row[3]! as bool,
          isPosted: row[4]! as bool,
          kind: row[5]! as String,
          assignment: row[6],
          isJoined: row[7]! as bool,
        );
}

Future<void> updateTransaction(
  ScopedDb db,
  String id, {
  required String accountId,
  required int amount,
  required DateTime occurredAt,
  required String occurredOn,
}) async {
  await db.query(
    r'''
    UPDATE transactions SET account_id = $3::uuid, amount = $4,
      occurred_at = $5, occurred_on = $6::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      accountId,
      TypedValue(Type.bigInteger, amount),
      occurredAt,
      occurredOn,
    ],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// The row stays: the history refers to it.
Future<void> deleteTransaction(
  ScopedDb db,
  String id, {
  required DateTime at,
}) async {
  await db.query(
    r'''
    UPDATE transactions SET deleted_at = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, at],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// "Was → became" of one [field].
Future<void> insertTransactionHistory(
  ScopedDb db, {
  required String id,
  required String transactionId,
  required DateTime at,
  required String field,
  required Object? was,
  required Object? became,
}) async {
  await db.query(
    r'''
    INSERT INTO transaction_history
      (user_id, id, transaction_id, at, field, was, became)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7)
    ''',
    [
      db.userId.value,
      id,
      transactionId,
      at,
      field,
      TypedValue(Type.jsonb, was),
      TypedValue(Type.jsonb, became),
    ],
  );
  await db.record(Entity.transactionHistory, id, ChangeOp.upsert);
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
  if (remaining == 0) await resolveReviewItems(db, transactionId);
}

/// What waits because of the transaction leaves the queue.
Future<void> resolveReviewItems(ScopedDb db, String transactionId) async {
  final items = await db.query(
    r'''
    UPDATE review_items SET status = 'resolved'
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND status = 'waiting'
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

/// The item of a large transaction or of a difference. Null if the user has no
/// such one.
Future<({String status, String transactionId})?> findReviewItem(
  ScopedDb db,
  String id,
) async {
  final rows = await db.query(
    r'''
    SELECT status, transaction_id::text FROM review_items
    WHERE user_id = $1::uuid AND id = $2::uuid
      AND kind IN ('large', 'discrepancy')
    ''',
    [db.userId.value, id],
  );
  final row = rows.firstOrNull;

  return row == null
      ? null
      : (status: row[0]! as String, transactionId: row[1]! as String);
}

/// Whether the transaction waits for the user to say what it was, or, with
/// another [status], whether the user has said it there.
Future<bool> isInReview(
  ScopedDb db,
  String transactionId, {
  String status = 'waiting',
}) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM review_items
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND kind IN ('large', 'discrepancy') AND status = $3
    ''',
    [db.userId.value, transactionId, status],
  );

  return rows.isNotEmpty;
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

Future<Assignment?> findAssignment(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT assignment FROM transactions
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, transactionId],
  );

  return _assignmentIn(rows.firstOrNull?.single);
}

/// The one before the last change. Null also when there was none.
Future<Assignment?> findPreviousAssignment(
  ScopedDb db,
  String transactionId,
) async {
  final rows = await db.query(
    r'''
    SELECT was FROM transaction_history
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND field = 'assignment'
    ORDER BY rev DESC LIMIT 1
    ''',
    [db.userId.value, transactionId],
  );

  return _assignmentIn(rows.firstOrNull?.single);
}

Assignment? _assignmentIn(Object? json) =>
    json == null ? null : Assignment.fromJson(json);

/// Only for `AssignmentService`, which also writes the history. Takes the
/// transaction out of the "review" queue.
/// Without [assignment] it is undone: what waited there waits again.
Future<void> setAssignment(
  ScopedDb db,
  String transactionId,
  Assignment? assignment,
) async {
  final isUndone = assignment == null;

  await db.query(
    r'''
    UPDATE transactions SET assignment = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      transactionId,
      TypedValue(Type.jsonb, assignment?.toJson()),
    ],
  );
  await db.record(Entity.transactions, transactionId, ChangeOp.upsert);

  final items = await db.query(
    r'''
    UPDATE review_items SET status = $4
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND kind IN ('large', 'discrepancy') AND status = $3
    RETURNING id::text
    ''',
    [
      db.userId.value,
      transactionId,
      isUndone ? 'reviewed' : 'waiting',
      isUndone ? 'waiting' : 'reviewed',
    ],
  );

  for (final item in items) {
    await db.record(
      Entity.reviewItems,
      item.single! as String,
      ChangeOp.upsert,
    );
  }
}
