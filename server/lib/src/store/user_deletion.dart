import '../ids.dart';
import 'db.dart';

/// Every table with rows of a user, except `sessions` and `users`, and `pairs`
/// with their ledgers: see `leavePairs`. A row goes before the ones it refers to.
const _deletions = [
  // These two refer to transactions, and transactions to them.
  r'''
  UPDATE transactions SET transfer_id = NULL, discrepancy_of_snapshot = NULL
  WHERE user_id = $1::uuid
    AND (transfer_id IS NOT NULL OR discrepancy_of_snapshot IS NOT NULL)
  ''',
  r'DELETE FROM shared_links WHERE user_id = $1::uuid',
  r'DELETE FROM debt_records WHERE user_id = $1::uuid',
  r'DELETE FROM exchanges WHERE user_id = $1::uuid',
  r'DELETE FROM counterparties WHERE user_id = $1::uuid',
  r'DELETE FROM scenarios WHERE user_id = $1::uuid',
  r'DELETE FROM covered_expenses WHERE user_id = $1::uuid',
  r'DELETE FROM dismissed_pairs WHERE user_id = $1::uuid',
  r'DELETE FROM unseen_records WHERE user_id = $1::uuid',
  r'DELETE FROM review_items WHERE user_id = $1::uuid',
  r'DELETE FROM transaction_history WHERE user_id = $1::uuid',
  r'DELETE FROM savings_events WHERE user_id = $1::uuid',
  r'DELETE FROM reserve_entries WHERE user_id = $1::uuid',
  r'DELETE FROM deviations WHERE user_id = $1::uuid',
  r'DELETE FROM item_marks WHERE user_id = $1::uuid',
  r'DELETE FROM periods WHERE user_id = $1::uuid',
  r'DELETE FROM payouts WHERE user_id = $1::uuid',
  r'DELETE FROM plan_versions WHERE user_id = $1::uuid',
  r'DELETE FROM plan_items WHERE user_id = $1::uuid',
  r'DELETE FROM transfers WHERE user_id = $1::uuid',
  r'DELETE FROM balance_snapshots WHERE user_id = $1::uuid',
  r'DELETE FROM transactions WHERE user_id = $1::uuid',
  r'DELETE FROM imports WHERE user_id = $1::uuid',
  r'DELETE FROM notification_sources WHERE user_id = $1::uuid',
  r'DELETE FROM templates WHERE user_id = $1::uuid',
  r'DELETE FROM transfer_rules WHERE user_id = $1::uuid',
  r'DELETE FROM accounts WHERE user_id = $1::uuid',
  r'DELETE FROM applied_commands WHERE user_id = $1::uuid',
  r'DELETE FROM change_log WHERE user_id = $1::uuid',
  r'DELETE FROM auth_events WHERE user_id = $1::uuid',
];

Future<void> deleteUserData(Tx tx, UserId id) async {
  for (final sql in _deletions) {
    await tx.execute(sql, parameters: [id.value]);
  }
}
