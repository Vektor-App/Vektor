import 'package:test/test.dart';
import 'package:vektor_core/vektor_core.dart' hide EverydaySpending;
import 'package:vektor_server/src/engine/everyday_spending.dart';
import 'package:vektor_server/src/engine/feed_builder.dart';
import 'package:vektor_server/src/engine/state_loader.dart';
import 'package:vektor_server/src/engine/user_state.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/db.dart';
import 'package:vektor_server/src/store/sync_store.dart';

import '../support/auth_harness.dart';

const _password = 'correct horse';

/// `_id(12)`: the ids of the rows below.
String _id(int n) => '00000000-0000-4000-8000-${'$n'.padLeft(12, '0')}';

final _card = _id(1);
final _cash = _id(2);
final _bank = _id(3);
final _old = _id(4);

Map<String, Object?> _eur(int minor) => {'minor': minor, 'currency': 'EUR'};

void main() {
  late AuthHarness server;

  setUp(() async {
    server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await server.command(token, 'updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
    });
  });

  /// Inserts [rows] of the user. The first is recorded first.
  Future<void> insert(String table, String columns, List<String> rows) async {
    for (final (i, row) in rows.indexed) {
      await server.rows(
        'INSERT INTO $table (user_id, rev, $columns) '
        'SELECT id, ${i + 1}, $row FROM users',
      );
    }
  }

  Future<UserState> load() async {
    final [[id]] = await server.rows('SELECT id::text FROM users');

    return SyncStore(server.db).snapshot(
      UserId(id! as String),
      (db) async => (await StateLoader.load(db))!,
    );
  }

  /// The feed, and the everyday spending of the open period.
  Future<(FeedView, int)> compute() async {
    final state = await load();

    return (
      FeedBuilder.build(state, server.clock.now()),
      EverydaySpending.actual(state, state.openPeriod!).minor,
    );
  }

  BalanceView of(FeedView feed, String account) => feed.current.balances
      .singleWhere((balance) => balance.accountId == account);

  Future<void> addAccounts() =>
      insert('accounts', 'id, name, type, currency_role, status, archived_at', [
        for (final (id, status) in [
          (_card, "'active', NULL"),
          (_cash, "'active', NULL"),
          (_bank, "'active', NULL"),
          (_old, "'archived', now()"),
        ])
          "'$id', 'Account', 'everyday', 'primary', $status",
      ]);

  Future<void> addSnapshots(List<String> rows) => insert(
    'balance_snapshots',
    'id, account_id, amount, kind, source, moment, moment_rank, recorded_at, '
        'transaction_id',
    rows,
  );

  Future<void> addTransactions(String more, List<String> rows) => insert(
    'transactions',
    'id, account_id, amount, occurred_at, occurred_on, status, source, kind'
        '$more',
    rows,
  );

  Future<void> openPeriod() => insert(
    'periods',
    'id, kind, status, start_date, next_expected_date',
    ["'${_id(90)}', 'initial', 'open', '2026-12-20', '2027-01-15'"],
  );

  // Each expense is another power of two, so a sum tells which ones count.
  test('a balance counts each transaction that is effective, once', () async {
    await addAccounts();
    await openPeriod();
    await addSnapshots([
      // Of one moment: the one recorded later wins, not the last row.
      "'${_id(11)}', '$_card', 100000, 'available', 'manual', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:02Z', NULL",
      "'${_id(12)}', '$_card', 77700, 'available', 'manual', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:01Z', NULL",
      "'${_id(13)}', '$_old', 999900, 'available', 'manual', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:00Z', NULL",
    ]);
    await addTransactions(', deleted_at, merged_into', [
      for (final (n, status, more) in [
        (0, 'posted', 'NULL, NULL'),
        (1, 'posted', 'now(), NULL'),
        (2, 'posted', "NULL, '${_id(100)}'"),
        (3, 'cancelled', 'NULL, NULL'),
        (4, 'hold', 'NULL, NULL'),
        // Pairs of possible duplicates: waiting and dismissed.
        (5, 'posted', 'NULL, NULL'),
        (6, 'posted', 'NULL, NULL'),
        (7, 'posted', 'NULL, NULL'),
        (8, 'posted', 'NULL, NULL'),
      ])
        "'${_id(100 + n)}', '$_card', ${-(1 << n)}, '2026-12-20 18:00Z', "
            "'2026-12-20', '$status', 'manual', 'everyday', $more",
    ]);
    await insert(
      'review_items',
      'id, kind, status, transaction_id, other_transaction_id',
      [
        "'${_id(21)}', 'duplicate', 'waiting', '${_id(106)}', '${_id(105)}'",
        "'${_id(22)}', 'duplicate', 'dismissed', '${_id(108)}', '${_id(107)}'",
      ],
    );

    final (feed, everyday) = await compute();

    const counted = 1 + 16 + 32 + 128 + 256;
    expect(of(feed, _card).available.toJson(), _eur(100000 - counted));
    expect(of(feed, _card).holds.toJson(), _eur(-16));
    expect(feed.current.reviewCount, 1);
    // Without the archived account.
    expect(feed.canSpend.untilPayout.toJson(), _eur(100000 - counted));
    expect(feed.current.balances, hasLength(1));
    expect(everyday, counted);
  });

  test('a notification has its transaction in its balance', () async {
    await addAccounts();
    await openPeriod();
    await addTransactions('', [
      "'${_id(100)}', '$_cash', -64, '2026-12-20 10:05Z', '2026-12-20', "
          "'posted', 'notification', 'everyday'",
    ]);
    await addSnapshots([
      "'${_id(11)}', '$_cash', 50000, 'available', 'notification', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:00Z', '${_id(100)}'",
    ]);
    await insert('transfers', 'id, by_rule, assignment', [
      "'${_id(31)}', false, NULL",
      "'${_id(32)}', false, '{\"type\": \"everyday\"}'",
    ]);
    await addTransactions(', assignment, transfer_id', [
      for (final (n, more) in [
        (0, "'{\"type\": \"largeOther\"}', NULL"),
        (1, "NULL, '${_id(31)}'"),
        (2, "NULL, '${_id(32)}'"),
      ])
        "'${_id(110 + n)}', '$_cash', ${-(1 << n)}, '2026-12-21 10:00Z', "
            "'2026-12-21', 'posted', 'manual', 'everyday', $more",
    ]);

    final (feed, everyday) = await compute();

    expect(of(feed, _cash).available.toJson(), _eur(50000 - 1 - 2 - 4));
    expect(of(feed, _cash).source, BalanceSource.notification);
    // Only the transfer that is marked as everyday.
    expect(everyday, 4);
  });

  test('a transaction has what the matchers compare', () async {
    await addAccounts();
    await addTransactions(', notification_key, statement_key, merged_into', [
      "'${_id(100)}', '$_card', -1, '2026-12-20 10:00Z', '2026-12-20', "
          "'posted', 'notification', 'everyday', 'key', NULL, NULL",
      "'${_id(101)}', '$_card', -1, NULL, '2026-12-21', "
          "'posted', 'statement', 'everyday', NULL, 'line', '${_id(100)}'",
    ]);

    expect(
      [
        for (final t in (await load()).transactions)
          (t.source, t.notificationKey, t.statementKey, t.mergedInto),
      ],
      [
        (BalanceSource.notification, 'key', null, null),
        (BalanceSource.statement, null, 'line', _id(100)),
      ],
    );
  });

  test('a statement is the posted balance of the end of its day', () async {
    await addAccounts();
    await openPeriod();
    // The end of December 20 in Berlin.
    const midnight = '2026-12-20 23:00Z';
    await addSnapshots([
      "'${_id(11)}', '$_bank', 300000, 'available', 'manual', "
          "'2026-12-20 08:00Z', 1, '2026-12-20 08:00Z', NULL",
      "'${_id(12)}', '$_bank', 200000, 'posted', 'statement', "
          "'$midnight', 0, '2026-12-22 08:00Z', NULL",
    ]);
    await addTransactions(', discrepancy_of_snapshot, remaining, assignment', [
      "'${_id(100)}', '$_bank', -1, '2026-12-20 09:00Z', '2026-12-20', "
          "'hold', 'notification', 'everyday', NULL, NULL, NULL",
      "'${_id(101)}', '$_bank', -2, NULL, '2026-12-21', 'posted', "
          "'statement', 'everyday', NULL, NULL, NULL",
      // Of 90000, a late expense explained all but 60000.
      "'${_id(102)}', '$_bank', -90000, '2026-12-22 08:00Z', '2026-12-22', "
          "'posted', 'statement', 'discrepancy', '${_id(12)}', -60000, "
          "'{\"type\": \"largeOther\"}'",
    ]);

    final (feed, everyday) = await compute();

    final balance = of(feed, _bank);
    expect(balance.available.toJson(), _eur(200000 - 1 - 2));
    expect(balance.posted!.toJson(), _eur(200000 - 2));
    expect(balance.holds.toJson(), _eur(-1));
    expect(balance.source, BalanceSource.statement);
    expect(balance.asOf, DateTime.utc(2026, 12, 20, 22, 59, 59));
    // 300000 - 60000 - 199997.
    expect(everyday, 40003);
  });

  test('of the plan only what is active and in force counts', () async {
    await addAccounts();
    await openPeriod();
    await addSnapshots([
      "'${_id(11)}', '$_card', 100000, 'available', 'manual', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:00Z', NULL",
    ]);
    await insert('plan_items', 'id, kind, status, archived_at', [
      for (final (n, status) in [
        (41, "'active', NULL"),
        (42, "'archived', now()"),
        (43, "'deleted', NULL"),
      ])
        "'${_id(n)}', 'mandatoryPayment', $status",
    ]);
    String version(
      int n,
      int item,
      int seq,
      String kind,
      String from,
      int? sum,
    ) {
      final data = sum == null
          ? 'NULL'
          : "'{\"type\": \"mandatoryPayment\", \"name\": \"Rent\", "
                '"amount": {"minor": $sum, "currency": "EUR"}, '
                '"frequency": {"type": "everyPeriod", "day": 28}, '
                "\"accountId\": \"$_card\"}'";

      return "'${_id(n)}', '${_id(item)}', $seq, '$kind', '$from', $data, "
          'now()';
    }

    await insert(
      'plan_versions',
      'id, item_id, seq, kind, effective_from, data, created_at',
      [
        // Made in the order of seq, not in that of the rows.
        version(54, 41, 4, 'undo', '2026-12-01', null),
        version(52, 41, 2, 'changed', '2026-12-01', 4000),
        version(53, 41, 3, 'changed', '2026-12-01', 8000),
        version(51, 41, 1, 'added', '2026-01-01', 1000),
        version(61, 42, 1, 'added', '2026-01-01', 16000),
        version(71, 43, 1, 'added', '2026-01-01', 32000),
        version(72, 43, 2, 'deleted', '2026-12-20', null),
      ],
    );

    final (feed, _) = await compute();

    expect(feed.canSpend.untilPayout.toJson(), _eur(100000 - 4000));
    final payment = feed.canSpend.terms.last.items.single;
    expect((payment.id, '${payment.occurrence}'), (_id(41), '2026-12-28'));
  });

  test('the reserve is the sum of its entries', () async {
    await addAccounts();
    await openPeriod();
    await addSnapshots([
      "'${_id(11)}', '$_card', 100000, 'available', 'manual', "
          "'2026-12-20 10:00Z', 1, '2026-12-20 10:00Z', NULL",
    ]);
    await insert('plan_items', 'id, kind, status', [
      "'${_id(41)}', 'reserveAccount', 'active'",
    ]);
    await insert(
      'plan_versions',
      'id, item_id, seq, kind, effective_from, data, created_at',
      [
        "'${_id(51)}', '${_id(41)}', 1, 'added', '2026-12-01', "
            '\'{"type": "reserveAccount", "accountId": "$_card"}\', now()',
      ],
    );
    await insert('reserve_entries', 'id, kind, amount, was, became, at', [
      "'${_id(81)}', 'replenish', 9000, 0, 9000, now()",
      "'${_id(82)}', 'consume', -5000, 9000, 4000, now()",
      "'${_id(83)}', 'correction', 2000, 4000, 6000, now()",
    ]);

    final (feed, _) = await compute();

    expect(feed.current.reserve!.amount.toJson(), _eur(6000));
    expect(feed.canSpend.untilPayout.toJson(), _eur(94000));
  });

  test('the reserve is never below 0', () async {
    await expectLater(
      insert('reserve_entries', 'id, kind, amount, was, became, at', [
        "'${_id(81)}', 'consume', -5000, 4000, -1000, now()",
      ]),
      throwsA(isA<DbException>().having((e) => e.code, 'code', '23514')),
    );
  });
}
