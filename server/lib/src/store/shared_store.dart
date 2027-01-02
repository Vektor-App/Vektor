import 'package:postgres/postgres.dart';
import 'package:vektor_core/vektor_core.dart';

import '../ids.dart';
import 'change_log.dart';
import 'scoped_db.dart';

/// A shared expense or a settlement (UC-23), as the user sees it.
class SharedEntry {
  const SharedEntry({
    required this.id,
    required this.pairId,
    required this.amount,
    required this.date,
    required this.payer,
    required this.shares,
    this.whatFor,
    this.isDeleted = false,
  });

  final String id;
  final String pairId;
  final Money amount;
  final LocalDate date;
  final Payer payer;

  /// Null for a settlement.
  final ShareSpec? shares;
  final String? whatFor;
  final bool isDeleted;

  bool get isSettlement => shares == null;

  SharedEntry copyWith({
    Money? amount,
    LocalDate? date,
    Payer? payer,
    ShareSpec? shares,
    String? whatFor,
    bool? isDeleted,
  }) => SharedEntry(
    id: id,
    pairId: pairId,
    amount: amount ?? this.amount,
    date: date ?? this.date,
    payer: payer ?? this.payer,
    shares: shares ?? this.shares,
    whatFor: switch (whatFor) {
      null => this.whatFor,
      '' => null,
      final text => text,
    },
    isDeleted: isDeleted ?? this.isDeleted,
  );

  /// As it is stored, see [_stored].
  Map<String, Object?> _fields(String side) => {
    'amount': amount.toJson(),
    'date': '$date',
    'payer': _memberOf(side, payer),
    if (shares case final shares?) 'shares': _stored(side, shares),
    if (!isSettlement) 'whatFor': whatFor,
    'deleted': isDeleted,
  };
}

/// The tables of a pair call its members `a` and `b`. Which of them pays, for
/// the one who is [side].
String _memberOf(String side, Payer payer) =>
    (side == 'a') == (payer == Payer.me) ? 'a' : 'b';

Payer _payerOf(String side, Object? member) =>
    member == side ? Payer.me : Payer.partner;

Map<String, Object?> _stored(String side, ShareSpec shares) => switch (shares) {
  EqualShares() => shares.toJson(),
  PercentShares(:final own) => {
    'type': 'percent',
    'a': side == 'a' ? own : 100 - own,
  },
  AmountShares(:final own, :final partner) => {
    'type': 'amounts',
    'a': (side == 'a' ? own : partner).toJson(),
    'b': (side == 'a' ? partner : own).toJson(),
  },
};

ShareSpec sharesSeenBy(String side, Object? stored) =>
    ShareSpec.fromJson(switch (stored) {
      {'type': 'percent', 'a': final int a} => {
        'type': 'percent',
        'own': side == 'a' ? a : 100 - a,
      },
      {'type': 'amounts', 'a': final a, 'b': final b} => {
        'type': 'amounts',
        'own': side == 'a' ? a : b,
        'partner': side == 'a' ? b : a,
      },
      _ => stored,
    });

/// What is stored of a record or of its history as the member of its `side`
/// sees it. Any other row stays as it is.
Map<String, Object?> seenByMember(Map<String, Object?> row) {
  final side = row['side'];
  if (side is! String) return row;

  Object? seen(String name, Object? value) => switch ((name, value)) {
    ('payer', final String member) => _payerOf(side, member).name,
    ('shares', final Object stored) => sharesSeenBy(side, stored).toJson(),
    ('was' || 'became', final Map<String, Object?> fields) => {
      for (final MapEntry(:key, :value) in fields.entries)
        key: seen(key, value),
    },
    _ => value,
  };

  return {
    for (final MapEntry(:key, :value) in row.entries) key: seen(key, value),
    'is_own': row['member'] == side,
  };
}

/// Null when no ledger of the user has it: nobody else learns of it.
Future<SharedEntry?> findSharedEntry(ScopedDb db, String id) async {
  final rows = await db.query(
    r'''
    SELECT e.id::text, e.pair_id::text, e.amount, e.date, e.payer, e.shares,
      e.what_for, e.deleted, p.currency,
      CASE p.user_a WHEN $1::uuid THEN 'a' ELSE 'b' END AS side
    FROM (
      SELECT id, pair_id, amount, date, payer, shares, what_for, deleted
      FROM shared_expenses WHERE id = $2::uuid
      UNION ALL
      SELECT id, pair_id, amount, date, payer, NULL, NULL, deleted
      FROM settlements WHERE id = $2::uuid
    ) e JOIN pairs p ON p.id = e.pair_id
    WHERE $1::uuid IN (p.user_a, p.user_b)
    ''',
    [db.userId.value, id],
  );

  return rows.map((row) => sharedEntryOf(row.toColumnMap())).firstOrNull;
}

