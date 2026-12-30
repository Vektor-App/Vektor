import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ledger/transfer_rules.dart';
import 'change_log.dart';
import 'scoped_db.dart';

/// The rules of the user, always in the same order.
Future<List<StoredRule>> loadTransferRules(
  ScopedDb db,
  Currency currency,
) async {
  final rows = await db.query(
    r'''
    SELECT id::text, to_account::text, from_account::text, amount, target
    FROM transfer_rules WHERE user_id = $1::uuid ORDER BY id
    ''',
    [db.userId.value],
  );

  return [
    for (final [id, toAccount, fromAccount, amount, target] in rows)
      (
        id: id! as String,
        rule: TransferRule(
          toAccountId: toAccount! as String,
          fromAccountId: fromAccount as String?,
          amount: Money(amount! as int, currency),
          target: SavingsTarget.fromJson(target),
        ),
      ),
  ];
}

typedef StoredRule = ({String id, TransferRule rule});

/// Adds the rule or replaces the one with this [id].
Future<void> saveTransferRule(ScopedDb db, String id, TransferRule rule) async {
  await db.query(
    r'''
    INSERT INTO transfer_rules
      (user_id, id, to_account, from_account, amount, target)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4::uuid, $5, $6)
    ON CONFLICT (user_id, id) DO UPDATE
      SET to_account = excluded.to_account,
        from_account = excluded.from_account, amount = excluded.amount,
        target = excluded.target
    ''',
    [
      db.userId.value,
      id,
      rule.toAccountId,
      rule.fromAccountId,
      TypedValue(Type.bigInteger, rule.amount.minor),
      TypedValue(Type.jsonb, rule.target.toJson()),
    ],
  );
  await db.record(Entity.transferRules, id, ChangeOp.upsert);
}

/// False if the user has no such rule.
Future<bool> deleteTransferRule(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    DELETE FROM transfer_rules WHERE user_id = $1::uuid AND id = $2::uuid
    RETURNING 1
    ''',
    [db.userId.value, id],
  );
  if (rows.isEmpty) return false;

  await db.record(Entity.transferRules, id, ChangeOp.delete);

  return true;
}

/// What changes the goals and the cushion besides the transfers to them.
/// [amount] has its sign, [was] is what was there before.
Future<void> insertSavingsEvent(
  ScopedDb db, {
  required String id,
  required SavingsTarget target,
  required String kind,
  required Money amount,
  required Money was,
  String? reason,
  LocalDate? recoveryDate,
  String? transactionId,
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO savings_events (user_id, id, target, kind, amount, reason, was,
      became, recovery_date, transaction_id, at)
    VALUES ($1::uuid, $2::uuid, $3, $4, $5, $6, $7, $8,
      $9::text::date, $10::uuid, $11)
    ''',
    [
      db.userId.value,
      id,
      TypedValue(Type.jsonb, target.toJson()),
      kind,
      TypedValue(Type.bigInteger, amount.minor),
      reason,
      TypedValue(Type.bigInteger, was.minor),
      TypedValue(Type.bigInteger, (was + amount).minor),
      recoveryDate?.toString(),
      transactionId,
      at,
    ],
  );
  await db.record(Entity.savingsEvents, id, ChangeOp.upsert);
}

/// What the transaction has taken from a goal or from the cushion. Null when
/// nothing, or when that is cancelled.
Future<({SavingsTarget target, int amount})?> findSpending(
  ScopedDb db,
  String transactionId,
) async {
  final rows = await db.query(
    r'''
    SELECT kind, target, amount FROM savings_events
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
    ORDER BY rev DESC LIMIT 1
    ''',
    [db.userId.value, transactionId],
  );
  final row = rows.firstOrNull;

  return row == null || row[0] == 'cancel'
      ? null
      : (target: SavingsTarget.fromJson(row[1]), amount: row[2]! as int);
}

/// The spend of a corrected transaction, see [findSpending], as it is now.
Future<void> updateSpending(
  ScopedDb db,
  String transactionId, {
  required Money amount,
  required Money was,
  LocalDate? recoveryDate,
  required DateTime at,
}) async {
  final rows = await db.query(
    r'''
    UPDATE savings_events SET amount = $3, was = $4, became = $5,
      recovery_date = $6::text::date, at = $7
    WHERE user_id = $1::uuid AND id = (
      SELECT id FROM savings_events
      WHERE user_id = $1::uuid AND transaction_id = $2::uuid
      ORDER BY rev DESC LIMIT 1
    )
    RETURNING id::text
    ''',
    [
      db.userId.value,
      transactionId,
      TypedValue(Type.bigInteger, amount.minor),
      TypedValue(Type.bigInteger, was.minor),
      TypedValue(Type.bigInteger, (was + amount).minor),
      recoveryDate?.toString(),
      at,
    ],
  );
  await db.record(
    Entity.savingsEvents,
    rows.single.single! as String,
    ChangeOp.upsert,
  );
}
