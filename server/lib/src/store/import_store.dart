import 'dart:convert';

import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'ledger_store.dart';
import 'scoped_db.dart';

/// When the file with this hash was imported. Null if it was not.
Future<DateTime?> findImportedAt(ScopedDb db, String fileHash) async {
  final rows = await db.query(
    r'''
    SELECT imported_at FROM imports
    WHERE user_id = $1::uuid AND file_hash = $2
    ''',
    [db.userId.value, fileHash],
  );

  return rows.firstOrNull?.single as DateTime?;
}

Future<void> insertImport(
  ScopedDb db,
  String id,
  ImportRequest request, {
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO imports (user_id, id, file_name, file_hash, period_from,
      period_to, line_count, template_id, imported_at)
    VALUES ($1::uuid, $2::uuid, $3, $4, $5::text::date, $6::text::date, $7,
      $8::uuid, $9)
    ''',
    [
      db.userId.value,
      id,
      request.fileName,
      request.fileHash,
      '${request.period.from}',
      '${request.period.to}',
      request.lines.length,
      request.templateId,
      at,
    ],
  );
  await db.record(Entity.imports, id, ChangeOp.upsert);
}

/// Counts the rows of the tables that a large statement fills, also those of
/// this transaction. PostgreSQL can have counted while they were not committed
/// or after a preview: for zero rows it does not use the primary key, and each
/// check of a reference reads everything of the user. Until the end nothing
/// else counts them, another import waits for it.
Future<void> refreshStatistics(ScopedDb db) =>
    db.query('ANALYZE transactions, transfers');

/// A line of a statement to insert as a transaction.
typedef NewLine = ({
  String id,
  String key,
  ImportLine line,
  DateTime? occurredAt,
  bool isLarge,

  /// What waits for the user because of it: it is large, or it may be the same
  /// as the transaction [firstId]. Null when nothing does.
  String? reviewItemId,
  String? firstId,

  /// The one that has the line as a side.
  NewTransfer? transfer,
});

/// A transfer to save, new or with its second side, and what has changed for its
/// sides.
typedef NewTransfer = ({
  StoredTransfer transfer,

  /// The sides that were not in it.
  List<String> joined,
  List<({String id, String transactionId, Assignment? was, Assignment? became})>
  history,

  /// Whether what waited in the "review" queue for its sides does not any more.
  bool isSettled,

  /// Of the item for it, when the user has to say what it is for and neither
  /// side has one.
  String? reviewItemId,
});

/// Inserts the [lines] of the import with their items in the "review" queue and
/// their transfers, in a few queries for all of them.
Future<void> insertLines(
  ScopedDb db,
  List<NewLine> lines, {
  required String importId,
  required String accountId,
  required DateTime at,
}) async {
  // No arrays with nulls: an empty text stands for one.
  TypedValue<List<String>> texts(String? Function(NewLine line) of) =>
      TypedValue(Type.textArray, [for (final line in lines) of(line) ?? '']);

  final rev = await db.recordAll(Entity.transactions, [
    for (final line in lines) line.id,
  ]);
  await db.query(
    r'''
    INSERT INTO transactions (user_id, account_id, import_id, source, status,
      rev, id, amount, occurred_at, occurred_on, external_id, statement_key,
      merchant, statement_line, kind, recorded_rev)
    SELECT $1::uuid, $2::uuid, $3::uuid, 'statement', 'posted', $4 + n - 1, id,
      amount, nullif(at, '')::timestamptz, day::date, nullif(external_id, ''),
      key, nullif(merchant, ''), text, kind, $4 - 1
    FROM unnest($5, $6, $7, $8, $9, $10, $11, $12, $13) WITH ORDINALITY AS line
      (id, amount, at, day, external_id, key, merchant, text, kind, n)
    ''',
    [
      db.userId.value,
      accountId,
      importId,
      TypedValue(Type.bigInteger, rev),
      TypedValue(Type.uuidArray, [for (final line in lines) line.id]),
      TypedValue(Type.bigIntegerArray, [
        for (final line in lines) line.line.amount.minor,
      ]),
      texts((line) => line.occurredAt?.toUtc().toIso8601String()),
      texts((line) => '${line.line.occurredOn}'),
      texts((line) => line.line.externalId),
      texts((line) => line.key),
      texts((line) => line.line.merchant),
      texts((line) => line.line.statementLine),
      texts((line) => line.isLarge ? 'large' : 'everyday'),
    ],
  );

  final transfers = [for (final line in lines) ?line.transfer];
  if (transfers.isNotEmpty) await _saveTransfers(db, transfers, at: at);

  final waiting = [
    for (final line in lines)
      if (line.reviewItemId != null) line,
  ];
  if (waiting.isEmpty) return;

  final itemIds = [for (final line in waiting) line.reviewItemId!];
  final itemRev = await db.recordAll(Entity.reviewItems, itemIds);
  await db.query(
    r'''
    INSERT INTO review_items (user_id, status, rev, id, transaction_id, kind,
      other_transaction_id)
    SELECT $1::uuid, 'waiting', $2 + n - 1, id, transaction_id,
      CASE WHEN first_id = '' THEN 'large' ELSE 'duplicate' END,
      nullif(first_id, '')::uuid
    FROM unnest($3, $4, $5) WITH ORDINALITY AS item
      (id, transaction_id, first_id, n)
    ''',
    [
      db.userId.value,
      TypedValue(Type.bigInteger, itemRev),
      TypedValue(Type.uuidArray, itemIds),
      TypedValue(Type.uuidArray, [for (final line in waiting) line.id]),
      TypedValue(Type.textArray, [
        for (final line in waiting) line.firstId ?? '',
      ]),
    ],
  );
}

/// The same as `saveTransfer`, for all of [all] at once, with the history.
Future<void> _saveTransfers(
  ScopedDb db,
  List<NewTransfer> all, {
  required DateTime at,
}) async {
  final user = db.userId.value;
  TypedValue<List<String>> uuids(Iterable<String> ids) =>
      TypedValue(Type.uuidArray, [...ids]);
  TypedValue<List<String>> texts(Iterable<String?> texts) =>
      TypedValue(Type.textArray, [for (final text in texts) text ?? '']);
  TypedValue<int> rev(int first) => TypedValue(Type.bigInteger, first);
  String? json(Assignment? assignment) =>
      assignment == null ? null : jsonEncode(assignment.toJson());

  final transfers = [for (final NewTransfer(:transfer) in all) transfer];
  final ids = [for (final transfer in transfers) transfer.id];
  await db.query(
    r'''
    INSERT INTO transfers (user_id, rev, id, debit_tx, credit_tx, assignment,
      by_rule, other_account)
    SELECT $1::uuid, $2 + n - 1, id, nullif(debit, '')::uuid,
      nullif(credit, '')::uuid, nullif(assignment, '')::jsonb, by_rule,
      nullif(other, '')::uuid
    FROM unnest($3, $4, $5, $6, $7, $8) WITH ORDINALITY AS transfer
      (id, debit, credit, assignment, by_rule, other, n)
    ON CONFLICT (user_id, id) DO UPDATE
      SET debit_tx = excluded.debit_tx, credit_tx = excluded.credit_tx,
        assignment = excluded.assignment, by_rule = excluded.by_rule,
        other_account = excluded.other_account, rev = excluded.rev
    ''',
    [
      user,
      rev(await db.recordAll(Entity.transfers, ids)),
      uuids(ids),
      texts(transfers.map((transfer) => transfer.debitId)),
      texts(transfers.map((transfer) => transfer.creditId)),
      texts(transfers.map((transfer) => json(transfer.assignment))),
      TypedValue(Type.booleanArray, [
        for (final transfer in transfers) transfer.isByRule,
      ]),
      texts(transfers.map((transfer) => transfer.otherAccountId)),
    ],
  );

  final sides = [
    for (final NewTransfer(:transfer, :joined) in all)
      for (final side in joined) (id: side, of: transfer.id),
  ];
  final sideIds = [for (final side in sides) side.id];
  await db.query(
    r'''
    UPDATE transactions t
    SET transfer_id = side.of, assignment = NULL, rev = $2 + n - 1
    FROM unnest($3, $4) WITH ORDINALITY AS side (id, of, n)
    WHERE t.user_id = $1::uuid AND t.id = side.id
    ''',
    [
      user,
      rev(await db.recordAll(Entity.transactions, sideIds)),
      uuids(sideIds),
      uuids(sides.map((side) => side.of)),
    ],
  );

  final history = all.expand((transfer) => transfer.history).toList();

  if (history.isNotEmpty) {
    final ids = [for (final change in history) change.id];
    await db.query(
      r'''
      INSERT INTO transaction_history (user_id, at, field, rev, id,
        transaction_id, was, became)
      SELECT $1::uuid, $2, 'assignment', $3 + n - 1, id, transaction_id,
        nullif(was, '')::jsonb, nullif(became, '')::jsonb
      FROM unnest($4, $5, $6, $7) WITH ORDINALITY AS change
        (id, transaction_id, was, became, n)
      ''',
      [
        user,
        TypedValue(Type.timestampTz, at),
        rev(await db.recordAll(Entity.transactionHistory, ids)),
        uuids(ids),
        uuids(history.map((change) => change.transactionId)),
        texts(history.map((change) => json(change.was))),
        texts(history.map((change) => json(change.became))),
      ],
    );
  }

  await _updateReview(db, all);
}

/// The same as `putInReview` and `takeOutOfReview`, for all of [all] at once.
Future<void> _updateReview(ScopedDb db, List<NewTransfer> all) async {
  final user = db.userId.value;
  final changed = [
    for (final transfer in all)
      if (transfer.isSettled || transfer.reviewItemId != null) transfer,
  ];
  final rows = await db.query(
    r'''
    SELECT transaction_id::text, id::text, status FROM review_items
    WHERE user_id = $1::uuid AND transaction_id = ANY($2)
      AND kind IN ('large', 'discrepancy')
    ORDER BY status <> 'waiting', status <> 'reviewed', rev
    ''',
    [
      user,
      TypedValue(Type.uuidArray, [
        for (final NewTransfer(:transfer) in changed) ...transfer.sides,
      ]),
    ],
  );
  final transferOf = {
    for (final NewTransfer(:transfer) in changed)
      for (final side in transfer.sides) side: transfer.id,
  };
  final items = <String, List<({String id, String status})>>{};

  for (final [side, id, status] in rows) {
    (items[transferOf[side]!] ??= []).add((
      id: id! as String,
      status: status! as String,
    ));
  }

  final added = <({String id, String side})>[];
  final next = <({String id, String status})>[];

  for (final NewTransfer(:transfer, :joined, :reviewItemId) in changed) {
    final found = items[transfer.id] ?? const [];

    if (reviewItemId != null && found.isEmpty) {
      added.add((id: reviewItemId, side: joined.first));
    }

    for (final (i, (:id, :status)) in found.indexed) {
      final to = reviewItemId != null && i == 0 ? 'waiting' : 'resolved';
      if (status != to) next.add((id: id, status: to));
    }
  }

  if (added.isNotEmpty) {
    final ids = [for (final item in added) item.id];
    await db.query(
      r'''
      INSERT INTO review_items (user_id, status, kind, rev, id, transaction_id)
      SELECT $1::uuid, 'waiting', 'large', $2 + n - 1, id, side
      FROM unnest($3, $4) WITH ORDINALITY AS item (id, side, n)
      ''',
      [
        user,
        TypedValue(
          Type.bigInteger,
          await db.recordAll(Entity.reviewItems, ids),
        ),
        TypedValue(Type.uuidArray, ids),
        TypedValue(Type.uuidArray, [for (final item in added) item.side]),
      ],
    );
  }

  if (next.isNotEmpty) {
    final ids = [for (final item in next) item.id];
    await db.query(
      r'''
      UPDATE review_items i SET status = item.status, rev = $2 + n - 1
      FROM unnest($3, $4) WITH ORDINALITY AS item (id, status, n)
      WHERE i.user_id = $1::uuid AND i.id = item.id
      ''',
      [
        user,
        TypedValue(
          Type.bigInteger,
          await db.recordAll(Entity.reviewItems, ids),
        ),
        TypedValue(Type.uuidArray, ids),
        TypedValue(Type.textArray, [for (final item in next) item.status]),
      ],
    );
  }
}
