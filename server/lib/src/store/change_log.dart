import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'db.dart';
import 'replica_codec.dart';
import 'scoped_db.dart';
import 'shared_store.dart';

export 'package:vektor_core/vektor_core.dart' show ChangeOp;

enum Entity {
  users('users', null),
  sessions('sessions', r'''
    UPDATE sessions SET rev = $3 WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  accounts('accounts', r'''
    UPDATE accounts SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  balanceSnapshots('balance_snapshots', r'''
    UPDATE balance_snapshots SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  transactions('transactions', r'''
    UPDATE transactions SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  transactionHistory('transaction_history', r'''
    UPDATE transaction_history SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  transfers('transfers', r'''
    UPDATE transfers SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  reviewItems('review_items', r'''
    UPDATE review_items SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  planItems('plan_items', r'''
    UPDATE plan_items SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  planVersions('plan_versions', r'''
    UPDATE plan_versions SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  periods('periods', r'''
    UPDATE periods SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  payouts('payouts', r'''
    UPDATE payouts SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  itemMarks('item_marks', r'''
    UPDATE item_marks SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  deviations('deviations', r'''
    UPDATE deviations SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  reserveEntries('reserve_entries', r'''
    UPDATE reserve_entries SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  savingsEvents('savings_events', r'''
    UPDATE savings_events SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  transferRules('transfer_rules', r'''
    UPDATE transfer_rules SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  templates('templates', r'''
    UPDATE templates SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  notificationSources('notification_sources', r'''
    UPDATE notification_sources SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  imports('imports', r'''
    UPDATE imports SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  counterparties('counterparties', r'''
    UPDATE counterparties SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  debtRecords('debt_records', r'''
    UPDATE debt_records SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  exchanges('exchanges', r'''
    UPDATE exchanges SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  scenarios('scenarios', r'''
    UPDATE scenarios SET rev = $3
    WHERE id = $1::uuid AND user_id = $2::uuid
    '''),
  pairs('pairs', null),
  sharedExpenses('shared_expenses', null),
  settlements('settlements', null),
  sharedHistory('shared_history', null);

  const Entity(this.table, this._setRev);

  /// Its name in the change log and on the wire.
  final String table;

  /// Stores the rev in the row itself. In `users` it is already there, and a row
  /// of a pair or of its ledger has none: each member has another one.
  final String? _setRev;
}

/// Only the own link is joined: nobody learns of that of the other one.
const _sharedExpenses =
    '''
  SELECT e.*, $isOtherCurrencySql AS is_other_currency,
    CASE p.user_a WHEN \$1::uuid THEN 'a' ELSE 'b' END AS side
  FROM shared_expenses e JOIN pairs p ON p.id = e.pair_id
  LEFT JOIN shared_links l
    ON l.user_id = \$1::uuid AND l.record_id = e.id
  WHERE \$1::uuid IN (p.user_a, p.user_b) AND e.id = ANY(\$2)
''';

const _settlements =
    '''
  SELECT e.*, $isOtherCurrencySql AS is_other_currency,
    CASE p.user_a WHEN \$1::uuid THEN 'a' ELSE 'b' END AS side
  FROM (SELECT *, NULL AS shares FROM settlements) e
  JOIN pairs p ON p.id = e.pair_id
  LEFT JOIN shared_links l
    ON l.user_id = \$1::uuid AND l.record_id = e.id
  WHERE \$1::uuid IN (p.user_a, p.user_b) AND e.id = ANY(\$2)
''';

abstract final class ChangeLog {
  static final _byTable = {for (final e in Entity.values) e.table: e};

  /// Gives the change the next rev of each user and replaces the older entry of
  /// the same entity. Returns the new revs. Every change has its own rev, so a
  /// page of changes can end at any of them.
  static Future<Map<UserId, int>> record(
    Tx tx,
    List<UserId> users,
    Entity entity,
    String id,
    ChangeOp op,
  ) async {
    final revs = <UserId, int>{};

    for (final user in users) {
      final rows = await tx.execute(
        r'''
        WITH next AS (
          UPDATE users SET rev = rev + 1 WHERE id = $1::uuid RETURNING id, rev
        )
        INSERT INTO change_log (user_id, rev, entity, entity_id, op)
        SELECT id, rev, $2, $3::uuid, $4 FROM next
        ON CONFLICT (user_id, entity, entity_id)
          DO UPDATE SET rev = excluded.rev, op = excluded.op
        RETURNING rev
        ''',
        parameters: [user.value, entity.table, id, op.name],
      );
      final rev = rows.single.single! as int;
      revs[user] = rev;

      if (entity._setRev case final sql?) {
        await tx.execute(sql, parameters: [id, user.value, rev]);
      }
    }

    return revs;
  }

  /// Gives the entities with [ids], each once, the next revs of the user, one
  /// after another. Returns the first of them and the last: the caller writes
  /// them into the rows.
  static Future<(int, int)> recordAll(
    Tx tx,
    UserId user,
    Entity entity,
    List<String> ids,
  ) async {
    final rows = await tx.execute(
      r'''
      WITH next AS (
        UPDATE users SET rev = rev + cardinality($3) WHERE id = $1::uuid
        RETURNING rev
      ), changes AS (
        INSERT INTO change_log (user_id, rev, entity, entity_id, op)
        SELECT $1::uuid, rev - cardinality($3) + n, $2, id, 'upsert'
        FROM next, unnest($3) WITH ORDINALITY AS row (id, n)
        ON CONFLICT (user_id, entity, entity_id)
          DO UPDATE SET rev = excluded.rev, op = excluded.op
      )
      SELECT rev FROM next
      ''',
      parameters: [user.value, entity.table, TypedValue(Type.uuidArray, ids)],
    );
    final last = rows.single.single! as int;

    return (last - ids.length + 1, last);
  }

  /// The changes above [rev], at most [limit], with the rows as they are now.
  static Future<SyncBatch> since(ScopedDb db, int rev, int limit) async {
    final found = await db.query(
      r'''
      SELECT rev, entity, entity_id::text, op FROM change_log
      WHERE user_id = $1::uuid AND rev > $2 ORDER BY rev LIMIT $3
      ''',
      [db.userId.value, rev, limit + 1],
    );
    final page = [
      for (final row in found.take(limit))
        (
          rev: row[0]! as int,
          entity: _byTable[row[1]]!,
          id: row[2]! as String,
          op: ChangeOp.values.byName(row[3]! as String),
        ),
    ];
    final rows = {
      for (final entity in Entity.values)
        entity: await _rows(db, entity, [
          for (final change in page)
            if (change.entity == entity && change.op == ChangeOp.upsert)
              change.id,
        ]),
    };

    return SyncBatch(
      rev: page.lastOrNull?.rev ?? rev,
      changes: [
        for (final change in page)
          Change(
            entity: change.entity.table,
            id: change.id,
            op: change.op,
            row: rows[change.entity]![change.id],
          ),
      ],
      hasMore: found.length > limit,
    );
  }

  /// The replicated columns of the rows with [ids], by id.
  static Future<Map<String, Map<String, Object?>>> _rows(
    ScopedDb db,
    Entity entity,
    List<String> ids,
  ) async {
    if (ids.isEmpty) return {};

    final params = [db.userId.value, TypedValue(Type.uuidArray, ids)];
    final rows = await switch (entity) {
      Entity.users => db.query(
        r'SELECT * FROM users WHERE id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.sessions => db.query(
        r'SELECT * FROM sessions WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.accounts => db.query(
        r'SELECT * FROM accounts WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.balanceSnapshots => db.query(
        'SELECT * FROM balance_snapshots '
        r'WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      // Only the user has them, so nobody else learns of the link.
      Entity.transactions => db.query(r'''
        SELECT t.*, (
          SELECT bool_and(l.is_author) FROM shared_links l
          WHERE l.user_id = t.user_id AND l.transaction_id = t.id
        ) AS is_record_author
        FROM transactions t WHERE t.user_id = $1::uuid AND t.id = ANY($2)
        ''', params),
      Entity.transactionHistory => db.query(
        'SELECT * FROM transaction_history '
        r'WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.transfers => db.query(
        r'SELECT * FROM transfers WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.reviewItems => db.query(
        r'SELECT * FROM review_items WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.planItems => db.query(
        r'SELECT * FROM plan_items WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.planVersions => db.query(
        r'SELECT * FROM plan_versions WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.periods => db.query(
        r'SELECT * FROM periods WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.payouts => db.query(
        r'SELECT * FROM payouts WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.itemMarks => db.query(
        r'SELECT * FROM item_marks WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.deviations => db.query(
        r'SELECT * FROM deviations WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.reserveEntries => db.query(
        'SELECT * FROM reserve_entries '
        r'WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.savingsEvents => db.query(
        r'SELECT * FROM savings_events WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.transferRules => db.query(
        r'SELECT * FROM transfer_rules WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.templates => db.query(
        r'SELECT * FROM templates WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.notificationSources => db.query(
        'SELECT * FROM notification_sources '
        r'WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.imports => db.query(
        r'SELECT * FROM imports WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.counterparties => db.query(
        r'SELECT * FROM counterparties WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.debtRecords => db.query(
        r'SELECT * FROM debt_records WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.exchanges => db.query(
        r'SELECT * FROM exchanges WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      Entity.scenarios => db.query(
        r'SELECT * FROM scenarios WHERE user_id = $1::uuid AND id = ANY($2)',
        params,
      ),
      // As the user sees it. The login is all that there is of the other one.
      Entity.pairs => db.query(r'''
        SELECT p.id, u.login AS partner, p.status,
          coalesce(p.invited_by = $1::uuid, false) AS is_inviter,
          p.invited_at, coalesce(p.currency, (
            SELECT primary_currency FROM users WHERE id = p.invited_by
          )) AS currency,
          CASE p.default_shares->>'type'
            WHEN 'percent' THEN jsonb_build_object('type', 'percent', 'own',
              CASE p.user_a WHEN $1::uuid
                THEN (p.default_shares->>'a')::int
                ELSE 100 - (p.default_shares->>'a')::int END)
            ELSE p.default_shares END AS default_shares
        FROM pairs p
        LEFT JOIN users u
          ON u.id IN (p.user_a, p.user_b) AND u.id <> $1::uuid
        WHERE $1::uuid IN (p.user_a, p.user_b) AND p.id = ANY($2)
        ''', params),
      Entity.sharedExpenses => db.query(_sharedExpenses, params),
      Entity.settlements => db.query(_settlements, params),
      Entity.sharedHistory => db.query(r'''
        SELECT h.*, CASE p.user_a WHEN $1::uuid THEN 'a' ELSE 'b' END AS side
        FROM shared_history h JOIN pairs p ON p.id = h.pair_id
        WHERE $1::uuid IN (p.user_a, p.user_b) AND h.id = ANY($2)
        ''', params),
    };

    return {
      for (final row in rows.map((row) => row.toColumnMap()))
        row['id']! as String: ReplicaCodec.encode(entity, seenByMember(row)),
    };
  }
}
