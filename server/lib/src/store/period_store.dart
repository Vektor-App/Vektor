import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import 'change_log.dart';
import 'scoped_db.dart';

/// Opens the initial period, which has no payout.
Future<void> insertInitialPeriod(
  ScopedDb db, {
  required String id,
  required LocalDate start,
  required LocalDate? nextExpected,
}) async {
  await db.query(
    r'''
    INSERT INTO periods (user_id, id, kind, status, start_date,
      next_expected_date)
    VALUES ($1::uuid, $2::uuid, 'initial', 'open', $3::text::date,
      $4::text::date)
    ''',
    [db.userId.value, id, '$start', nextExpected?.toString()],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}

/// The date of the payout that will close the period, null without a schedule.
Future<void> setNextExpected(
  ScopedDb db,
  String periodId,
  LocalDate? date,
) async {
  await db.query(
    r'''
    UPDATE periods SET next_expected_date = $3::text::date
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, periodId, date?.toString()],
  );
  await db.record(Entity.periods, periodId, ChangeOp.upsert);
}

/// The payout that is confirmed for [expectedDate], with its amount in minor
/// units. Null when none is.
Future<({String id, int amount})?> findPayout(
  ScopedDb db,
  LocalDate expectedDate,
) async {
  final rows = await db.query(
    r'''
    SELECT id::text, amount FROM payouts
    WHERE user_id = $1::uuid AND expected_date = $2::text::date
    ''',
    [db.userId.value, '$expectedDate'],
  );
  if (rows.isEmpty) return null;

  final [id, amount] = rows.single;

  return (id: id! as String, amount: amount! as int);
}

/// Closes the period: [end] is the first day of the next one.
Future<void> closePeriod(
  ScopedDb db,
  String id, {
  required LocalDate end,
  required DateTime at,
}) async {
  await db.query(
    r'''
    UPDATE periods SET status = 'closed', end_date = $3::text::date,
      closed_at = $4
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, '$end', at],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}

/// The payout that closes the period [closedId], with the forecast that this
/// period had for it.
Future<void> insertPayout(
  ScopedDb db, {
  required String id,
  required LocalDate expectedDate,
  required LocalDate actualDate,
  required Money amount,
  required String? transactionId,
  required Corridor? expected,
  required String closedId,
  required CommandId commandId,
}) async {
  await db.query(
    r'''
    INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
      transaction_id, expected_at_confirm, forecast_at_prev_open, no_payout,
      command_id)
    SELECT $1::uuid, $2::uuid, $3::text::date, $4::text::date, $5, $6::uuid,
      $7, next_forecast->'income', $5 = 0, $9::uuid
    FROM periods WHERE user_id = $1::uuid AND id = $8::uuid
    ''',
    [
      db.userId.value,
      id,
      '$expectedDate',
      '$actualDate',
      TypedValue(Type.bigInteger, amount.minor),
      transactionId,
      TypedValue(Type.jsonb, expected?.toJson()),
      closedId,
      commandId.value,
    ],
  );
  await db.record(Entity.payouts, id, ChangeOp.upsert);
}

/// What the payout has now. With another amount, [was] before it, it gets an
/// entry in its history.
Future<void> updatePayout(
  ScopedDb db,
  String id, {
  required Money was,
  required Money amount,
  required String? transactionId,
  required String? reason,
  required DateTime at,
}) async {
  final entry = {
    'at': at.toIso8601String(),
    'was': was.toJson(),
    'became': amount.toJson(),
    'reason': ?reason,
  };
  await db.query(
    r'''
    UPDATE payouts SET amount = $3, no_payout = $3 = 0,
      transaction_id = $4::uuid,
      history = CASE WHEN amount = $3 THEN history
        ELSE coalesce(history, '[]') || $5 END
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      TypedValue(Type.bigInteger, amount.minor),
      transactionId,
      TypedValue(Type.jsonb, [entry]),
    ],
  );
  await db.record(Entity.payouts, id, ChangeOp.upsert);
}

/// Opens the period of the payout. The rest of it comes with [savePeriodPlan].
Future<void> insertRegularPeriod(
  ScopedDb db, {
  required String id,
  required String payoutId,
  required LocalDate start,
  required LocalDate? nextExpected,
}) async {
  await db.query(
    r'''
    INSERT INTO periods (user_id, id, kind, status, start_date, payout_id,
      next_expected_date)
    VALUES ($1::uuid, $2::uuid, 'regular', 'open', $3::text::date, $4::uuid,
      $5::text::date)
    ''',
    [db.userId.value, id, '$start', payoutId, nextExpected?.toString()],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}

/// What the period keeps from its first day: its allocation, the forecast of the
/// payout after it and what it did to the dates of the goals, by plan item.
Future<void> savePeriodPlan(
  ScopedDb db,
  String id, {
  required List<PayoutDeduction> allocation,
  required PayoutView? nextForecast,
  required Map<String, GoalDates> goalDates,
}) async {
  await db.query(
    r'''
    UPDATE periods SET allocation = $3, next_forecast = $4, goal_dates = $5
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [
      db.userId.value,
      id,
      TypedValue(Type.jsonb, [for (final group in allocation) group.toJson()]),
      TypedValue(Type.jsonb, nextForecast?.toJson()),
      TypedValue(Type.jsonb, {
        for (final MapEntry(:key, :value) in goalDates.entries)
          key: value.toJson(),
      }),
    ],
  );
  await db.record(Entity.periods, id, ChangeOp.upsert);
}

/// The marks of the payments from [from] on are those of the new period: paid
/// while the payout was late, or marked before one that came early.
Future<void> moveMarks(
  ScopedDb db, {
  required String fromPeriod,
  required String toPeriod,
  required LocalDate from,
  required LocalDate? until,
}) async {
  final rows = await db.query(
    r'''
    UPDATE item_marks SET period_id = $3::uuid
    WHERE user_id = $1::uuid AND occurrence >= $4::text::date
      AND ($5::text IS NULL OR occurrence < $5::text::date)
      AND (period_id IS NULL OR period_id = $2::uuid)
    RETURNING id::text
    ''',
    [db.userId.value, fromPeriod, toPeriod, '$from', until?.toString()],
  );

  for (final row in rows) {
    await db.record(Entity.itemMarks, row.single! as String, ChangeOp.upsert);
  }
}

/// Whether the payment that the transaction has paid is of a closed period.
Future<bool> hasPaidInClosedPeriod(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT 1 FROM item_marks m
    JOIN periods p ON p.user_id = m.user_id
      AND p.id = coalesce(m.carried_to, m.period_id)
    WHERE m.user_id = $1::uuid AND m.transaction_id = $2::uuid
      AND p.status = 'closed'
    ''',
    [db.userId.value, transactionId],
  );

  return rows.isNotEmpty;
}

Future<void> insertDeviation(
  ScopedDb db, {
  required String id,
  required String periodId,
  required ItemRef item,
  required DeviationChange change,
  String? reason,
  Set<String> after = const {},
  List<Object?>? cutFrom,
}) async {
  await db.query(
    r'''
    INSERT INTO deviations (user_id, id, period_id, item_id, occurrence, change,
      reason, after_transactions, cut_from)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4::uuid, $5::text::date, $6, $7,
      $8, $9)
    ''',
    [
      db.userId.value,
      id,
      periodId,
      item.itemId,
      item.occurrence?.toString(),
      TypedValue(Type.jsonb, change.toJson()),
      reason,
      TypedValue(Type.jsonb, after.isEmpty ? null : after.toList()),
      TypedValue(Type.jsonb, cutFrom),
    ],
  );
  await db.record(Entity.deviations, id, ChangeOp.upsert);
}

/// The deviations [ids] as a cut keeps them, see [undoCuts].
Future<List<Object?>> deviationsToKeep(ScopedDb db, List<String> ids) async {
  final rows = await db.query(
    r'''
    SELECT jsonb_build_object('occurrence', occurrence, 'change', change,
      'reason', reason, 'after', after_transactions)
    FROM deviations
    WHERE user_id = $1::uuid AND id = ANY($2::text[]::uuid[]) ORDER BY rev
    ''',
    [db.userId.value, ids],
  );

  return [for (final row in rows) row.single];
}

/// Takes back the cuts of "no payout" in the period [periodId], and gives the
/// items what the cuts have replaced.
Future<void> undoCuts(ScopedDb db, String periodId, RandomSource random) async {
  final cuts = await db.query(
    r'''
    SELECT id::text, item_id::text, cut_from FROM deviations
    WHERE user_id = $1::uuid AND period_id = $2::uuid AND cut_from IS NOT NULL
    ORDER BY rev
    ''',
    [db.userId.value, periodId],
  );

  for (final [id, itemId, kept] in cuts) {
    await deleteDeviation(db, id! as String);

    for (final was in (kept! as List<Object?>).cast<Map<String, Object?>>()) {
      await insertDeviation(
        db,
        id: random.uuid(),
        periodId: periodId,
        item: ItemRef(itemId! as String, switch (was['occurrence']) {
          final String date => LocalDate.parse(date),
          _ => null,
        }),
        change: DeviationChange.fromJson(was['change']),
        reason: was['reason'] as String?,
        after: {...?(was['after'] as List<Object?>?)?.cast()},
      );
    }
  }
}

/// The deviation goes to the period that its payment or event is in now. There
/// it is no cut of "no payout" any more: that was of the period before.
Future<void> moveDeviation(ScopedDb db, String id, String periodId) async {
  await db.query(
    r'''
    UPDATE deviations SET period_id = $3::uuid, cut_from = NULL
    WHERE user_id = $1::uuid AND id = $2::uuid
    ''',
    [db.userId.value, id, periodId],
  );
  await db.record(Entity.deviations, id, ChangeOp.upsert);
}

Future<void> deleteDeviation(ScopedDb db, String id) async {
  await db.query(
    r'DELETE FROM deviations WHERE user_id = $1::uuid AND id = $2::uuid',
    [db.userId.value, id],
  );
  await db.record(Entity.deviations, id, ChangeOp.delete);
}

/// What changes the contingency reserve when a period closes. [amount] has its
/// sign, [was] is what was there before.
Future<void> insertReserveEntry(
  ScopedDb db, {
  required String id,
  required String kind,
  required Money amount,
  required Money was,
  required String periodId,
  required DateTime at,
}) async {
  await db.query(
    r'''
    INSERT INTO reserve_entries (user_id, id, kind, amount, period_id, was,
      became, at)
    VALUES ($1::uuid, $2::uuid, $3, $4, $5::uuid, $6, $7, $8)
    ''',
    [
      db.userId.value,
      id,
      kind,
      TypedValue(Type.bigInteger, amount.minor),
      periodId,
      TypedValue(Type.bigInteger, was.minor),
      TypedValue(Type.bigInteger, (was + amount).minor),
      at,
    ],
  );
  await db.record(Entity.reserveEntries, id, ChangeOp.upsert);
}

/// What was covered of an expense "for people and the unexpected" of a closed
/// period. All amounts are above 0.
class ClosedExpense {
  const ClosedExpense({
    required this.transactionId,
    required this.periodId,
    required this.closedAmount,
    required this.closedCovered,
    required this.amount,
    required this.covered,
    this.added = const [],
  });

  final String transactionId;
  final String periodId;

  /// When the period closed, or when it was first counted after that.
  final int closedAmount;
  final int closedCovered;

  /// Now. 0 when it is not an expense of the period any more: it can come back.
  final int amount;

  /// Now, of [closedAmount].
  final int covered;

  /// What it has got since then, above [closedAmount]: each time the amount and
  /// what the reserve has covered of it.
  final List<(int amount, int covered)> added;

  int get coveredInAll => added.fold(covered, (sum, part) => sum + part.$2);

  ClosedExpense withPart({
    int? amount,
    required int covered,
    List<(int, int)>? added,
  }) => ClosedExpense(
    transactionId: transactionId,
    periodId: periodId,
    closedAmount: closedAmount,
    closedCovered: closedCovered,
    amount: amount ?? this.amount,
    covered: covered,
    added: added ?? this.added,
  );
}

Future<void> saveClosedExpense(ScopedDb db, ClosedExpense expense) => db.query(
  r'''
  INSERT INTO covered_expenses (user_id, transaction_id, period_id,
    closed_amount, closed_covered, amount, covered, added)
  VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7, $8)
  ON CONFLICT (user_id, transaction_id, period_id) DO UPDATE
    SET amount = excluded.amount, covered = excluded.covered,
      added = excluded.added
  ''',
  [
    db.userId.value,
    expense.transactionId,
    expense.periodId,
    TypedValue(Type.bigInteger, expense.closedAmount),
    TypedValue(Type.bigInteger, expense.closedCovered),
    TypedValue(Type.bigInteger, expense.amount),
    TypedValue(Type.bigInteger, expense.covered),
    TypedValue(Type.jsonb, [
      for (final (amount, covered) in expense.added) [amount, covered],
    ]),
  ],
);

/// An expense "for people and the unexpected" of a closed period that has another
/// amount [now] than it [was] saved with. Without [was] it is a new one.
typedef ChangedExpense = ({
  String transactionId,
  String periodId,
  ClosedExpense? was,
  int now,
});

/// First those that have become less. The [ignored] ones are not expenses "for
/// people and the unexpected", those [forPeople] are, whatever they are for now.
Future<List<ChangedExpense>> findChangedExpenses(
  ScopedDb db, {
  required Iterable<String> ignored,
  required Iterable<String> forPeople,
}) async {
  final rows = await db.query(
    r'''
    WITH expenses AS (
      SELECT t.id, p.id AS period_id, -coalesce(t.remaining, t.amount) AS amount
      FROM transactions t
      JOIN periods p ON p.user_id = t.user_id
        AND t.occurred_on >= p.start_date AND t.occurred_on < p.end_date
      WHERE t.user_id = $1::uuid AND p.kind = 'regular' AND p.status = 'closed'
        AND (t.assignment->>'type' = 'peopleUnexpected' OR t.id = ANY($3))
        AND t.id <> ALL($2)
        AND coalesce(t.remaining, t.amount) < 0
        AND t.deleted_at IS NULL AND t.merged_into IS NULL
        AND t.status <> 'cancelled'
        AND NOT EXISTS (
          SELECT 1 FROM review_items i
          WHERE i.user_id = t.user_id AND i.transaction_id = t.id
            AND i.kind = 'duplicate' AND i.status = 'waiting'
        )
    ), known AS (
      SELECT * FROM covered_expenses WHERE user_id = $1::uuid
    )
    SELECT coalesce(e.id, k.transaction_id)::text,
      coalesce(e.period_id, k.period_id)::text, k.closed_amount,
      k.closed_covered, k.amount, k.covered, k.added, coalesce(e.amount, 0)
    FROM known k
    FULL JOIN expenses e ON e.id = k.transaction_id
      AND e.period_id = k.period_id
    WHERE k.amount IS DISTINCT FROM coalesce(e.amount, 0)
    ORDER BY coalesce(e.amount, 0) - coalesce(k.amount, 0), 1, 2
    ''',
    [
      db.userId.value,
      TypedValue(Type.uuidArray, [...ignored]),
      TypedValue(Type.uuidArray, [...forPeople]),
    ],
  );

  return [
    for (final row in rows)
      (
        transactionId: row[0]! as String,
        periodId: row[1]! as String,
        was: row[2] == null ? null : _closedExpense(row),
        now: row[7]! as int,
      ),
  ];
}

/// Those that have less than they had when their period closed, although their
/// amount has room for it.
Future<List<ClosedExpense>> findShortExpenses(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT transaction_id::text, period_id::text, closed_amount,
      closed_covered, amount, covered, added
    FROM covered_expenses
    WHERE user_id = $1::uuid AND covered < least(amount, closed_covered)
    ORDER BY 1, 2
    ''',
    [db.userId.value],
  );

  return rows.map(_closedExpense).toList();
}

