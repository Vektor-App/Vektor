import 'package:postgres/postgres.dart';

import 'scoped_db.dart';
import 'shared_store.dart';

/// The rows the engine computes from, as they are in the database.
typedef StateRows = ({
  List<Row> accounts,
  List<Row> snapshots,
  List<Row> unseenRecords,
  List<Row> transactions,
  List<Row> transfers,
  List<Row> reviewItems,
  List<Row> sources,
  List<Row> dismissedPairs,
  List<Row> planItems,
  List<Row> planVersions,
  List<Row> periods,
  List<Row> payouts,
  List<Row> itemMarks,
  List<Row> deviations,
  List<Row> reserveEntries,
  List<Row> savingsEvents,
  List<Row> debts,
  List<Row> shared,
  List<Row> scenarios,
  List<Row> changesInArchive,
});

/// The values of a row by column.
typedef Row = Map<String, Object?>;

/// What a feed depends on besides the rows: any change of them raises the rev.
typedef FeedUser = ({int rev, String? timeZone, String? primaryCurrency});

Future<FeedUser> loadFeedUser(ScopedDb db) async {
  final rows = await db.query(
    'SELECT rev, time_zone, primary_currency FROM users '
    r'WHERE id = $1::uuid',
    [db.userId.value],
  );
  final row = rows.single;

  return (
    rev: row[0]! as int,
    timeZone: row[1] as String?,
    primaryCurrency: row[2] as String?,
  );
}

/// The records of the ledgers, with the own links.
const _shared =
    '''
  SELECT e.*, p.currency, l.transaction_id::text,
    $isOtherCurrencySql AS is_other_currency,
    CASE p.user_a WHEN \$1::uuid THEN 'a' ELSE 'b' END AS side
  FROM pairs p
  JOIN (
    SELECT id::text, pair_id, amount, date, payer, shares, NULL AS what_for,
      deleted FROM shared_expenses
    UNION ALL
    SELECT id::text, pair_id, amount, date, payer, NULL, NULL, deleted
    FROM settlements
  ) e ON e.pair_id = p.id
  LEFT JOIN shared_links l
    ON l.user_id = \$1::uuid AND l.record_id = e.id::uuid
  WHERE \$1::uuid IN (p.user_a, p.user_b) AND NOT e.deleted
  ORDER BY p.id
''';

