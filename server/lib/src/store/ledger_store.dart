import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart' show Assignment, LocalDate;

import 'change_log.dart';
import 'notification_source_store.dart' show Device;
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
  required DateTime? occurredAt,
  required String occurredOn,
  required String source,
  String? sourceRef,
  String? notificationKey,
  String? deviceId,
  String? merchant,
  bool isHold = false,
  required String kind,
  String? discrepancyOf,
}) async {
  await db.query(
    r'''
    INSERT INTO transactions (user_id, id, account_id, amount, occurred_at,
      occurred_on, source, source_ref, status, kind, discrepancy_of_snapshot,
      remaining, notification_key, merchant, device_id, recorded_rev)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6::text::date, $7, $8::uuid,
      $11, $9, $10::uuid, CASE WHEN $10::uuid IS NOT NULL THEN $4 END, $12,
      $13, $14::uuid, (SELECT rev FROM users WHERE id = $1::uuid))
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
      isHold ? 'hold' : 'posted',
      notificationKey,
      merchant,
      deviceId,
    ],
  );
  await db.record(Entity.transactions, id, ChangeOp.upsert);
}

typedef StoredTransaction = ({
  String accountId,

  /// Of a difference only what is still not explained.
  int amount,

  /// Null for a line of a statement.
  DateTime? occurredAt,
  LocalDate occurredOn,
  bool isManual,
  bool isPosted,
  String kind,
  Object? assignment,

  /// Merged into another one or with others in it.
  bool isMerged,

  /// Not merged into another one, nor a possible duplicate that waits.
  bool isCounted,
  bool isInTransfer,
  bool isHold,
});

/// Null if the user has no such transaction or has deleted it.
Future<StoredTransaction?> findTransaction(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT account_id::text, coalesce(remaining, amount), occurred_at,
      source = 'manual', status = 'posted', kind, assignment,
      transfer_id IS NOT NULL, merged_into IS NOT NULL OR EXISTS (
        SELECT 1 FROM transactions
        WHERE user_id = $1::uuid AND merged_into = $2::uuid
      ), merged_into IS NULL AND NOT EXISTS (
        SELECT 1 FROM review_items
        WHERE user_id = $1::uuid AND transaction_id = $2::uuid
          AND kind = 'duplicate' AND status = 'waiting'
      ), status = 'hold', occurred_on::text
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
          occurredOn: LocalDate.parse(row[11]! as String),
          isManual: row[3]! as bool,
          isPosted: row[4]! as bool,
          kind: row[5]! as String,
          assignment: row[6],
          isMerged: row[8]! as bool,
          isCounted: row[9]! as bool,
          isInTransfer: row[7]! as bool,
          isHold: row[10]! as bool,
        );
}

/// With [amount] null it stays, else it is also what the record itself says.
Future<void> updateTransaction(
  ScopedDb db,
  String id, {
  required String accountId,
  required int? amount,
  required DateTime? occurredAt,
  required LocalDate occurredOn,
}) async {
  await db.query(
    r'''
    UPDATE transactions SET account_id = $3::uuid,
      amount = CASE WHEN remaining IS NULL THEN coalesce($4, amount)
        ELSE amount END,
      remaining = CASE WHEN remaining IS NOT NULL THEN coalesce($4, remaining)
        END,
      own_amount = CASE WHEN $4 IS NULL THEN own_amount END,
      occurred_at = $5, occurred_on = $6::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      accountId,
      TypedValue(Type.bigInteger, amount),
      occurredAt,
      '$occurredOn',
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

/// The currency roles with an unknown transaction of a balance.
Future<Set<String>> findUnknownRoles(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT DISTINCT a.currency_role
    FROM transactions t JOIN accounts a
      ON a.user_id = t.user_id AND a.id = t.account_id
    WHERE t.user_id = $1::uuid AND t.discrepancy_of_snapshot IS NOT NULL
    ''',
    [db.userId.value],
  );

  return {for (final row in rows) row.single! as String};
}

/// Sets what is left of the discrepancy [transactionId], and with [isWhole] also
/// the whole of it. At 0 its review item leaves the queue.
Future<void> setRemaining(
  ScopedDb db,
  String transactionId,
  int remaining, {
  bool isWhole = false,
}) async {
  await db.query(
    r'''
    UPDATE transactions SET remaining = $3,
      amount = CASE WHEN $4 THEN $3 ELSE amount END
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      transactionId,
      TypedValue(Type.bigInteger, remaining),
      isWhole,
    ],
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

/// The item of the unrecognized notification [sourceRef], with the transaction
/// that was entered by hand instead. Null if there is none.
Future<({String id, String status, String? enteredId})?> findUnrecognized(
  ScopedDb db,
  String sourceRef,
) async {
  final rows = await db.query(
    r'''
    SELECT id::text, status, transaction_id::text FROM review_items
    WHERE user_id = $1::uuid AND source_ref = $2::uuid
    ''',
    [db.userId.value, sourceRef],
  );
  final row = rows.firstOrNull;

  return row == null
      ? null
      : (
          id: row[0]! as String,
          status: row[1]! as String,
          enteredId: row[2] as String?,
        );
}

/// Puts the notification [sourceRef] into the queue. It is there once: while it
/// waits only its [reason] can change.
Future<void> saveUnrecognized(
  ScopedDb db, {
  required String newId,
  required String reason,
  required String package,
  required Device device,
  required String sourceRef,
  required DateTime postedAt,
}) async {
  final rows = await db.query(
    r'''
    INSERT INTO review_items AS item (user_id, id, kind, reason, status,
      package, device_id, device_name, source_ref, posted_at)
    VALUES ($1::uuid, $2::uuid, 'unrecognized', $3, 'waiting', $4, $5::uuid,
      $6, $7::uuid, $8)
    ON CONFLICT (user_id, source_ref) DO UPDATE SET reason = excluded.reason
      WHERE item.status = 'waiting' AND item.reason <> excluded.reason
    RETURNING id::text
    ''',
    [
      db.userId.value,
      newId,
      reason,
      package,
      device.id,
      device.name,
      sourceRef,
      postedAt,
    ],
  );

  for (final row in rows) {
    await db.record(Entity.reviewItems, row.single! as String, ChangeOp.upsert);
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

/// The unrecognized notification has its transaction now.
Future<void> setResolved(ScopedDb db, String id) =>
    _setReviewStatus(db, id, 'resolved');

/// The transaction was entered by hand instead of the notification [id].
Future<void> setEntered(
  ScopedDb db,
  String id, {
  required String transactionId,
}) async {
  await db.query(
    r'''
    UPDATE review_items SET transaction_id = $3::uuid
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, transactionId],
  );
  await setReviewed(db, id);
}

Future<void> setReviewed(ScopedDb db, String id) =>
    _setReviewStatus(db, id, 'reviewed');

Future<void> setDismissed(ScopedDb db, String id) =>
    _setReviewStatus(db, id, 'dismissed');

/// Of a side of a transfer it is that of the transfer.
Future<Assignment?> findAssignment(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT coalesce(r.assignment, t.assignment) FROM transactions t
    LEFT JOIN transfers r ON r.user_id = t.user_id AND r.id = t.transfer_id
    WHERE t.user_id = $1::uuid AND t.id = $2::uuid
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

class StoredTransfer {
  const StoredTransfer({
    required this.id,
    required this.debitId,
    required this.creditId,
    this.assignment,
    this.isByRule = false,
    this.otherAccountId,
  });

  final String id;
  final String? debitId;
  final String? creditId;
  final Assignment? assignment;

  /// A transfer rule has set [assignment].
  final bool isByRule;

  /// Of the side that is not visible yet, when it is known.
  final String? otherAccountId;

  List<String> get sides => [?debitId, ?creditId];

  bool get isWhole => sides.length == 2;
}

/// The transfer with this side.
Future<StoredTransfer?> findTransferOf(
  ScopedDb db,
  String transactionId,
) async {
  final rows = await db.query(
    r'''
    SELECT r.id::text, r.debit_tx::text, r.credit_tx::text, r.assignment,
      r.by_rule, r.other_account::text
    FROM transactions t
    JOIN transfers r ON r.user_id = t.user_id AND r.id = t.transfer_id
    WHERE t.user_id = $1::uuid AND t.id = $2::uuid
    ''',
    [db.userId.value, transactionId],
  );
  final row = rows.firstOrNull;

  return row == null
      ? null
      : StoredTransfer(
          id: row[0]! as String,
          debitId: row[1] as String?,
          creditId: row[2] as String?,
          assignment: _assignmentIn(row[3]),
          isByRule: row[4]! as bool,
          otherAccountId: row[5] as String?,
        );
}

/// Only for `AssignmentService`, which also writes the history. Adds the
/// transfer or replaces the one with its id. The assignments of its sides are
/// gone: the transfer has it.
Future<void> saveTransfer(ScopedDb db, StoredTransfer transfer) async {
  await db.query(
    r'''
    INSERT INTO transfers (user_id, id, debit_tx, credit_tx, assignment,
      by_rule, other_account)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4::uuid, $5, $6, $7::uuid)
    ON CONFLICT (user_id, id) DO UPDATE
      SET debit_tx = excluded.debit_tx, credit_tx = excluded.credit_tx,
        assignment = excluded.assignment, by_rule = excluded.by_rule,
        other_account = excluded.other_account
    ''',
    [
      db.userId.value,
      transfer.id,
      transfer.debitId,
      transfer.creditId,
      TypedValue(Type.jsonb, transfer.assignment?.toJson()),
      transfer.isByRule,
      transfer.otherAccountId,
    ],
  );
  await db.record(Entity.transfers, transfer.id, ChangeOp.upsert);

  for (final side in transfer.sides) {
    final rows = await db.query(
      r'''
      UPDATE transactions SET transfer_id = $3::uuid, assignment = NULL
      WHERE user_id = $1::uuid AND id = $2::uuid
        AND transfer_id IS DISTINCT FROM $3::uuid
      RETURNING 1
      ''',
      [db.userId.value, side, transfer.id],
    );

    if (rows.isNotEmpty) {
      await db.record(Entity.transactions, side, ChangeOp.upsert);
    }
  }
}

/// Its sides are transactions of their own again, without an assignment.
Future<void> deleteTransfer(ScopedDb db, StoredTransfer transfer) async {
  for (final side in transfer.sides) {
    await db.query(
      r'''
      UPDATE transactions SET transfer_id = NULL
      WHERE user_id = $1::uuid AND id = $2::uuid
      ''',
      [db.userId.value, side],
    );
    await db.record(Entity.transactions, side, ChangeOp.upsert);
  }

  await db.query(
    r'DELETE FROM transfers WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, transfer.id],
  );
  await db.record(Entity.transfers, transfer.id, ChangeOp.delete);
}

/// The accounts and the days of the other sides of the transfers that the user
/// has deleted, also with a hold as a side, by the amount and the day of the side
/// of [accountId]. The same two transactions entered again are not a transfer:
/// the user has seen that they were joined.
Future<Map<(int, LocalDate), Set<(String, LocalDate)>>> findKeptApart(
  ScopedDb db, {
  required String accountId,
}) async {
  final rows = await db.query(
    r'''
    SELECT t.amount, t.occurred_on::text, o.account_id::text,
      o.occurred_on::text
    FROM transactions t
    JOIN transactions o ON o.user_id = t.user_id
      AND o.transfer_id = t.transfer_id AND o.id <> t.id
    WHERE t.user_id = $1::uuid AND t.account_id = $2::uuid
      AND (t.deleted_at IS NOT NULL OR t.status = 'cancelled')
    ''',
    [db.userId.value, accountId],
  );
  final apart = <(int, LocalDate), Set<(String, LocalDate)>>{};

  for (final [amount, day, account, otherDay] in rows) {
    (apart[(amount! as int, LocalDate.parse(day! as String))] ??= {}).add((
      account! as String,
      LocalDate.parse(otherDay! as String),
    ));
  }

  return apart;
}

/// Whether the transaction was ever said to be for something.
Future<bool> wasAssigned(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM transaction_history
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND field = 'assignment' LIMIT 1
    ''',
    [db.userId.value, transactionId],
  );

  return rows.isNotEmpty;
}

/// Whether the transaction was ever assigned to a goal or to the cushion.
Future<bool> findWasSetAside(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM transaction_history
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      AND field = 'assignment' AND became->>'type' = 'toSavings' LIMIT 1
    ''',
    [db.userId.value, transactionId],
  );

  return rows.isNotEmpty;
}

/// The ids of all that were, see [findWasSetAside].
Future<Set<String>> findSetAside(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT DISTINCT transaction_id::text FROM transaction_history
    WHERE user_id = $1::uuid AND field = 'assignment'
      AND became->>'type' = 'toSavings'
    ''',
    [db.userId.value],
  );

  return {for (final [id] in rows) id! as String};
}

/// Puts the event with these [sides], one or two, into the "review" queue: it
/// is there once. [newId] is for the item when there was none.
Future<void> putInReview(
  ScopedDb db,
  List<String> sides, {
  required String newId,
}) async {
  final items = await _reviewItemsOf(db, sides);

  if (items.isEmpty) {
    await insertReviewItem(
      db,
      id: newId,
      kind: 'large',
      transactionId: sides.first,
    );

    return;
  }

  for (final (i, (:id, :status)) in items.indexed) {
    final next = i == 0 ? 'waiting' : 'resolved';
    if (status != next) await _setReviewStatus(db, id, next);
  }
}

/// Takes it out of the queue: the user has [isDecided] about it, or it does not
/// need that any more.
Future<void> takeOutOfReview(
  ScopedDb db,
  List<String> sides, {
  required bool isDecided,
}) async {
  for (final (:id, :status) in await _reviewItemsOf(db, sides)) {
    final next = isDecided && status != 'resolved' ? 'reviewed' : 'resolved';
    if (status != next) await _setReviewStatus(db, id, next);
  }
}

/// Of large transactions and differences. Those that wait go first, then those
/// that are decided.
Future<List<({String id, String status})>> _reviewItemsOf(
  ScopedDb db,
  List<String> sides,
) async {
  final rows = await db.query(
    r'''
    SELECT id::text, status FROM review_items
    WHERE user_id = $1::uuid AND transaction_id IN ($2::uuid, $3::uuid)
      AND kind IN ('large', 'discrepancy')
    ORDER BY status <> 'waiting', status <> 'reviewed', rev
    ''',
    [db.userId.value, sides.first, sides.last],
  );

  return [
    for (final [id, status] in rows)
      (id: id! as String, status: status! as String),
  ];
}

Future<void> _setReviewStatus(ScopedDb db, String id, String status) async {
  await db.query(
    r'''
    UPDATE review_items SET status = $3
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, status],
  );
  await db.record(Entity.reviewItems, id, ChangeOp.upsert);
}