SharedEntry sharedEntryOf(Map<String, Object?> row) {
  final side = row['side']! as String;
  final date = row['date']! as DateTime;

  return SharedEntry(
    id: row['id']! as String,
    pairId: row['pair_id']! as String,
    amount: Money(row['amount']! as int, currencies[row['currency']]!),
    date: LocalDate(date.year, date.month, date.day),
    payer: _payerOf(side, row['payer']),
    shares: switch (row['shares']) {
      null => null,
      final stored => sharesSeenBy(side, stored),
    },
    whatFor: row['what_for'] as String?,
    isDeleted: row['deleted']! as bool,
  );
}

/// The sum of what counts in the ledger, without the record [id].
Future<int> sumOfLedger(
  ScopedDb db,
  String pairId, {
  required String without,
}) async {
  final rows = await db.query(
    r'''
    SELECT coalesce(sum(e.amount), 0)::bigint FROM (
      SELECT id, pair_id, amount, deleted FROM shared_expenses
      UNION ALL SELECT id, pair_id, amount, deleted FROM settlements
    ) e JOIN pairs p ON p.id = e.pair_id
    WHERE $1::uuid IN (p.user_a, p.user_b) AND p.id = $2::uuid
      AND e.id <> $3::uuid AND NOT e.deleted
    ''',
    [db.userId.value, pairId, without],
  );

  return rows.single.single! as int;
}

/// Writes the record [next], which was [was], with its history, for both
/// members. Nothing when nothing has changed.
Future<void> saveSharedEntry(
  ScopedDb db,
  SharedEntry next, {
  required SharedEntry? was,
  required String historyId,
  required DateTime at,
}) async {
  final pairId = next.pairId;
  final side = await _sideOf(db, pairId);
  final before = was?._fields(side);
  final fields = next._fields(side);
  final changed = {
    for (final name in fields.keys)
      if (before == null
          ? name != 'deleted' && fields[name] != null
          : '${before[name]}' != '${fields[name]}')
        name,
  };
  if (changed.isEmpty) return;

  final values = [
    next.id,
    pairId,
    next.amount.minor,
    '${next.date}',
    fields['payer'],
    next.isDeleted,
  ];
  final entity = next.isSettlement ? Entity.settlements : Entity.sharedExpenses;

  if (next.isSettlement) {
    await db.query(r'''
      INSERT INTO settlements (id, pair_id, amount, date, payer, deleted)
      VALUES ($1::uuid, $2::uuid, $3, $4::text::date, $5, $6)
      ON CONFLICT (id) DO UPDATE SET amount = excluded.amount,
        date = excluded.date, payer = excluded.payer,
        deleted = excluded.deleted
      ''', values);
  } else {
    await db.query(
      r'''
      INSERT INTO shared_expenses
        (id, pair_id, amount, date, payer, deleted, shares, what_for)
      VALUES ($1::uuid, $2::uuid, $3, $4::text::date, $5, $6, $7, $8)
      ON CONFLICT (id) DO UPDATE SET amount = excluded.amount,
        date = excluded.date, payer = excluded.payer,
        deleted = excluded.deleted, shares = excluded.shares,
        what_for = excluded.what_for
      ''',
      [
        ...values,
        TypedValue(Type.jsonb, fields['shares']),
        TypedValue(Type.text, next.whatFor),
      ],
    );
  }

  await db.recordShared(entity, next.id, pairId: pairId);

  Object only(Map<String, Object?> fields) => {
    for (final name in changed) name: fields[name],
  };
  await db.query(
    r'''
    INSERT INTO shared_history (id, pair_id, record_id, member, at, was, became)
    VALUES ($1::uuid, $2::uuid, $3::uuid, $4, $5, $6, $7)
    ''',
    [
      historyId,
      pairId,
      next.id,
      side,
      at,
      TypedValue(Type.jsonb, before == null ? null : only(before)),
      TypedValue(Type.jsonb, only(fields)),
    ],
  );
  await db.recordShared(Entity.sharedHistory, historyId, pairId: pairId);
}

Future<String> _sideOf(ScopedDb db, String pairId) async {
  final rows = await db.query(
    r'''
    SELECT CASE user_a WHEN $1::uuid THEN 'a' ELSE 'b' END FROM pairs
    WHERE id = $2::uuid AND $1::uuid IN (user_a, user_b)
    ''',
    [db.userId.value, pairId],
  );

  return rows.single.single! as String;
}

