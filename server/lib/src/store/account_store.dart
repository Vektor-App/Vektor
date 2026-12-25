import 'change_log.dart';
import 'notification_source_store.dart';
import 'scoped_db.dart';

/// Any account counts, archived ones too. With [currencyRole] only those in
/// that currency.
Future<bool> hasAccounts(ScopedDb db, {String? currencyRole}) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM accounts
    WHERE user_id = $1::uuid AND ($2::text IS NULL OR currency_role = $2)
    LIMIT 1
    ''',
    [db.userId.value, currencyRole],
  );

  return rows.isNotEmpty;
}

Future<void> insertAccount(
  ScopedDb db, {
  required String id,
  required String name,
  required String type,
  required String currencyRole,
}) async {
  await db.query(
    r'''
    INSERT INTO accounts (user_id, id, name, type, currency_role, status)
    VALUES ($1::uuid, $2::uuid, $3, $4, $5, 'active')
    ''',
    [db.userId.value, id, name, type, currencyRole],
  );
  await db.record(Entity.accounts, id, ChangeOp.upsert);
}

/// A balance for the exact moment [at], with [transactionId] in it.
Future<void> insertSnapshot(
  ScopedDb db, {
  required String id,
  required String accountId,
  required int amount,
  required String kind,
  required String source,
  required DateTime at,
  required DateTime recordedAt,
  String? transactionId,
  Map<String, String> unseen = const {},
}) async {
  await db.query(
    r'''
    INSERT INTO balance_snapshots (user_id, id, account_id, amount, kind,
      source, moment, moment_rank, recorded_at, transaction_id)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7, 1, $8, $9::uuid)
    ''',
    [
      db.userId.value,
      id,
      accountId,
      amount,
      kind,
      source,
      at,
      recordedAt,
      transactionId,
    ],
  );
  await db.record(Entity.balanceSnapshots, id, ChangeOp.upsert);

  for (final MapEntry(key: transactionId, value: insteadId) in unseen.entries) {
    await db.query(
      r'''
      INSERT INTO unseen_records
        (user_id, snapshot_id, transaction_id, instead_id)
      VALUES ($1::uuid, $2::uuid, $3::uuid, $4::uuid)
      ''',
      [db.userId.value, id, transactionId, insteadId],
    );
  }
}

/// The balances of the account where the transaction is now did not know it when
/// it was on another one then: the history says where it was. Those that knew it
/// know it again when it is back.
Future<void> insertUnseenAfterMove(ScopedDb db, String transactionId) =>
    db.query(
      r'''
      INSERT INTO unseen_records
        (user_id, snapshot_id, transaction_id, instead_id)
      SELECT t.user_id, s.id, t.id, t.id
      FROM transactions t
      JOIN balance_snapshots s
        ON s.user_id = t.user_id AND s.account_id = t.account_id
      CROSS JOIN LATERAL (
        SELECT h.was #>> '{}' AS account_id FROM transaction_history h
        WHERE h.user_id = t.user_id AND h.transaction_id = t.id
          AND h.field = 'accountId' AND h.rev > s.rev
        ORDER BY h.rev LIMIT 1
      ) then_on
      WHERE t.user_id = $1::uuid AND t.id = $2::uuid
        AND then_on.account_id <> t.account_id::text
      ON CONFLICT DO NOTHING
      ''',
      [db.userId.value, transactionId],
    );

/// Null if the user has no such account.
Future<({String currencyRole, bool isActive})?> findAccount(
  ScopedDb db,
  String id,
) async {
  final rows = await db.query(
    r'''
    SELECT currency_role, status = 'active' FROM accounts
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id],
  );
  final row = rows.firstOrNull;

  return row == null
      ? null
      : (currencyRole: row[0]! as String, isActive: row[1]! as bool);
}

/// Deleted and cancelled transactions count too: their history refers to them.
/// So does the side of a transfer that is not visible yet.
Future<bool> accountHasTransactions(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT 1 WHERE EXISTS (
      SELECT 1 FROM transactions
      WHERE user_id = $1::uuid AND account_id = $2::uuid
    ) OR EXISTS (
      SELECT 1 FROM transfers
      WHERE user_id = $1::uuid AND other_account = $2::uuid
    )
    ''',
    [db.userId.value, id],
  );

  return rows.isNotEmpty;
}

/// Deletes the account with its balance snapshots. The apps that were read for
/// it are not bound any more.
Future<void> deleteAccount(ScopedDb db, String id) async {
  final params = [db.userId.value, id];
  // A transaction that was there can be on another account by now.
  await db.query(r'''
    DELETE FROM unseen_records WHERE user_id = $1::uuid AND snapshot_id IN (
      SELECT id FROM balance_snapshots
      WHERE user_id = $1::uuid AND account_id = $2::uuid
    )
    ''', params);
  final snapshots = await db.query(r'''
    DELETE FROM balance_snapshots
    WHERE user_id = $1::uuid AND account_id = $2::uuid RETURNING id::text
    ''', params);

  for (final row in snapshots) {
    await db.record(
      Entity.balanceSnapshots,
      row.single! as String,
      ChangeOp.delete,
    );
  }

  await unbindSources(db, accountId: id);
  await db.query(
    r'DELETE FROM accounts WHERE user_id = $1::uuid AND id = $2::uuid',
    params,
  );
  await db.record(Entity.accounts, id, ChangeOp.delete);
}
