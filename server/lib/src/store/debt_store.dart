import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

Future<void> insertCounterparty(
  ScopedDb db, {
  required String id,
  required String name,
}) async {
  await db.query(
    r'''
    INSERT INTO counterparties (user_id, id, name, status)
    VALUES ($1::uuid, $2::uuid, $3, 'active')
    ''',
    [db.userId.value, id, name],
  );
  await db.record(Entity.counterparties, id, ChangeOp.upsert);
}

/// False if the user has no such active person.
Future<bool> renameCounterparty(ScopedDb db, String id, String name) async {
  final rows = await db.query(
    r'''
    UPDATE counterparties SET name = $3
    WHERE user_id = $1::uuid AND id = $2::uuid AND status = 'active'
    RETURNING id
    ''',
    [db.userId.value, id, name],
  );
  if (rows.isEmpty) return false;

  await db.record(Entity.counterparties, id, ChangeOp.upsert);

  return true;
}

/// Into the archive at [at], or out of it with null. False if the user has no
/// such person there.
Future<bool> setCounterpartyArchived(
  ScopedDb db,
  String id, {
  required DateTime? at,
}) async {
  final (was, status) = at == null
      ? ('archived', 'active')
      : ('active', 'archived');
  final rows = await db.query(
    r'''
    UPDATE counterparties SET status = $4, archived_at = $5
    WHERE user_id = $1::uuid AND id = $2::uuid AND status = $3
    RETURNING id
    ''',
    [
      db.userId.value,
      id,
      was,
      status,
      TypedValue(Type.timestampWithTimezone, at),
    ],
  );
  if (rows.isEmpty) return false;

  await db.record(Entity.counterparties, id, ChangeOp.upsert);

  return true;
}

Future<void> deleteCounterparty(ScopedDb db, String id) async {
  await db.query(
    r'DELETE FROM counterparties WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );
  await db.record(Entity.counterparties, id, ChangeOp.delete);
}

/// The number of the records of the person and their balance. Null if the user
/// has no such person.
Future<({bool isActive, int records, int balance})?> findCounterparty(
  ScopedDb db,
  String id,
) async {
  final rows = await db.query(
    r'''
    SELECT c.status = 'active', count(r.id)::int, coalesce(sum(
      CASE WHEN r.kind IN ('lent', 'returnedByMe') THEN r.amount
        ELSE -r.amount END
    ), 0)::bigint
    FROM counterparties c
    LEFT JOIN debt_records r
      ON r.user_id = c.user_id AND r.counterparty_id = c.id
    WHERE c.user_id = $1::uuid AND c.id = $2::uuid
    GROUP BY c.status
    ''',
    [db.userId.value, id],
  );

  return rows
      .map(
        (row) => (
          isActive: row[0]! as bool,
          records: row[1]! as int,
          balance: row[2]! as int,
        ),
      )
      .firstOrNull;
}

/// Whether the user has a debt record: its amount is in the primary currency.
Future<bool> hasDebtRecords(ScopedDb db) async {
  final rows = await db.query(
    r'SELECT 1 FROM debt_records WHERE user_id = $1::uuid LIMIT 1',
    [db.userId.value],
  );

  return rows.isNotEmpty;
}

typedef StoredDebtRecord = ({
  String counterpartyId,
  DebtKind kind,
  String? transactionId,
});

Future<StoredDebtRecord?> findDebtRecord(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT counterparty_id::text, kind, transaction_id::text
    FROM debt_records WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );

  return rows
      .map(
        (row) => (
          counterpartyId: row[0]! as String,
          kind: DebtKind.values.byName(row[1]! as String),
          transactionId: row[2] as String?,
        ),
      )
      .firstOrNull;
}

Future<bool> isOfArchivedPerson(ScopedDb db, String recordId) async {
  final record = await findDebtRecord(db, recordId);

  return record != null &&
      !(await findCounterparty(db, record.counterpartyId))!.isActive;
}

/// Whether both say the same about one person.
Future<bool> isSameDebt(ScopedDb db, String id, String otherId) async {
  final record = await findDebtRecord(db, id);
  final other = await findDebtRecord(db, otherId);

  return record?.counterpartyId == other?.counterpartyId &&
      record?.kind == other?.kind;
}