ClosedExpense _closedExpense(List<Object?> row) => ClosedExpense(
  transactionId: row[0]! as String,
  periodId: row[1]! as String,
  closedAmount: row[2]! as int,
  closedCovered: row[3]! as int,
  amount: row[4]! as int,
  covered: row[5]! as int,
  added: [
    for (final part in row[6]! as List<Object?>)
      if (part case [final int amount, final int covered]) (amount, covered),
  ],
);

/// What is in the contingency reserve, without the expenses of the open period.
Future<int> loadReserve(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT coalesce(sum(amount), 0)::bigint FROM reserve_entries
    WHERE user_id = $1::uuid
    ''',
    [db.userId.value],
  );

  return rows.single.single! as int;
}

/// Sets the mark of the item on [occurrence]: there is one for each date.
/// Without [periodId] the period of the item is not open yet.
Future<void> setItemMark(
  ScopedDb db, {
  required String id,
  required String itemId,
  required LocalDate occurrence,
  required String? periodId,
  required String mark,
  required DateTime at,
  String? transactionId,
  String? carriedTo,
}) async {
  final rows = await db.query(
    r'''
    INSERT INTO item_marks (user_id, id, item_id, occurrence, period_id, mark,
      transaction_id, carried_to, marked_at)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4::text::date, $5::uuid, $6,
      $7::uuid, $8::uuid, $9)
    ON CONFLICT (user_id, item_id, occurrence) DO UPDATE
      SET period_id = excluded.period_id, mark = excluded.mark,
        transaction_id = excluded.transaction_id,
        carried_to = excluded.carried_to, marked_at = excluded.marked_at
    RETURNING id::text
    ''',
    [
      db.userId.value,
      id,
      itemId,
      '$occurrence',
      periodId,
      mark,
      transactionId,
      carriedTo,
      at,
    ],
  );
  await db.record(
    Entity.itemMarks,
    rows.single.single! as String,
    ChangeOp.upsert,
  );
}

/// The payment that was paid with the transaction is not paid any more.
Future<void> deleteItemMarkOf(ScopedDb db, String transactionId) async {
  final rows = await db.query(
    r'''
    SELECT item_id::text, occurrence::text FROM item_marks
    WHERE user_id = $1::uuid AND transaction_id = $2::uuid
    ''',
    [db.userId.value, transactionId],
  );

  for (final [itemId, occurrence] in rows) {
    await deleteItemMark(
      db,
      itemId! as String,
      LocalDate.parse(occurrence! as String),
    );
  }
}

/// The item is open again. One that was carried to the open period stays so.
Future<void> deleteItemMark(
  ScopedDb db,
  String itemId,
  LocalDate occurrence,
) async {
  final params = [db.userId.value, itemId, '$occurrence'];
  final carried = await db.query(r'''
    UPDATE item_marks SET mark = 'carried', transaction_id = NULL
    WHERE user_id = $1::uuid AND item_id = $2::uuid
      AND occurrence = $3::text::date AND carried_to IS NOT NULL
    RETURNING id::text
    ''', params);

  if (carried.isNotEmpty) {
    return db.record(
      Entity.itemMarks,
      carried.single.single! as String,
      ChangeOp.upsert,
    );
  }

  final rows = await db.query(r'''
    DELETE FROM item_marks
    WHERE user_id = $1::uuid AND item_id = $2::uuid
      AND occurrence = $3::text::date
    RETURNING id::text
    ''', params);
  await db.record(
    Entity.itemMarks,
    rows.single.single! as String,
    ChangeOp.delete,
  );
}
