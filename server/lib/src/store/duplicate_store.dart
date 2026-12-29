import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart' show Assignment;

import 'change_log.dart';
import 'scoped_db.dart';

/// What the user has said a transaction entered by hand was for.
typedef Purpose = ({Assignment assignment, String? otherAccountId});

/// A pair in the "review" queue: [laterId] may be the same as [firstId], which
/// counts.
typedef Duplicate = ({
  String id,
  String status,
  String laterId,
  String firstId,
  Purpose? purpose,
});

Future<void> insertDuplicate(
  ScopedDb db, {
  required String id,
  required String laterId,
  required String firstId,
  required Purpose? purpose,
}) async {
  await db.query(
    r'''
    INSERT INTO review_items (user_id, id, kind, status, transaction_id,
      other_transaction_id, purpose)
    VALUES ($1::uuid, $2::uuid, 'duplicate', 'waiting', $3::uuid, $4::uuid, $5)
    ''',
    [
      db.userId.value,
      id,
      laterId,
      firstId,
      TypedValue(
        Type.jsonb,
        purpose == null
            ? null
            : {
                'assignment': purpose.assignment.toJson(),
                'otherAccountId': ?purpose.otherAccountId,
              },
      ),
    ],
  );
  await db.record(Entity.reviewItems, id, ChangeOp.upsert);
}

/// Null if the user has no such pair.
Future<Duplicate?> findDuplicate(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT id::text, status, transaction_id::text, other_transaction_id::text,
      purpose
    FROM review_items
    WHERE user_id = $1::uuid AND id = $2::uuid AND kind = 'duplicate'
    ''',
    [db.userId.value, id],
  );

  return rows.map(_duplicate).firstOrNull;
}

/// The pairs with the transaction that wait for the user, the oldest first.
Future<List<Duplicate>> findWaitingDuplicates(
  ScopedDb db,
  String transactionId,
) async {
  final rows = await db.query(
    r'''
    SELECT id::text, status, transaction_id::text, other_transaction_id::text,
      purpose
    FROM review_items
    WHERE user_id = $1::uuid AND kind = 'duplicate' AND status = 'waiting'
      AND $2::uuid IN (transaction_id, other_transaction_id)
    ORDER BY rev
    ''',
    [db.userId.value, transactionId],
  );

  return rows.map(_duplicate).toList();
}

/// What the merge of [laterId] has done with the assignments: the purpose that
/// waited with it, whether [firstId] has got one from it, and whether that has
/// changed since. The changes of one command are up to the rev of its answer.
Future<({Purpose? purpose, bool isGiven, bool isChanged})> findMerge(
  ScopedDb db, {
  required String laterId,
  required String firstId,
}) async {
  final rows = await db.query(
    r'''
    WITH merge AS (
      SELECT i.purpose, i.rev, (
        SELECT min(rev) FROM applied_commands
        WHERE user_id = $1::uuid AND rev >= i.rev
      ) AS last_rev
      FROM review_items i
      WHERE i.user_id = $1::uuid AND i.transaction_id = $2::uuid
        AND i.kind = 'duplicate' AND i.status = 'reviewed'
      ORDER BY i.rev DESC LIMIT 1
    )
    SELECT purpose, coalesce(bool_or(h.rev <= last_rev), false),
      coalesce(bool_or(h.rev > last_rev), false)
    FROM merge LEFT JOIN transaction_history h
      ON h.user_id = $1::uuid AND h.transaction_id = $3::uuid
        AND h.field = 'assignment' AND h.rev > merge.rev
    GROUP BY purpose
    ''',
    [db.userId.value, laterId, firstId],
  );
  final row = rows.firstOrNull;

  return (
    purpose: _purpose(row?[0]),
    isGiven: row?[1] as bool? ?? false,
    isChanged: row?[2] as bool? ?? false,
  );
}

/// The transaction is there instead of [goneId]: the balances that had that one
/// in their calculation have this one in it.
Future<void> takePlace(ScopedDb db, String id, {required String goneId}) async {
  final params = [db.userId.value, id, goneId];
  await db.query(r'''
    INSERT INTO unseen_records
      (user_id, snapshot_id, transaction_id, instead_id)
    SELECT u.user_id, u.snapshot_id, t.id,
      CASE WHEN u.instead_id = u.transaction_id THEN t.id ELSE u.instead_id END
    FROM unseen_records u
    JOIN balance_snapshots s ON s.user_id = u.user_id AND s.id = u.snapshot_id
    JOIN transactions t ON t.user_id = u.user_id AND t.id = $2::uuid
    WHERE u.user_id = $1::uuid AND u.transaction_id = $3::uuid
      AND s.rev <= t.recorded_rev
    ON CONFLICT DO NOTHING
    ''', params);
  await db.query(r'''
    UPDATE transactions t SET recorded_rev = gone.recorded_rev
    FROM transactions gone
    WHERE t.user_id = $1::uuid AND t.id = $2::uuid
      AND gone.user_id = t.user_id AND gone.id = $3::uuid
      AND gone.recorded_rev < t.recorded_rev
    ''', params);
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

Duplicate _duplicate(ResultRow row) => (
  id: row[0]! as String,
  status: row[1]! as String,
  laterId: row[2]! as String,
  firstId: row[3]! as String,
  purpose: _purpose(row[4]),
);

Purpose? _purpose(Object? json) => json == null
    ? null
    : (
        assignment: Assignment.fromJson((json as Map)['assignment']),
        otherAccountId: json['otherAccountId'] as String?,
      );

/// The user called the two different.
Future<void> dismissPair(
  ScopedDb db,
  String a,
  String b, {
  required DateTime at,
}) => db.query(
  r'''
  INSERT INTO dismissed_pairs (user_id, tx_a, tx_b, at)
  VALUES ($1::uuid, $2::uuid, $3::uuid, $4)
  ON CONFLICT DO NOTHING
  ''',
  [db.userId.value, a, b, at],
);

/// Null when it counts on its own.
Future<String?> findMergedInto(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT merged_into::text FROM transactions
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );

  return rows.firstOrNull?.single as String?;
}

/// What was merged into [from] is merged into [to].
Future<void> moveMerged(
  ScopedDb db, {
  required String from,
  required String to,
}) async {
  for (final id in await findMerged(db, from)) {
    await setMergedInto(db, id, to);
  }
}

/// The ids of those that are merged into the transaction.
Future<List<String>> findMerged(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT id::text FROM transactions
    WHERE user_id = $1::uuid AND merged_into = $2::uuid
    ''',
    [db.userId.value, id],
  );

  return [for (final row in rows) row.single! as String];
}

