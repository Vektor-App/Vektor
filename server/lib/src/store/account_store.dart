import 'change_log.dart';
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

/// A balance that the user entered at [at].
Future<void> insertManualSnapshot(
  ScopedDb db, {
  required String id,
  required String accountId,
  required int amount,
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO balance_snapshots (user_id, id, account_id, amount, kind,
      source, moment, moment_rank, recorded_at)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, 'available', 'manual', $5, 1, $5)
    ''',
    [db.userId.value, id, accountId, amount, at],
  );
  await db.record(Entity.balanceSnapshots, id, ChangeOp.upsert);
}

Future<bool> accountExists(ScopedDb db, String id) async {
  final rows = await db.query(
    'SELECT 1 FROM accounts '
    r'WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );

  return rows.isNotEmpty;
}

/// Deleted and cancelled transactions count too: their history refers to them.
Future<bool> accountHasTransactions(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM transactions
    WHERE user_id = $1::uuid AND account_id = $2::uuid LIMIT 1
    ''',
    [db.userId.value, id],
  );

  return rows.isNotEmpty;
}

/// Deletes the account with its balance snapshots.
Future<void> deleteAccount(ScopedDb db, String id) async {
  final params = [db.userId.value, id];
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

  await db.query(
    r'DELETE FROM accounts WHERE user_id = $1::uuid AND id = $2::uuid',
    params,
  );
  await db.record(Entity.accounts, id, ChangeOp.delete);
}