/// One query for each table, whatever the number of rows. The order is that of
/// the records: among equal ones the last counts.
Future<StateRows> loadStateRows(ScopedDb db) async {
  final user = [db.userId.value];

  return (
    accounts: _rows(
      await db.query(r'''
      SELECT id::text, type, currency_role, status FROM accounts
      WHERE user_id = $1::uuid ORDER BY name, id
      ''', user),
    ),
    snapshots: _rows(
      await db.query(r'''
      SELECT id::text, account_id::text, amount, kind, source, moment,
        moment_rank, recorded_at, transaction_id::text, rev, date
      FROM balance_snapshots WHERE user_id = $1::uuid ORDER BY rev
      ''', user),
    ),
    unseenRecords: _rows(
      await db.query(r'''
      SELECT snapshot_id::text, transaction_id::text, instead_id::text
      FROM unseen_records WHERE user_id = $1::uuid ORDER BY transaction_id
      ''', user),
    ),
    transactions: _rows(
      await db.query(r'''
      SELECT id::text, account_id::text, coalesce(remaining, amount) AS amount,
        occurred_at, occurred_on, status, assignment, transfer_id::text,
        source, notification_key, statement_key, external_id, merged_into::text,
        deleted_at IS NOT NULL AS is_deleted, discrepancy_of_snapshot::text,
        device_id::text, own_amount, own_status, recorded_rev,
        amount AS difference, import_id::text, (
          SELECT rev FROM imports
          WHERE user_id = $1::uuid AND id = transactions.import_id
        ) AS import_rev
      FROM transactions WHERE user_id = $1::uuid ORDER BY rev
      ''', user),
    ),
    transfers: _rows(
      await db.query(r'''
      SELECT id::text, assignment, debit_tx::text, credit_tx::text,
        other_account::text, by_rule, CASE WHEN by_rule THEN (
          SELECT min(at) FROM transaction_history
          WHERE user_id = $1::uuid AND field = 'assignment'
            AND transaction_id IN (debit_tx, credit_tx)
            AND became->>'type' = 'toSavings'
        ) END AS rule_applied_at
      FROM transfers WHERE user_id = $1::uuid
      ''', user),
    ),
    reviewItems: _rows(
      await db.query(r'''
      SELECT id::text, kind, transaction_id::text, other_transaction_id::text
      FROM review_items WHERE user_id = $1::uuid AND status = 'waiting'
      ORDER BY rev
      ''', user),
    ),
    sources: _rows(
      await db.query(r'''
      SELECT device_id::text, package, app_label, silence_days, warning_hidden,
        greatest(last_notification_at, chosen_at, (
          SELECT max(created_at) FROM sessions
          WHERE user_id = $1::uuid AND device_id = n.device_id
        )) AS heard_at
      FROM notification_sources n WHERE user_id = $1::uuid
      ORDER BY app_label, id
      ''', user),
    ),
    dismissedPairs: _rows(
      await db.query(r'''
      SELECT tx_a::text, tx_b::text FROM dismissed_pairs
      WHERE user_id = $1::uuid
      ''', user),
    ),
    planItems: _rows(
      await db.query(r'''
      SELECT id::text, status FROM plan_items
      WHERE user_id = $1::uuid ORDER BY id
      ''', user),
    ),
    planVersions: _rows(
      await db.query(r'''
      SELECT id::text, item_id::text, kind, effective_from, data,
        coalesce(created_at <= (
          SELECT max(closed_at) FROM periods WHERE user_id = $1::uuid
        ), false) AS is_fixed
      FROM plan_versions WHERE user_id = $1::uuid ORDER BY item_id, seq
      ''', user),
    ),
    periods: _rows(
      await db.query(r'''
      SELECT id::text, kind, start_date, end_date, payout_id::text,
        next_expected_date, allocation
      FROM periods WHERE user_id = $1::uuid ORDER BY start_date
      ''', user),
    ),
    payouts: _rows(
      await db.query(r'''
      SELECT id::text, expected_date, actual_date, amount, transaction_id::text
      FROM payouts WHERE user_id = $1::uuid ORDER BY expected_date
      ''', user),
    ),
    itemMarks: _rows(
      await db.query(r'''
      SELECT item_id::text, occurrence, mark, transaction_id::text,
        period_id::text, carried_to::text,
        coalesce(marked_at > (
          SELECT max(closed_at) FROM periods WHERE user_id = $1::uuid
        ), false) AS is_after_payout
      FROM item_marks
      WHERE user_id = $1::uuid
      ''', user),
    ),
    deviations: _rows(
      await db.query(r'''
      SELECT id::text, period_id::text, item_id::text, occurrence, change,
        after_transactions
      FROM deviations
      WHERE user_id = $1::uuid ORDER BY rev
      ''', user),
    ),
    reserveEntries: _rows(
      await db.query(r'''
      SELECT amount FROM reserve_entries WHERE user_id = $1::uuid
      ''', user),
    ),
    savingsEvents: _rows(
      await db.query(r'''
      SELECT kind, target, amount, at, transaction_id::text FROM savings_events
      WHERE user_id = $1::uuid
      ''', user),
    ),
    debts: _rows(
      await db.query(r'''
      SELECT r.id::text, r.counterparty_id::text, r.kind, r.amount, r.date,
        r.expected_date, r.transaction_id::text,
        c.status = 'active' AS is_active
      FROM debt_records r JOIN counterparties c
        ON c.user_id = r.user_id AND c.id = r.counterparty_id
      WHERE r.user_id = $1::uuid ORDER BY r.counterparty_id
      ''', user),
    ),
    shared: _rows(await db.query(_shared, user)),
    scenarios: _rows(
      await db.query(r'''
      SELECT id::text, name, changes FROM scenarios
      WHERE user_id = $1::uuid AND enabled ORDER BY name, id
      ''', user),
    ),
    // An account that is archived does not change before it is back.
    changesInArchive: _rows(
      await db.query(r'''
      SELECT t.id::text, h.id IS NOT NULL AS is_renamed, h.was, EXISTS (
        SELECT 1 FROM review_items i
        WHERE i.user_id = t.user_id AND i.transaction_id = t.id
          AND i.kind = 'duplicate' AND i.status <> 'waiting' AND i.rev > a.rev
      ) AS is_decided
      FROM accounts a
      JOIN transactions t ON t.user_id = a.user_id AND t.account_id = a.id
      LEFT JOIN LATERAL (
        SELECT id, was FROM transaction_history
        WHERE user_id = t.user_id AND transaction_id = t.id
          AND field = 'assignment' AND rev > a.rev
        ORDER BY rev LIMIT 1
      ) h ON true
      WHERE a.user_id = $1::uuid AND a.status = 'archived'
      ''', user),
    ),
  );
}

List<Row> _rows(Result result) => [for (final row in result) row.toColumnMap()];