/// Whether the money of the record `e` of the pair `p` went from an account of
/// the user `$1` in another currency, or came to one: what the link `l` says of
/// it counts only without a transaction, and not for an expense that the other
/// one has paid. A settlement has no `e.shares`.
const isOtherCurrencySql = r'''
  coalesce(l.is_other_currency AND l.transaction_id IS NULL AND (
    e.shares IS NULL
    OR e.payer = CASE p.user_a WHEN $1::uuid THEN 'a' ELSE 'b' END
  ), false)
''';

/// The transaction of the user whose money the record is. One with neither a
/// transaction nor an [amount] is there only for [isOtherCurrency], as it is
/// stored: see [isOtherCurrencySql].
typedef SharedLink = ({
  String? transactionId,
  int amount,
  bool isAuthor,
  bool isOtherCurrency,
});

Future<SharedLink?> findSharedLink(ScopedDb db, String recordId) async {
  final rows = await db.query(
    r'''
    SELECT transaction_id::text, amount, is_author, is_other_currency
    FROM shared_links
    WHERE user_id = $1::uuid AND record_id = $2::uuid
    ''',
    [db.userId.value, recordId],
  );

  return rows
      .map(
        (row) => (
          transactionId: row[0] as String?,
          amount: row[1]! as int,
          isAuthor: row[2]! as bool,
          isOtherCurrency: row[3]! as bool,
        ),
      )
      .firstOrNull;
}

/// With the amount and the date that the transaction has now, whose account is
/// in the currency of the ledger. Null as [isAuthor]: as before.
Future<void> setSharedLink(
  ScopedDb db,
  SharedEntry entry,
  String transactionId, {
  bool? isAuthor,
}) => _changeLink(db, entry.id, () async {
  await db.query(
    r'''
    INSERT INTO shared_links
      (user_id, record_id, pair_id, transaction_id, amount, date, is_author)
    SELECT user_id, $2::uuid, $3::uuid, id, abs(coalesce(remaining, amount)),
      occurred_on, coalesce($5, false)
    FROM transactions WHERE user_id = $1::uuid AND id = $4::uuid
    ON CONFLICT (user_id, record_id) DO UPDATE SET
      transaction_id = excluded.transaction_id, amount = excluded.amount,
      date = excluded.date,
      is_author = coalesce($5, shared_links.is_author),
      is_other_currency = false
    ''',
    [
      db.userId.value,
      entry.id,
      entry.pairId,
      transactionId,
      TypedValue(Type.boolean, isAuthor),
    ],
  );
});

/// The record stays without a transaction for now, and is known as the one of
/// the user.
Future<void> clearSharedLink(ScopedDb db, String recordId) =>
    _changeLink(db, recordId, () async {
      await db.query(
        r'''
    UPDATE shared_links SET transaction_id = NULL, is_other_currency = false
    WHERE user_id = $1::uuid AND record_id = $2::uuid
    ''',
        [db.userId.value, recordId],
      );
    });

Future<void> deleteSharedLink(ScopedDb db, String recordId) =>
    _changeLink(db, recordId, () async {
      await db.query(
        'DELETE FROM shared_links '
        r'WHERE user_id = $1::uuid AND record_id = $2::uuid',
        [db.userId.value, recordId],
      );
    });

/// What only the user knows of the [entry]. A link that is there only for that
/// goes with it.
Future<void> setOtherCurrency(
  ScopedDb db,
  SharedEntry entry, {
  required bool isOther,
}) => _changeLink(db, entry.id, () async {
  final ids = [db.userId.value, entry.id];

  if (isOther) {
    await db.query(
      r'''
      INSERT INTO shared_links
        (user_id, record_id, pair_id, amount, date, is_author,
          is_other_currency)
      VALUES ($1::uuid, $2::uuid, $3::uuid, 0, $4::text::date, false, true)
      ON CONFLICT (user_id, record_id) DO UPDATE SET is_other_currency = true
      ''',
      [...ids, entry.pairId, '${entry.date}'],
    );

    return;
  }

  await db.query(r'''
    DELETE FROM shared_links WHERE user_id = $1::uuid AND record_id = $2::uuid
      AND transaction_id IS NULL AND amount = 0
    ''', ids);
  await db.query(r'''
    UPDATE shared_links SET is_other_currency = false
    WHERE user_id = $1::uuid AND record_id = $2::uuid
    ''', ids);
});

/// `is_record_author` of a transaction and `is_other_currency` of a record are
/// read from the link, so each is another row after a [change] of that. Only for
/// the user: the other one does not learn that there is a link.
Future<void> _changeLink(
  ScopedDb db,
  String recordId,
  Future<void> Function() change,
) async {
  final was = await findSharedLink(db, recordId);
  await change();
  final became = await findSharedLink(db, recordId);

  if ((was?.isOtherCurrency ?? false) != (became?.isOtherCurrency ?? false)) {
    final entry = (await findSharedEntry(db, recordId))!;
    final entity = entry.isSettlement
        ? Entity.settlements
        : Entity.sharedExpenses;
    await db.record(entity, recordId, ChangeOp.upsert);
  }

  if (was?.transactionId == became?.transactionId &&
      was?.isAuthor == became?.isAuthor) {
    return;
  }

  for (final id in {?was?.transactionId, ?became?.transactionId}) {
    await db.record(Entity.transactions, id, ChangeOp.upsert);
  }
}

