import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'change_log.dart';
import 'db.dart';
import 'scoped_db.dart';

/// Another user of the server: all that a command may know about one.
/// [currencies]: the primary and the second one, whatever its module.
typedef OtherUser = ({UserId id, Set<String> currencies});

Future<OtherUser?> findUserByLogin(ScopedDb db, String login) async {
  final rows = await db.query(
    'SELECT id::text, primary_currency, second_currency FROM users '
    r'WHERE login = $1',
    [login],
  );

  return rows.map(_otherUser).firstOrNull;
}

/// The other member of the pair. Null after the deletion of that account, and
/// for a pair that is not one of the user.
Future<OtherUser?> findPartner(ScopedDb db, String pairId) async {
  final rows = await db.query(
    r'''
    SELECT u.id::text, u.primary_currency, u.second_currency FROM pairs p
    JOIN users u ON u.id IN (p.user_a, p.user_b) AND u.id <> $1::uuid
    WHERE p.id = $2::uuid AND $1::uuid IN (p.user_a, p.user_b)
    ''',
    [db.userId.value, pairId],
  );

  return rows.map(_otherUser).firstOrNull;
}

OtherUser _otherUser(ResultRow row) => (
  id: UserId(row[0]! as String),
  currencies: {?row[1] as String?, ?row[2] as String?},
);

/// The pair with [partner] that is not broken: there is one at most.
Future<StoredPair?> findPairWith(ScopedDb db, UserId partner) async {
  final rows = await db.query(
    r'''
    SELECT id::text FROM pairs
    WHERE status <> 'broken' AND $1::uuid IN (user_a, user_b)
      AND $2::uuid IN (user_a, user_b)
    ''',
    [db.userId.value, partner.value],
  );
  final row = rows.firstOrNull;

  return row == null ? null : db.requireMember(row[0]! as String);
}

/// Whether the user has a ledger with somebody, also one that can only be read:
/// the primary currency is fixed then.
Future<bool> hasLedgers(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM pairs
    WHERE $1::uuid IN (user_a, user_b) AND status IN ('active', 'broken')
    LIMIT 1
    ''',
    [db.userId.value],
  );

  return rows.isNotEmpty;
}

/// Whether an active pair of the user has its ledger in [currency]. That of a
/// broken one stays in it, whatever the user has then.
Future<bool> hasActiveLedgerIn(ScopedDb db, String currency) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM pairs
    WHERE $1::uuid IN (user_a, user_b) AND status = 'active' AND currency = $2
    LIMIT 1
    ''',
    [db.userId.value, currency],
  );

  return rows.isNotEmpty;
}

Future<void> insertInvitation(
  ScopedDb db,
  UserId partner, {
  required String id,
  required String currency,
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO pairs
      (id, user_a, user_b, status, invited_by, invited_at, currency)
    VALUES ($1::uuid, $2::uuid, $3::uuid, 'invited', $2::uuid, $4, $5)
    ''',
    [id, db.userId.value, partner.value, at, currency],
  );
  await db.recordShared(Entity.pairs, id, pairId: id);
}

/// Asks again after a refusal, whoever has asked before.
Future<void> repeatInvitation(
  ScopedDb db,
  StoredPair pair, {
  required String currency,
  required DateTime at,
}) async {
  await db.query(
    r'''
    UPDATE pairs SET status = 'invited', invited_by = $2::uuid, invited_at = $3,
      currency = $4
    WHERE id = $1::uuid AND $2::uuid IN (user_a, user_b)
    ''',
    [pair.id, db.userId.value, at, currency],
  );
  await db.recordShared(Entity.pairs, pair.id, pairId: pair.id);
}

/// Without a [currency] that of the ledger stays.
Future<void> setPairStatus(
  ScopedDb db,
  StoredPair pair,
  PairStatus status, {
  String? currency,
}) async {
  await db.query(
    r'''
    UPDATE pairs SET status = $3, currency = coalesce($4, currency)
    WHERE id = $1::uuid AND $2::uuid IN (user_a, user_b)
    ''',
    [pair.id, db.userId.value, status.name, TypedValue(Type.text, currency)],
  );
  await db.recordShared(Entity.pairs, pair.id, pairId: pair.id);
}

/// [shares] are as the user sees them.
Future<void> updateDefaultShares(
  ScopedDb db,
  StoredPair pair,
  ShareSpec shares,
) async {
  await db.query(
    r'''
    UPDATE pairs SET default_shares = CASE
      WHEN $3::int IS NULL THEN '{"type": "equal"}'::jsonb
      ELSE jsonb_build_object('type', 'percent', 'a',
        CASE user_a WHEN $2::uuid THEN $3::int ELSE 100 - $3::int END)
      END
    WHERE id = $1::uuid AND $2::uuid IN (user_a, user_b)
    ''',
    [
      pair.id,
      db.userId.value,
      TypedValue(Type.integer, switch (shares) {
        EqualShares() => null,
        PercentShares(:final own) => own,
        // The codec lets none in: those are of one amount.
        AmountShares() => throw ArgumentError.value(shares, 'shares'),
      }),
    ],
  );
  await db.recordShared(Entity.pairs, pair.id, pairId: pair.id);
}

/// The ids of all who have a pair with the user.
Future<List<UserId>> partnersOf(Tx tx, UserId id) async {
  final rows = await tx.execute(
    r'''
    SELECT DISTINCT u.id::text FROM pairs p
    JOIN users u ON u.id IN (p.user_a, p.user_b) AND u.id <> $1::uuid
    WHERE $1::uuid IN (p.user_a, p.user_b)
    ''',
    parameters: [id.value],
  );

  return [for (final row in rows) UserId(row[0]! as String)];
}

/// Before the deletion of the account: a ledger stays with the other member,
/// who can only read it. An invitation goes, and a ledger that nobody is left
/// for. Returns the new revs of the others.
Future<Map<UserId, int>> leavePairs(Tx tx, UserId id) async {
  final left = await tx.execute(
    r'''
    UPDATE pairs SET status = 'broken', user_a = nullif(user_a, $1::uuid),
      user_b = nullif(user_b, $1::uuid),
      invited_by = nullif(invited_by, $1::uuid)
    WHERE $1::uuid IN (user_a, user_b) AND status IN ('active', 'broken')
      AND num_nulls(user_a, user_b) = 0
    RETURNING id::text, coalesce(user_a, user_b)::text
    ''',
    parameters: [id.value],
  );
  final deleted = await tx.execute(
    r'''
    DELETE FROM pairs WHERE $1::uuid IN (user_a, user_b)
    RETURNING id::text,
      (CASE user_a WHEN $1::uuid THEN user_b ELSE user_a END)::text
    ''',
    parameters: [id.value],
  );
  final revs = <UserId, int>{};

  for (final (rows, op) in [
    (left, ChangeOp.upsert),
    (deleted, ChangeOp.delete),
  ]) {
    for (final [pairId, partner] in rows) {
      if (partner == null) continue;

      revs.addAll(
        await ChangeLog.record(
          tx,
          [UserId(partner as String)],
          Entity.pairs,
          pairId! as String,
          op,
        ),
      );
    }
  }

  return revs;
}
