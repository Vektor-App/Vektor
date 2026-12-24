import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';

/// The only columns that leave the server.
abstract final class ReplicaCodec {
  static Map<String, Object?> encode(
    Entity entity,
    Map<String, Object?> row,
  ) => {
    for (final column in _columns(entity)) column: _json(column, row[column]),
  };

  static List<String> _columns(Entity entity) => switch (entity) {
    Entity.users => const [
      'login',
      'language',
      'primary_currency',
      'second_currency',
      'time_zone',
      'threshold_primary',
      'threshold_second',
      'modules',
      'setup_step',
    ],
    Entity.sessions => const [
      'id',
      'device_id',
      'device_name',
      'created_at',
      'last_seen_at',
    ],
    Entity.accounts => const [
      'id',
      'name',
      'type',
      'currency_role',
      'status',
      'archived_at',
    ],
    Entity.balanceSnapshots => const [
      'id',
      'account_id',
      'amount',
      'kind',
      'source',
      'moment',
      'moment_rank',
      'recorded_at',
      'transaction_id',
    ],
    Entity.transactions => const [
      'id',
      'account_id',
      'amount',
      'occurred_at',
      'occurred_on',
      'source',
      'source_ref',
      'notification_key',
      'external_id',
      'statement_key',
      'status',
      'hold_kept_at',
      'kind',
      'assignment',
      'transfer_id',
      'merged_into',
      'discrepancy_of_snapshot',
      'remaining',
      'merchant',
      'statement_line',
      'deleted_at',
    ],
    Entity.transactionHistory => const [
      'id',
      'transaction_id',
      'at',
      'field',
      'was',
      'became',
    ],
    Entity.transfers => const [
      'id',
      'debit_tx',
      'credit_tx',
      'assignment',
      'by_rule',
    ],
    Entity.reviewItems => const [
      'id',
      'kind',
      'reason',
      'status',
      'transaction_id',
      'other_transaction_id',
      'package',
      'device_id',
      'device_name',
      'source_ref',
      'posted_at',
    ],
  };

  /// A date without a time comes from the database as its midnight in UTC.
  static Object? _json(String column, Object? value) => switch (value) {
    DateTime() when column == 'occurred_on' =>
      '${LocalDate(value.year, value.month, value.day)}',
    DateTime() => value.toIso8601String(),
    _ => value,
  };
}
