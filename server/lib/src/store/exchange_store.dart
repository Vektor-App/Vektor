import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// The ids of the two transactions, null while they are being recorded.
typedef StoredExchange = ({
  String fromAccount,
  String toAccount,
  String? fromId,
  String? toId,
});

/// Without its transactions: [setExchangeSide] adds them.
Future<void> insertExchange(
  ScopedDb db, {
  required String id,
  required String fromAccount,
  required int fromAmount,
  required String toAccount,
  required int toAmount,
  required LocalDate date,
}) async {
  await db.query(
    r'''
    INSERT INTO exchanges
      (user_id, id, from_account, from_amount, to_account, to_amount, date)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5::uuid, $6, $7::text::date)
    ''',
    [
      db.userId.value,
      id,
      fromAccount,
      TypedValue(Type.bigInteger, fromAmount),
      toAccount,
      TypedValue(Type.bigInteger, toAmount),
      '$date',
    ],
  );
  await db.record(Entity.exchanges, id, ChangeOp.upsert);
}

Future<StoredExchange?> findExchange(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT from_account::text, to_account::text, from_tx::text, to_tx::text
    FROM exchanges WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );

  return rows
      .map(
        (row) => (
          fromAccount: row[0]! as String,
          toAccount: row[1]! as String,
          fromId: row[2] as String?,
          toId: row[3] as String?,
        ),
      )
      .firstOrNull;
}

/// The expense is the side that gives the money. Nothing when the exchange is
/// gone meanwhile: the log has to keep that it is.
Future<void> setExchangeSide(
  ScopedDb db,
  String id,
  String transactionId,
) async {
  final rows = await db.query(
    r'''
    UPDATE exchanges e SET
      from_tx = CASE WHEN t.amount < 0 THEN t.id ELSE e.from_tx END,
      to_tx = CASE WHEN t.amount < 0 THEN e.to_tx ELSE t.id END
    FROM transactions t
    WHERE e.user_id = $1::uuid AND e.id = $2::uuid
      AND t.user_id = e.user_id AND t.id = $3::uuid
    RETURNING 1
    ''',
    [db.userId.value, id, transactionId],
  );
  if (rows.isNotEmpty) await db.record(Entity.exchanges, id, ChangeOp.upsert);
}

/// Those of which a transaction is gone or is for something else now. One that
/// waits as a possible duplicate is still there: the review has its purpose.
Future<List<String>> findBrokenExchanges(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT e.id::text FROM exchanges e
    WHERE e.user_id = $1::uuid AND 2 <> (
      SELECT count(*) FROM transactions t
      WHERE t.user_id = e.user_id AND t.id IN (e.from_tx, e.to_tx)
        AND t.deleted_at IS NULL AND t.status <> 'cancelled'
        AND t.merged_into IS NULL AND (
          coalesce(t.assignment->>'type' = 'exchange'
            AND t.assignment->>'exchangeId' = e.id::text, false)
          OR EXISTS (
            SELECT 1 FROM review_items i
            WHERE i.user_id = e.user_id AND i.transaction_id = t.id
              AND i.kind = 'duplicate' AND i.status = 'waiting'
              AND i.purpose->'assignment'->>'exchangeId' = e.id::text
          )
        )
    )
    ''',
    [db.userId.value],
  );

  return [for (final row in rows) row.single! as String];
}

Future<void> deleteExchange(ScopedDb db, String id) async {
  await db.query(
    r'DELETE FROM exchanges WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );
  await db.record(Entity.exchanges, id, ChangeOp.delete);
}

/// After a command has changed transactions: the exchanges have the amounts, the
/// accounts and the day of theirs. The amounts before stay in the history.
Future<void> followExchanges(ScopedDb db, {required DateTime at}) async {
  final rows = await db.query(
    r'''
    WITH sides AS (
      SELECT e.id, f.account_id AS from_account, t.account_id AS to_account,
        abs(coalesce(f.remaining, f.amount)) AS from_amount,
        abs(coalesce(t.remaining, t.amount)) AS to_amount,
        CASE WHEN a.currency_role = 'primary' THEN f.occurred_on
          ELSE t.occurred_on END AS date,
        CASE WHEN a.currency_role = 'primary' THEN u.primary_currency
          ELSE u.second_currency END AS from_currency,
        CASE WHEN a.currency_role = 'primary' THEN u.second_currency
          ELSE u.primary_currency END AS to_currency
      FROM exchanges e
      JOIN users u ON u.id = e.user_id
      JOIN transactions f ON f.user_id = e.user_id AND f.id = e.from_tx
      JOIN transactions t ON t.user_id = e.user_id AND t.id = e.to_tx
      JOIN accounts a ON a.user_id = f.user_id AND a.id = f.account_id
      WHERE e.user_id = $1::uuid
    )
    UPDATE exchanges e SET from_account = s.from_account,
      to_account = s.to_account, from_amount = s.from_amount,
      to_amount = s.to_amount, date = s.date,
      history = CASE
        WHEN (e.from_amount, e.to_amount) = (s.from_amount, s.to_amount)
          THEN e.history
        ELSE e.history || jsonb_build_object('at', $2::text,
          'was', jsonb_build_object(
            'from', jsonb_build_object(
              'minor', e.from_amount, 'currency', s.from_currency),
            'to', jsonb_build_object(
              'minor', e.to_amount, 'currency', s.to_currency)),
          'became', jsonb_build_object(
            'from', jsonb_build_object(
              'minor', s.from_amount, 'currency', s.from_currency),
            'to', jsonb_build_object(
              'minor', s.to_amount, 'currency', s.to_currency)))
        END
    FROM sides s
    WHERE e.user_id = $1::uuid AND e.id = s.id
      AND (e.from_account, e.to_account, e.from_amount, e.to_amount, e.date)
        <> (s.from_account, s.to_account, s.from_amount, s.to_amount, s.date)
    RETURNING e.id::text
    ''',
    [db.userId.value, at.toIso8601String()],
  );

  for (final row in rows) {
    await db.record(Entity.exchanges, row.single! as String, ChangeOp.upsert);
  }
}