Future<void> insertDebtRecord(
  ScopedDb db, {
  required String id,
  required String counterpartyId,
  required DebtKind kind,
  required int amount,
  required LocalDate date,
  required LocalDate? expectedDate,
}) async {
  await db.query(
    r'''
    INSERT INTO debt_records
      (user_id, id, counterparty_id, kind, amount, date, expected_date)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6::text::date,
      $7::text::date)
    ''',
    [
      db.userId.value,
      id,
      counterpartyId,
      kind.name,
      amount,
      '$date',
      expectedDate?.toString(),
    ],
  );
  await db.record(Entity.debtRecords, id, ChangeOp.upsert);
}

/// Without [amount] and [date] they stay as they are.
Future<void> updateDebtRecord(
  ScopedDb db,
  String id, {
  required String counterpartyId,
  required DebtKind kind,
  required int? amount,
  required LocalDate? date,
  required LocalDate? expectedDate,
}) async {
  await db.query(
    r'''
    UPDATE debt_records SET counterparty_id = $3::uuid, kind = $4,
      amount = coalesce($5, amount), date = coalesce($6::text::date, date),
      expected_date = $7::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      counterpartyId,
      kind.name,
      TypedValue(Type.bigInteger, amount),
      date?.toString(),
      expectedDate?.toString(),
    ],
  );
  await db.record(Entity.debtRecords, id, ChangeOp.upsert);
}

/// Null: the record stays without a transaction. Nothing when it is deleted
/// meanwhile: the log has to keep that it is.
Future<void> setDebtTransaction(
  ScopedDb db,
  String id,
  String? transactionId,
) async {
  final rows = await db.query(
    r'''
    UPDATE debt_records SET transaction_id = $3::uuid
    WHERE user_id = $1::uuid AND id = $2::uuid
    RETURNING id
    ''',
    [db.userId.value, id, transactionId],
  );
  if (rows.isNotEmpty) await db.record(Entity.debtRecords, id, ChangeOp.upsert);
}

Future<void> deleteDebtRecord(ScopedDb db, String id) async {
  await db.query(
    r'DELETE FROM debt_records WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );
  await db.record(Entity.debtRecords, id, ChangeOp.delete);
}

/// After a command has changed transactions: a record whose transaction is gone
/// or is for something else now goes too, the others have the amount and the date
/// of theirs. One that waits as a possible duplicate keeps its record: the review
/// has the purpose.
Future<void> followTransactions(ScopedDb db) async {
  final deleted = await db.query(
    r'''
    DELETE FROM debt_records r USING transactions t
    WHERE r.user_id = $1::uuid AND t.user_id = r.user_id
      AND t.id = r.transaction_id AND NOT (
        t.deleted_at IS NULL AND t.status <> 'cancelled'
        AND t.merged_into IS NULL AND (
          coalesce(t.assignment->>'type' = 'debt'
            AND t.assignment->>'recordId' = r.id::text, false)
          OR EXISTS (
            SELECT 1 FROM review_items i
            WHERE i.user_id = r.user_id AND i.transaction_id = t.id
              AND i.kind = 'duplicate' AND i.status = 'waiting'
              AND i.purpose->'assignment'->>'recordId' = r.id::text
          )
        )
      )
    RETURNING r.id::text
    ''',
    [db.userId.value],
  );

  for (final row in deleted) {
    await db.record(Entity.debtRecords, row.single! as String, ChangeOp.delete);
  }

  final changed = await db.query(
    r'''
    UPDATE debt_records r
    SET amount = abs(coalesce(t.remaining, t.amount)), date = t.occurred_on
    FROM transactions t
    WHERE r.user_id = $1::uuid AND t.user_id = r.user_id
      AND t.id = r.transaction_id
      AND (r.amount, r.date)
        <> (abs(coalesce(t.remaining, t.amount)), t.occurred_on)
    RETURNING r.id::text
    ''',
    [db.userId.value],
  );

  for (final row in changed) {
    await db.record(Entity.debtRecords, row.single! as String, ChangeOp.upsert);
  }
}