/// A transaction of a record that is deleted, or that the other one says was
/// paid the other way round.
typedef UndoneLink = ({String recordId, String transactionId, bool isMeant});

Future<List<UndoneLink>> findUndoneLinks(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT l.record_id::text, l.transaction_id::text,
      t.deleted_at IS NULL AND t.status <> 'cancelled'
        AND t.merged_into IS NULL AND coalesce(
          t.assignment->>'expenseId', t.assignment->>'settlementId', ''
        ) = l.record_id::text
    FROM shared_links l
    JOIN pairs p ON p.id = l.pair_id AND $1::uuid IN (p.user_a, p.user_b)
    JOIN transactions t ON t.user_id = l.user_id AND t.id = l.transaction_id
    JOIN LATERAL (
      SELECT payer, deleted FROM shared_expenses WHERE id = l.record_id
      UNION ALL SELECT payer, deleted FROM settlements WHERE id = l.record_id
    ) e ON true
    WHERE l.user_id = $1::uuid AND (e.deleted OR (t.amount < 0) <> (
      e.payer = CASE p.user_a WHEN $1::uuid THEN 'a' ELSE 'b' END
    ))
    ''',
    [db.userId.value],
  );

  return [
    for (final row in rows)
      (
        recordId: row[0]! as String,
        transactionId: row[1]! as String,
        isMeant: row[2]! as bool,
      ),
  ];
}

/// A transaction that is not what it was when its record was compared with it.
/// The [amount] and the [date] are null when they are the old ones. [isMeant]:
/// it still is of the record, maybe as a possible duplicate, which keeps what it
/// is for in the review. The ledger of a broken pair stays as it is.
typedef ChangedLink = ({
  String recordId,
  String transactionId,
  bool isAuthor,
  bool isMeant,
  int? amount,
  LocalDate? date,
});

Future<List<ChangedLink>> findChangedLinks(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT * FROM (
      SELECT l.record_id::text, l.transaction_id::text, l.is_author,
        t.deleted_at IS NULL AND t.status <> 'cancelled'
          AND t.merged_into IS NULL AND (
            coalesce(
              t.assignment->>'expenseId', t.assignment->>'settlementId', ''
            ) = l.record_id::text
            OR EXISTS (
              SELECT 1 FROM review_items i
              WHERE i.user_id = l.user_id AND i.transaction_id = t.id
                AND i.kind = 'duplicate' AND i.status = 'waiting'
                AND coalesce(
                  i.purpose->'assignment'->>'expenseId',
                  i.purpose->'assignment'->>'settlementId'
                ) = l.record_id::text
            )
          ) AS is_meant,
        nullif(abs(coalesce(t.remaining, t.amount)), l.amount) AS amount,
        nullif(t.occurred_on, l.date) AS date
      FROM shared_links l
      JOIN pairs p ON p.id = l.pair_id AND $1::uuid IN (p.user_a, p.user_b)
      JOIN transactions t ON t.user_id = l.user_id AND t.id = l.transaction_id
      WHERE l.user_id = $1::uuid AND p.status = 'active'
    ) link
    WHERE NOT is_meant OR amount IS NOT NULL OR date IS NOT NULL
    ''',
    [db.userId.value],
  );

  return [
    for (final row in rows)
      (
        recordId: row[0]! as String,
        transactionId: row[1]! as String,
        isAuthor: row[2]! as bool,
        isMeant: row[3]! as bool,
        amount: row[4] as int?,
        date: switch (row[5]) {
          final DateTime day => LocalDate(day.year, day.month, day.day),
          _ => null,
        },
      ),
  ];
}

/// The others whose ledger can change with the transactions of the user.
Future<List<UserId>> findLinkedPartners(ScopedDb db) async {
  final rows = await db.query(
    r'''
    SELECT DISTINCT (CASE p.user_a WHEN $1::uuid THEN p.user_b
      ELSE p.user_a END)::text
    FROM shared_links l JOIN pairs p ON p.id = l.pair_id
    WHERE l.user_id = $1::uuid AND $1::uuid IN (p.user_a, p.user_b)
      AND p.status = 'active'
    ''',
    [db.userId.value],
  );

  return [for (final row in rows) UserId(row.single! as String)];
}