/// Null: it counts on its own again.
Future<void> setMergedInto(ScopedDb db, String id, String? firstId) async {
  await db.query(
    r'''
    UPDATE transactions SET merged_into = $3::uuid
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, firstId],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// As if the user had entered it for the review: also after it has waited as a
/// possible duplicate it is not everyday.
Future<void> setForReview(ScopedDb db, String id) async {
  await db.query(
    r'''
    UPDATE transactions SET kind = 'large'
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// What the records of the transaction say together. [ownAmount] and
/// [ownStatus] are null when it says the same itself. Of a difference the amount
/// is what is left of it.
Future<void> setMerged(
  ScopedDb db,
  String id, {
  required int amount,
  required String status,
  required int? ownAmount,
  required String? ownStatus,
}) async {
  await db.query(
    r'''
    UPDATE transactions SET
      amount = CASE WHEN remaining IS NULL THEN $3 ELSE amount END,
      remaining = CASE WHEN remaining IS NOT NULL THEN $3 END,
      status = $4, own_amount = $5, own_status = $6
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      TypedValue(Type.bigInteger, amount),
      status,
      TypedValue(Type.bigInteger, ownAmount),
      ownStatus,
    ],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

/// The holds that make a hold of [id], which is not one itself, such as an entry
/// by hand.
Future<List<String>> findHoldsOf(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT merged.id::text
    FROM transactions merged JOIN transactions first
      ON first.user_id = merged.user_id AND first.id = merged.merged_into
    WHERE first.user_id = $1::uuid AND first.id = $2::uuid
      AND first.own_status IS NOT NULL
      AND merged.status = 'hold' AND merged.own_status IS NULL
    ''',
    [db.userId.value, id],
  );

  return [for (final row in rows) row.single! as String];
}

/// Whether something merged into [id] was entered as everyday.
Future<bool> hasEverydayEntry(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM transactions
    WHERE user_id = $1::uuid AND merged_into = $2::uuid
      AND source = 'manual' AND kind = 'everyday'
    LIMIT 1
    ''',
    [db.userId.value, id],
  );

  return rows.isNotEmpty;
}

Future<void> cancelHold(ScopedDb db, String id) async {
  await db.query(
    r'''
    UPDATE transactions SET status = 'cancelled'
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

Future<void> keepHold(ScopedDb db, String id, {required DateTime at}) async {
  await db.query(
    r'''
    UPDATE transactions SET hold_kept_at = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, at],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}
