import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart' hide Skip;
import 'package:vektor_core/vektor_core.dart';
import 'package:vektor_server/src/ids.dart';
import 'package:vektor_server/src/store/change_log.dart';
import 'package:vektor_server/src/store/db_exception.dart';

import '../support/auth_harness.dart';
import '../support/held_timers.dart';

const _password = 'correct horse';
const _accountA = '1c6b1f0a-7d2e-4c3b-9a8f-0e1d2c3b4a59';
const _accountB = '7e0c5d2b-3a4f-4b6c-8d1e-2f3a4b5c6d7e';
const _maxWait = Duration(seconds: 25);
const _answerTimeout = Duration(seconds: 10);

/// The names of all types of the sealed [Command]: they are in its own file.
List<String> _commandTypes() {
  final source = File('../packages/vektor_core/lib/src/commands/command.dart')
      .readAsStringSync();

  return [
    for (final match in RegExp(
      r'class (\w+)\s+extends\s+Command\b',
    ).allMatches(source))
      match[1]!,
  ];
}

/// Gives [login] an account and a row in every table that hangs on it, with the
/// changes. Returns the ids.
Future<List<(Entity, String)>> _addRows(
  AuthHarness server,
  String login, {
  required String account,
}) async {
  final user =
      (await server.rows("SELECT id::text FROM users WHERE login = '$login'"))
              .single
              .single!
          as String;
  final ids = {
    for (final entity in Entity.values)
      if (entity != Entity.users && entity != Entity.sessions)
        entity: entity == Entity.accounts ? account : server.random.uuid(),
  };
  String key(Entity entity) => "'$user', '${ids[entity]}'";

  for (final sql in [
    '''
    INSERT INTO accounts (user_id, id, name, type, currency_role, status)
    VALUES (${key(Entity.accounts)}, 'Card', 'everyday', 'primary', 'active')
    ''',
    '''
    INSERT INTO balance_snapshots (user_id, id, account_id, amount, kind,
      source, moment, moment_rank, recorded_at)
    VALUES (${key(Entity.balanceSnapshots)}, '$account', 1, 'available',
      'manual', now(), 1, now())
    ''',
    '''
    INSERT INTO transactions
      (user_id, id, account_id, amount, occurred_on, source, status, kind)
    VALUES (${key(Entity.transactions)}, '$account', -1, '2026-12-24',
      'manual', 'posted', 'everyday')
    ''',
    '''
    INSERT INTO transaction_history
      (user_id, id, transaction_id, at, field, was, became)
    VALUES (${key(Entity.transactionHistory)}, '${ids[Entity.transactions]}',
      now(), 'amount', '-2', '-1')
    ''',
    '''
    INSERT INTO transfers (user_id, id, debit_tx, by_rule)
    VALUES (${key(Entity.transfers)}, '${ids[Entity.transactions]}', false)
    ''',
    '''
    INSERT INTO review_items (user_id, id, kind, status, transaction_id)
    VALUES (${key(Entity.reviewItems)}, 'large', 'waiting',
      '${ids[Entity.transactions]}')
    ''',
    '''
    INSERT INTO dismissed_pairs (user_id, tx_a, tx_b, at)
    VALUES ('$user', '${ids[Entity.transactions]}',
      '${ids[Entity.transactions]}', now())
    ''',
    '''
    INSERT INTO unseen_records
      (user_id, snapshot_id, transaction_id, instead_id)
    VALUES ('$user', '${ids[Entity.balanceSnapshots]}',
      '${ids[Entity.transactions]}', '${ids[Entity.transactions]}')
    ''',
    '''
    INSERT INTO plan_items (user_id, id, kind, status)
    VALUES (${key(Entity.planItems)}, 'peopleLine', 'active')
    ''',
    '''
    INSERT INTO plan_versions
      (user_id, id, item_id, seq, kind, effective_from, data, created_at)
    VALUES (${key(Entity.planVersions)}, '${ids[Entity.planItems]}', 1, 'added',
      '2026-12-24', '{"type": "peopleLine", "amount": {"minor": 1,
      "currency": "EUR"}}', now())
    ''',
    '''
    INSERT INTO payouts (user_id, id, expected_date, actual_date, amount,
      transaction_id, no_payout)
    VALUES (${key(Entity.payouts)}, '2026-12-15', '2026-12-16', 1,
      '${ids[Entity.transactions]}', false)
    ''',
    '''
    INSERT INTO periods
      (user_id, id, kind, status, start_date, payout_id, next_expected_date)
    VALUES (${key(Entity.periods)}, 'regular', 'open', '2026-12-16',
      '${ids[Entity.payouts]}', '2027-01-15')
    ''',
    '''
    INSERT INTO item_marks (user_id, id, item_id, occurrence, period_id, mark)
    VALUES (${key(Entity.itemMarks)}, '${ids[Entity.planItems]}', '2026-12-20',
      '${ids[Entity.periods]}', 'paid')
    ''',
    '''
    INSERT INTO deviations (user_id, id, period_id, item_id, occurrence, change)
    VALUES (${key(Entity.deviations)}, '${ids[Entity.periods]}',
      '${ids[Entity.planItems]}', '2026-12-20', '{"type": "skip"}')
    ''',
    '''
    INSERT INTO reserve_entries
      (user_id, id, kind, amount, period_id, was, became, at)
    VALUES (${key(Entity.reserveEntries)}, 'replenish', 1,
      '${ids[Entity.periods]}', 0, 1, now())
    ''',
    '''
    INSERT INTO covered_expenses
      (user_id, transaction_id, period_id, closed_amount, closed_covered,
        amount, covered)
    VALUES ('$user', '${ids[Entity.transactions]}', '${ids[Entity.periods]}',
      1, 1, 1, 1)
    ''',
    '''
    INSERT INTO savings_events (user_id, id, target, kind, amount, was, became,
      recovery_date, transaction_id, at)
    VALUES (${key(Entity.savingsEvents)}, '{"type": "cushion"}', 'withdrawal',
      -1, 1, 0, '2027-02-15', '${ids[Entity.transactions]}', now())
    ''',
    '''
    INSERT INTO transfer_rules (user_id, id, to_account, amount, target)
    VALUES (${key(Entity.transferRules)}, '$account', 1, '{"type": "cushion"}')
    ''',
    '''
    INSERT INTO templates (user_id, id, kind, body, version)
    VALUES (${key(Entity.templates)}, 'notification', '{}', 1)
    ''',
    '''
    INSERT INTO notification_sources (user_id, id, device_id, device_name,
      package, app_label, template_id, account_id, chosen_at, silence_days,
      warning_hidden)
    VALUES (${key(Entity.notificationSources)}, '$deviceA', 'Phone',
      'com.$login.bank', 'Bank', '${ids[Entity.templates]}', '$account',
      now(), 3, false)
    ''',
    '''
    INSERT INTO imports (user_id, id, file_name, file_hash, period_from,
      period_to, line_count, template_id, imported_at)
    VALUES (${key(Entity.imports)}, '$login.csv', 'hash', '2026-12-01',
      '2026-12-31', 1, '${ids[Entity.templates]}', now())
    ''',
    '''
    UPDATE balance_snapshots SET date = '2026-12-23',
      import_id = '${ids[Entity.imports]}' WHERE user_id = '$user'
    ''',
    '''
    UPDATE transactions SET import_id = '${ids[Entity.imports]}'
    WHERE user_id = '$user'
    ''',
    '''
    INSERT INTO counterparties (user_id, id, name, status)
    VALUES (${key(Entity.counterparties)}, 'Robin of $login', 'active')
    ''',
    '''
    INSERT INTO debt_records (user_id, id, counterparty_id, kind, amount, date,
      expected_date, transaction_id)
    VALUES (${key(Entity.debtRecords)}, '${ids[Entity.counterparties]}', 'lent',
      1, '2026-12-22', '2027-03-20', '${ids[Entity.transactions]}')
    ''',
    '''
    INSERT INTO exchanges (user_id, id, from_account, from_amount, to_account,
      to_amount, date, from_tx)
    VALUES (${key(Entity.exchanges)}, '$account', 1, '$account', 1,
      '2026-12-21', '${ids[Entity.transactions]}')
    ''',
    '''
    INSERT INTO scenarios (user_id, id, name, enabled, changes)
    VALUES (${key(Entity.scenarios)}, 'No contract', true, '[]')
    ''',
    '''
    INSERT INTO pairs (id, user_a, status, invited_at, currency)
    VALUES ('${ids[Entity.pairs]}', '$user', 'broken', now(), 'EUR')
    ''',
    '''
    INSERT INTO shared_expenses (id, pair_id, amount, date, payer, shares)
    VALUES ('${ids[Entity.sharedExpenses]}', '${ids[Entity.pairs]}', 1,
      '2026-12-20', 'a', '{"type": "equal"}')
    ''',
    '''
    INSERT INTO settlements (id, pair_id, amount, date, payer)
    VALUES ('${ids[Entity.settlements]}', '${ids[Entity.pairs]}', 1,
      '2026-12-19', 'b')
    ''',
    '''
    INSERT INTO shared_history (id, pair_id, record_id, member, at, became)
    VALUES ('${ids[Entity.sharedHistory]}', '${ids[Entity.pairs]}',
      '${ids[Entity.settlements]}', 'a', now(), '{"payer": "b"}')
    ''',
    '''
    INSERT INTO shared_links (user_id, record_id, pair_id, transaction_id,
      amount, date, is_author)
    VALUES ('$user', '${ids[Entity.sharedExpenses]}', '${ids[Entity.pairs]}',
      '${ids[Entity.transactions]}', 1, '2026-12-24', true)
    ''',
  ]) {
    await server.rows(sql);
  }

  for (final MapEntry(key: entity, value: id) in ids.entries) {
    await server.db.transaction(
      (tx) => ChangeLog.record(tx, [UserId(user)], entity, id, ChangeOp.upsert),
    );
  }

  return [for (final MapEntry(:key, :value) in ids.entries) (key, value)];
}

void main() {
  test("S-2l: A's session uses B's ids", () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    final anna = await server.token('anna', _password);
    await server.token('boris', _password, deviceId: deviceB);
    final session = await server.sessionId('boris', deviceB);
    final foreign = await _addRows(server, 'boris', account: _accountB);
    final added = await _addRows(server, 'anna', account: _accountA);

    await server.command(anna, 'updateSettings', {
      'primaryCurrency': 'EUR',
      'timeZone': 'Europe/Berlin',
      'modules': ['debts', 'secondCurrency', 'sharedExpenses', 'scenarios'],
    });
    final item = foreign.singleWhere((row) => row.$1 == Entity.planItems).$2;
    final payout = foreign.singleWhere((row) => row.$1 == Entity.payouts).$2;
    final period = foreign.singleWhere((row) => row.$1 == Entity.periods).$2;
    final version = foreign
        .singleWhere((row) => row.$1 == Entity.planVersions)
        .$2;
    final transaction = foreign
        .firstWhere((row) => row.$1 == Entity.transactions)
        .$2;
    final reviewItem = foreign
        .singleWhere((row) => row.$1 == Entity.reviewItems)
        .$2;
    final rule = foreign
        .singleWhere((row) => row.$1 == Entity.transferRules)
        .$2;
    final template = foreign
        .singleWhere((row) => row.$1 == Entity.templates)
        .$2;
    final person = foreign
        .singleWhere((row) => row.$1 == Entity.counterparties)
        .$2;
    final debt = foreign.singleWhere((row) => row.$1 == Entity.debtRecords).$2;
    final scenario = foreign
        .singleWhere((row) => row.$1 == Entity.scenarios)
        .$2;
    final pair = foreign.singleWhere((row) => row.$1 == Entity.pairs).$2;
    final expense = foreign
        .singleWhere((row) => row.$1 == Entity.sharedExpenses)
        .$2;
    final settlement = foreign
        .singleWhere((row) => row.$1 == Entity.settlements)
        .$2;
    final data = PeopleLine(Money(1, currencies['EUR']!));
    final from = LocalDate(2026, 12, 24);

    // A command of every type with the ids of boris. Null: it has no ids.
    final fixtures = <Type, Command Function(CommandId id)?>{
      UpdateSettings: null,
      CreateAccount: null,
      ArchiveAccount: (id) =>
          ArchiveAccount(id, accountId: _accountB, balanceConfirmed: true),
      DeleteAccount: (id) => DeleteAccount(id, accountId: _accountB),
      RestoreArchived: (id) => RestoreArchived(
        id,
        kind: ArchivedKind.account,
        archivedId: _accountB,
      ),
      RecordTransaction: (id) => RecordTransaction(
        id,
        accountId: _accountB,
        amount: Money(-1, currencies['EUR']!),
        occurredAt: server.clock.now(),
        intent: EntryIntent.everyday,
      ),
      EditTransaction: (id) => EditTransaction(
        id,
        transactionId: transaction,
        amount: Money(-1, currencies['EUR']!),
      ),
      DeleteTransaction: (id) =>
          DeleteTransaction(id, transactionId: transaction),
      RecordBalance: (id) => RecordBalance(
        id,
        accountId: _accountB,
        amount: Money(1, currencies['EUR']!),
        kind: BalanceKind.available,
        at: server.clock.now(),
      ),
      // The app of boris on the same phone: see S-13b.
      RecordNotification: null,
      ImportStatement: (id) => ImportStatement(
        id,
        ImportRequest(
          accountId: _accountB,
          fileName: 'statement.csv',
          fileHash: 'a1' * 32,
          period: (from: from, to: from),
          lines: const [],
          balance: (amount: Money(1, currencies['EUR']!), date: from),
          templateId: template,
        ),
      ),
      AddPlanItem: (id) => AddPlanItem(
        id,
        data: const IncomeSchedule(day: 15, accountId: _accountB),
        effectiveFrom: from,
      ),
      RevisePlanItem: (id) => RevisePlanItem(
        id,
        itemId: item,
        data: data,
        effectiveFrom: from,
        reason: 'x',
      ),
      DeletePlanItem: (id) =>
          DeletePlanItem(id, itemId: item, effectiveFrom: from, reason: 'x'),
      UndoPlanVersion: (id) =>
          UndoPlanVersion(id, itemId: item, versionId: version),
      SetDeviation: (id) => SetDeviation(
        id,
        periodId: period,
        item: ItemRef(item),
        change: const Skip(),
      ),
      ArchiveGoal: (id) => ArchiveGoal(id, goalId: item),
      SaveTransferRule: (id) => SaveTransferRule(
        id,
        ruleId: rule,
        toAccountId: _accountB,
        amount: Money(1, currencies['EUR']!),
        target: SavingsTarget.cushion,
      ),
      DeleteTransferRule: (id) => DeleteTransferRule(id, ruleId: rule),
      MarkPayment: (id) => MarkPayment(
        id,
        itemId: item,
        occurrence: LocalDate(2026, 12, 20),
        mark: PaymentMark.paid,
      ),
      ConfirmPayout: (id) => ConfirmPayout(
        id,
        expectedDate: from,
        amount: Money(1, currencies['EUR']!),
        actualDate: from,
        transactionId: transaction,
        closingMarks: [ClosingMark(ItemRef(item), ClosingMarkKind.skipped)],
      ),
      CorrectPayout: (id) => CorrectPayout(
        id,
        payoutId: payout,
        amount: Money(1, currencies['EUR']!),
        reason: 'x',
      ),
      ReplacePayoutTransaction: (id) => ReplacePayoutTransaction(
        id,
        payoutId: payout,
        transactionId: transaction,
        reason: 'x',
      ),
      AnswerDelayedPayout: (id) =>
          AnswerDelayedPayout(id, transactionId: transaction, isPayout: true),
      Assign: (id) => Assign(
        id,
        transactionId: transaction,
        assignment: const LargeOther(),
      ),
      Unassign: (id) => Unassign(
        id,
        transactionId: transaction,
        assignment: const LargeOther(),
      ),
      CancelWithdrawal: (id) =>
          CancelWithdrawal(id, transactionId: transaction),
      MarkEveryday: (id) => MarkEveryday(id, reviewItemId: reviewItem),
      DismissUnrecognized: (id) =>
          DismissUnrecognized(id, reviewItemId: reviewItem),
      ResolveDuplicate: (id) => ResolveDuplicate(
        id,
        reviewItemId: reviewItem,
        decision: DuplicateDecision.merge,
      ),
      Unmerge: (id) => Unmerge(id, transactionId: transaction),
      ResolveHold: (id) => ResolveHold(
        id,
        transactionId: transaction,
        decision: HoldDecision.cancelled,
      ),
      SaveCounterparty: (id) =>
          SaveCounterparty(id, counterpartyId: person, name: 'Kim'),
      ArchiveCounterparty: (id) =>
          ArchiveCounterparty(id, counterpartyId: person),
      DeleteCounterparty: (id) =>
          DeleteCounterparty(id, counterpartyId: person),
      RecordDebt: (id) => RecordDebt(
        id,
        counterpartyId: person,
        kind: DebtKind.lent,
        amount: Money(1, currencies['EUR']!),
        date: from,
      ),
      EditDebtRecord: (id) => EditDebtRecord(
        id,
        recordId: debt,
        counterpartyId: person,
        kind: DebtKind.lent,
      ),
      DeleteDebtRecord: (id) => DeleteDebtRecord(id, recordId: debt),
      RecordExchange: (id) => RecordExchange(
        id,
        from: ExchangeSide(
          accountId: _accountB,
          amount: Money(1, currencies['EUR']!),
        ),
        to: ExchangeSide(
          accountId: _accountB,
          amount: Money(1, currencies['CZK']!),
        ),
        date: from,
      ),
      InvitePartner: null,
      AnswerInvitation: (id) =>
          AnswerInvitation(id, pairId: pair, accept: true),
      BreakPair: (id) => BreakPair(id, pairId: pair),
      SetDefaultShares: (id) =>
          SetDefaultShares(id, pairId: pair, shares: const EqualShares()),
      RecordSharedExpense: (id) => RecordSharedExpense(
        id,
        pairId: pair,
        amount: Money(1, currencies['EUR']!),
        date: from,
        payer: Payer.me,
        shares: const EqualShares(),
      ),
      EditSharedExpense: (id) => EditSharedExpense(id, expenseId: expense),
      DeleteSharedExpense: (id) => DeleteSharedExpense(id, expenseId: expense),
      RecordSettlement: (id) => RecordSettlement(
        id,
        pairId: pair,
        amount: Money(1, currencies['EUR']!),
        date: from,
        payer: Payer.me,
      ),
      EditSettlement: (id) => EditSettlement(id, settlementId: settlement),
      DeleteSettlement: (id) => DeleteSettlement(id, settlementId: settlement),
      SaveScenario: (id) =>
          SaveScenario(id, scenarioId: scenario, name: 'x', changes: const []),
      ToggleScenario: (id) =>
          ToggleScenario(id, scenarioId: scenario, enabled: false),
      DeleteScenario: (id) => DeleteScenario(id, scenarioId: scenario),
      ApplyScenario: (id) =>
          ApplyScenario(id, scenarioId: scenario, reason: 'x'),
      SaveTemplate: (id) => SaveTemplate(
        id,
        templateId: template,
        template: const NotificationTemplate(
          package: 'com.example.bank',
          amount: r'(?<amount>\d+)',
        ),
      ),
      DeleteTemplate: (id) => DeleteTemplate(id, templateId: template),
      SaveNotificationSource: (id) => SaveNotificationSource(
        id,
        package: 'com.example.bank',
        appLabel: 'Bank',
        accountId: _accountB,
        silenceDays: 3,
        warningHidden: false,
      ),
      // On the same phone.
      DeleteNotificationSource: (id) =>
          DeleteNotificationSource(id, package: 'com.boris.bank'),
      TerminateSession: (id) => TerminateSession(id, sessionId: session),
    };
    expect([
      for (final type in fixtures.keys) '$type',
    ], unorderedEquals(_commandTypes()));

    final before = await server.dump();

    for (final MapEntry(key: type, value: build) in fixtures.entries) {
      if (build == null) continue;

      final reply = await server.request(
        'POST',
        '/v1/commands',
        token: anna,
        body: CommandCodec.encode(build(CommandId.random(server.random))),
      );
      expect(reply, isError(422, 'notFound'), reason: '$type');
    }

    expect(await server.dump(), before);

    // Reads.
    final own = await server.rows('''
      SELECT id::text FROM users WHERE login = 'anna' UNION ALL
      SELECT s.id::text FROM sessions s JOIN users u ON u.id = s.user_id
      WHERE u.login = 'anna'
    ''');
    Future<List<Change>> changes() async =>
        SyncBatch.fromJson((await server.sync(anna)).json).changes;

    expect(
      [for (final change in await changes()) change.id],
      unorderedEquals([
        for (final row in own) row.single,
        for (final (_, id) in added) id,
      ]),
    );

    // Even an id of boris in the change log of anna does not show his row.
    final boris = await server.rows(
      "SELECT id::text FROM users WHERE login = 'boris'",
    );

    for (final (entity, id) in [
      (Entity.users, boris.single.single! as String),
      (Entity.sessions, session),
      ...foreign,
    ]) {
      await server.db.transaction(
        (tx) => ChangeLog.record(
          tx,
          [UserId(own.first.single! as String)],
          entity,
          id,
          ChangeOp.upsert,
        ),
      );
      final change = (await changes()).last;
      expect(change.id, id);
      expect(change.row, isNull, reason: entity.name);
    }
  });

  test(
    'a row comes with all its columns except the user and the rev',
    () async {
      final server = await AuthHarness.start();
      await server.createUser('anna', _password);
      final token = await server.token('anna', _password);
      final added = await _addRows(server, 'anna', account: _accountA);
      final changes = SyncBatch.fromJson((await server.sync(token)).json)
          .changes;

      for (final (entity, id) in added) {
        final change = changes.singleWhere((change) => change.id == id);
        // Their members are not named as they are stored, see the tests of the
        // pairs and of the ledgers.
        if (entity == Entity.pairs || entity == Entity.sharedHistory) continue;

        final columns = await server.rows(
          'SELECT column_name::text FROM information_schema.columns '
          "WHERE table_name = '${entity.table}' "
          "AND column_name NOT IN ('user_id', 'rev')",
        );

        expect(change.entity, entity.table);
        expect(
          change.row!.keys,
          unorderedEquals([
            for (final column in columns) column.single,
            // Of the own link, which has no row here.
            if (entity == Entity.transactions) 'is_record_author',
            if (entity == Entity.sharedExpenses || entity == Entity.settlements)
              'is_other_currency',
          ]),
          reason: entity.table,
        );
      }

      for (final (table, column, date) in [
        ('transactions', 'occurred_on', '2026-12-24'),
        ('plan_versions', 'effective_from', '2026-12-24'),
        ('payouts', 'expected_date', '2026-12-15'),
        ('payouts', 'actual_date', '2026-12-16'),
        ('periods', 'start_date', '2026-12-16'),
        ('periods', 'next_expected_date', '2027-01-15'),
        ('item_marks', 'occurrence', '2026-12-20'),
        ('deviations', 'occurrence', '2026-12-20'),
        ('savings_events', 'recovery_date', '2027-02-15'),
        ('balance_snapshots', 'date', '2026-12-23'),
        ('imports', 'period_from', '2026-12-01'),
        ('imports', 'period_to', '2026-12-31'),
        ('debt_records', 'date', '2026-12-22'),
        ('debt_records', 'expected_date', '2027-03-20'),
        ('shared_expenses', 'date', '2026-12-20'),
        ('settlements', 'date', '2026-12-19'),
      ]) {
        final change = changes.singleWhere((c) => c.entity == table);
        expect(change.row, containsPair(column, date), reason: table);
      }
    },
  );

  test('test_sync_and_export_never_contain_secret_columns', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    await _addRows(server, 'anna', account: _accountA);
    final secrets = [
      token,
      _password,
      for (final [secret] in await server.rows('''
        SELECT password_hash FROM users
        UNION SELECT encode(token_hash, 'hex') FROM sessions
        UNION SELECT encode(token_hash, 'base64') FROM sessions
      '''))
        secret! as String,
    ];
    expect(secrets, hasLength(greaterThan(5)));

    for (final path in ['/v1/sync?since=0&wait=0', '/v1/export']) {
      final reply = await server.request('GET', path, token: token);
      expect(reply.status, 200);
      final text = jsonEncode(reply.json);

      for (final secret in secrets) {
        expect(text, isNot(contains(secret)), reason: path);
      }
      for (final column in ['password', 'token', 'last_sign_in', 'user_id']) {
        expect(text, isNot(contains(column)), reason: path);
      }
    }
  });

  test('test_account_deletion_makes_sign_in_impossible_and_data_gone', () async {
    final server = await AuthHarness.start();
    final tokens = <String, List<String>>{};
    // A pair and its ledger belong to two users, see the tests of them.
    final tables = [
      for (final [table] in await server.rows('''
          SELECT tablename::text FROM pg_tables WHERE schemaname = 'public'
          AND tablename NOT IN ('users', 'login_throttle', 'schema_migrations',
            'pairs', 'shared_expenses', 'settlements', 'shared_history')
          ORDER BY tablename
        '''))
        table! as String,
    ];
    Future<String> rowsOf(String table, String id) async =>
        (await server.rows(
              "SELECT coalesce(string_agg(t::text, ' ' ORDER BY t::text), '') "
              "FROM $table t WHERE user_id = '$id'",
            )).single.single!
            as String;

    final ids = <String, String>{};
    for (final (login, account) in [
      ('anna', _accountA),
      ('boris', _accountB),
    ]) {
      await server.createUser(login, _password);
      tokens[login] = [
        for (final device in [deviceA, deviceB])
          await server.token(login, _password, deviceId: device),
      ];
      await _addRows(server, login, account: account);
      await server.command(tokens[login]!.first, 'updateSettings', {
        'language': 'en',
      });
      ids[login] =
          (await server.rows(
                "SELECT id::text FROM users WHERE login = '$login'",
              )).single.single!
              as String;
    }
    final [anna, boris] = ids.values.toList();

    // A new table goes here, into the deletion and into the export.
    for (final table in tables) {
      expect(await rowsOf(table, anna), isNotEmpty, reason: 'no row: $table');
    }
    final before = {
      for (final table in tables) table: await rowsOf(table, boris),
    };
    final exported = (await server.request(
      'GET',
      '/v1/export',
      token: tokens['anna']!.first,
    )).json!;
    expect(
      {
        for (final MapEntry(:key, :value) in exported.entries)
          if (value case [_, ...])
            key.replaceAllMapped(
              RegExp('[A-Z]'),
              (letter) => '_${letter[0]!.toLowerCase()}',
            ),
      },
      {
        'settings',
        'pairs',
        'shared_expenses',
        'settlements',
        'shared_history',
        ...tables.toSet().difference({
          // Of the devices and the sign-ins.
          'sessions',
          'auth_events',
          // How the server works.
          'applied_commands',
          'change_log',
          'covered_expenses',
          'dismissed_pairs',
          'shared_links',
          'unseen_records',
        }),
      },
    );
    for (final text in [boris, _accountB, 'boris']) {
      expect(jsonEncode(exported), isNot(contains(text)));
    }

    server.clock.advance(const Duration(hours: 1));
    final reply = await server.deleteMe(tokens['anna']!.first, _password);

    expect(reply.status, 204);
    final dump = await server.dump();
    for (final text in [anna, _accountA, 'anna']) {
      expect(dump, isNot(contains(text)));
    }
    expect({
      for (final table in tables) table: await rowsOf(table, boris),
    }, before);
    expect(
      await server.login('anna', _password),
      isError(401, 'wrongCredentials'),
    );
    for (final token in tokens['anna']!) {
      expect(await server.sync(token), isError(401, 'sessionTerminated'));
    }
    for (final token in tokens['boris']!) {
      expect((await server.sync(token)).status, 200);
    }

    // Only the token of each session and why it has ended.
    final left = await server.rows('''
        SELECT device_id, device_name, created_at, last_seen_at, ended_at,
          end_reason, rev, count(*)::int
        FROM sessions WHERE user_id IS NULL GROUP BY 1, 2, 3, 4, 5, 6, 7
      ''');
    final now = server.clock.now();
    expect(left, [
      [null, null, now, now, now, 'user_deleted', 0, 3],
    ]);

    // Somebody else can have the login now.
    await server.createUser('anna', _password);
    final fresh = await server.token('anna', _password);
    final again = await server.request('GET', '/v1/export', token: fresh);
    expect(again.json!['accounts'], isEmpty);
    expect(
      await server.sync(tokens['anna']!.first),
      isError(401, 'sessionTerminated'),
    );
  });

  test('a row cannot refer to a row of another user', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    await server.createUser('boris', _password);
    await _addRows(server, 'boris', account: _accountB);
    await _addRows(server, 'anna', account: _accountA);

    // Every reference between two tables of user data. Those to a pair, which is
    // of two users, are made by `requireMember`.
    final references = await server.rows('''
      SELECT c.conrelid::regclass::text, a.attname, c.confrelid::regclass::text
      FROM pg_constraint c
      JOIN pg_attribute a ON a.attrelid = c.conrelid
        AND a.attnum = ANY(c.conkey) AND a.attname <> 'user_id'
      WHERE c.contype = 'f' AND c.confrelid NOT IN ('users'::regclass, 'pairs'::regclass)
      ORDER BY 1, 2
    ''');
    expect(references, hasLength(43));

    for (final [table, column, target] in references) {
      Future<Object?> pointTo(String login) => server.rows('''
        UPDATE $table SET $column = (
          SELECT t.id FROM $target t JOIN users u ON u.id = t.user_id
          WHERE u.login = '$login' LIMIT 1
        ) WHERE user_id = (SELECT id FROM users WHERE login = 'anna')
      ''');

      await pointTo('anna');
      await expectLater(
        pointTo('boris'),
        throwsA(isA<DbException>().having((e) => e.code, 'code', '23503')),
        reason: '$table.$column',
      );
    }
  });

  test('S-2l: own rows do not refer to those of another user', () async {
    final server = await AuthHarness.start();

    /// The accounts, a goal, a transaction and a rule of a new user.
    Future<
      ({
        String token,
        String card,
        String savings,
        String goal,
        String transaction,
        String rule,
        String template,
      })
    >
    start(String login, String device) async {
      await server.createUser(login, _password);
      final token = await server.token(login, _password, deviceId: device);
      const one = {'minor': 100, 'currency': 'EUR'};
      Future<Map<String, Object?>> send(
        String type,
        Map<String, Object?> payload,
      ) async {
        final reply = await server.command(token, type, payload);
        expect(reply.status, 200, reason: '${reply.json}');

        return switch (reply.json!['result']) {
          final Map<String, Object?> result => result,
          _ => const {},
        };
      }

      Future<String> account(String type) async =>
          (await send('createAccount', {
                'name': type,
                'type': type,
                'currencyRole': 'primary',
                'balance': one,
              }))['accountId']!
              as String;

      await send('updateSettings', {
        'primaryCurrency': 'EUR',
        'timeZone': 'Europe/Berlin',
      });
      final card = await account('everyday');
      final savings = await account('savings');
      final data = {
        'type': 'goal',
        'name': 'Trip',
        'accountId': savings,
        'target': one,
        'kind': 'asap',
        'contribution': one,
      };
      final item = await send('addPlanItem', {
        'kind': 'goal',
        'data': data,
        'effectiveFrom': '2026-12-24',
      });
      final goal = item['itemId']! as String;
      await send('recordTransaction', {
        'accountId': card,
        'amount': {'minor': -100, 'currency': 'EUR'},
        'occurredAt': server.clock.now().toIso8601String(),
        'intent': 'everyday',
      });
      final rule = await send('saveTransferRule', {
        'toAccountId': savings,
        'amount': one,
        'target': {'type': 'goal', 'itemId': goal},
      });
      final template = await send('saveTemplate', {
        'template': const NotificationTemplate(
          package: 'com.example.bank',
          amount: r'(?<amount>\d+)',
        ).toJson(),
      });

      return (
        token: token,
        card: card,
        savings: savings,
        goal: goal,
        transaction:
            (await server.rows('''
              SELECT t.id::text FROM transactions t
              JOIN users u ON u.id = t.user_id WHERE u.login = '$login'
            ''')).single.single!
                as String,
        rule: rule['ruleId']! as String,
        template: template['templateId']! as String,
      );
    }

    final anna = await start('anna', deviceA);
    final boris = await start('boris', deviceB);
    Map<String, Object?> pot(String id) => {'type': 'goal', 'itemId': id};
    Map<String, Object?> rule(Map<String, Object?> wrong) => {
      'toAccountId': anna.savings,
      'amount': {'minor': 200, 'currency': 'EUR'},
      'target': pot(anna.goal),
      ...wrong,
    };
    Map<String, Object?> assign(
      Map<String, Object?> assignment, [
      String? other,
    ]) => {
      'transactionId': anna.transaction,
      'assignment': assignment,
      'otherAccountId': ?other,
    };
    Map<String, Object?> source(String account, String template) => {
      'package': 'com.example.bank',
      'appLabel': 'Bank',
      'templateId': template,
      'accountId': account,
      'silenceDays': 3,
      'warningHidden': false,
    };
    await server.sync(anna.token);
    final before = await server.dump();

    for (final (type, payload) in [
      ('assign', assign({'type': 'ownTransfer'}, boris.card)),
      ('assign', assign({'type': 'fromGoal', 'goalId': boris.goal})),
      (
        'assign',
        assign({
          'type': 'toSavings',
          'splits': [
            {
              'target': pot(boris.goal),
              'amount': {'minor': 100, 'currency': 'EUR'},
            },
          ],
        }),
      ),
      ('saveTransferRule', rule({'ruleId': boris.rule})),
      ('saveTransferRule', rule({'toAccountId': boris.savings})),
      ('saveTransferRule', rule({'fromAccountId': boris.card})),
      ('saveTransferRule', rule({'target': pot(boris.goal)})),
      ('saveNotificationSource', source(boris.card, anna.template)),
      ('saveNotificationSource', source(anna.card, boris.template)),
      (
        'recordTransaction',
        {
          'accountId': anna.card,
          'amount': {'minor': -100, 'currency': 'EUR'},
          'occurredAt': server.clock.now().toIso8601String(),
          'intent': 'everyday',
          'assignment': {'type': 'ownTransfer'},
          'otherAccountId': boris.card,
        },
      ),
    ]) {
      expect(
        await server.command(anna.token, type, payload),
        isError(422, 'notFound'),
        reason: '$type $payload',
      );
    }

    for (final type in ['editTransaction', 'deleteTransaction']) {
      expect(
        await server.command(anna.token, type, {
          'transactionId': anna.transaction,
          'otherSideId': boris.transaction,
        }),
        isError(422, 'invalidPayload', {'field': 'payload.otherSideId'}),
        reason: type,
      );
    }
    expect(await server.dump(), before);

    // The payout of anna with the inflow of boris.
    await server.command(anna.token, 'addPlanItem', {
      'kind': 'incomeSchedule',
      'data': {'type': 'incomeSchedule', 'day': 24, 'accountId': anna.card},
      'effectiveFrom': '2026-12-24',
    });
    await server.command(anna.token, 'updateSettings', {'setupStep': 'done'});
    expect(
      await server.command(anna.token, 'confirmPayout', {
        'expectedDate': '2026-12-24',
        'amount': {'minor': 100, 'currency': 'EUR'},
        'actualDate': '2026-12-24',
        'transactionId': boris.transaction,
        'closingMarks': <Object?>[],
      }),
      isError(422, 'notFound'),
    );
    expect(await server.rows('SELECT 1 FROM payouts'), isEmpty);

    // The period of anna with the goal of boris.
    final [[period]] = await server.rows(
      'SELECT p.id::text FROM periods p JOIN users u ON u.id = p.user_id '
      "WHERE u.login = 'anna'",
    );
    for (final (type, payload) in [
      (
        'setDeviation',
        {
          'periodId': period,
          'item': {'itemId': boris.goal},
          'change': {'type': 'skip'},
        },
      ),
      (
        'confirmPayout',
        {
          'expectedDate': '2026-12-24',
          'amount': {'minor': 100, 'currency': 'EUR'},
          'actualDate': '2026-12-24',
          'closingMarks': <Object?>[],
          'surplusTo': {
            'target': {'type': 'goal', 'itemId': boris.goal},
            'amount': {'minor': 1, 'currency': 'EUR'},
          },
        },
      ),
    ]) {
      expect(
        await server.command(anna.token, type, payload),
        isError(422, 'notFound'),
        reason: type,
      );
    }
    expect(await server.rows('SELECT 1 FROM deviations'), isEmpty);
    expect(await server.rows('SELECT 1 FROM payouts'), isEmpty);

    // The payout of anna that has not come, with the inflow of boris.
    final missed = await server.command(anna.token, 'confirmPayout', {
      'expectedDate': '2026-12-24',
      'amount': {'minor': 0, 'currency': 'EUR'},
      'actualDate': '2026-12-24',
      'noPayout': true,
      'closingMarks': <Object?>[],
    });
    final result = missed.json!['result']! as Map<String, Object?>;
    for (final (type, payload) in [
      (
        'replacePayoutTransaction',
        {
          'payoutId': result['payoutId'],
          'transactionId': boris.transaction,
          'reason': 'x',
        },
      ),
      (
        'answerDelayedPayout',
        {'transactionId': boris.transaction, 'isPayout': true},
      ),
    ]) {
      expect(
        await server.command(anna.token, type, payload),
        isError(422, 'notFound'),
        reason: type,
      );
    }

    // The same with its own ids is no error.
    for (final (type, payload) in [
      (
        'saveTransferRule',
        rule({'ruleId': anna.rule, 'fromAccountId': anna.card}),
      ),
      ('saveNotificationSource', source(anna.card, anna.template)),
    ]) {
      final reply = await server.command(anna.token, type, payload);
      expect(reply.status, 200, reason: '${reply.json}');
    }
  });

  test('S-16g: what is too long or too large writes nothing', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final token = await server.token('anna', _password);
    const tooMuch = {'minor': 1000000000000001, 'currency': 'EUR'};
    Map<String, Object?> assign(Map<String, Object?> assignment) => {
      'transactionId': _accountA,
      'assignment': assignment,
    };
    Map<String, Object?> split(Object? amount) => {
      'target': {'type': 'goal', 'itemId': server.random.uuid()},
      'amount': amount,
    };
    Map<String, Object?> splits(int count, Object? amount) => assign({
      'type': 'toSavings',
      'splits': [for (var i = 0; i < count; i++) split(amount)],
    });
    const one = {'minor': 1, 'currency': 'EUR'};
    final before = await server.dump();

    for (final (type, payload, field) in [
      ('assign', splits(21, one), 'assignment.splits'),
      ('assign', splits(0, one), 'assignment.splits'),
      ('assign', splits(1, tooMuch), 'assignment.splits[0].amount.minor'),
      (
        'assign',
        assign({'type': 'fromCushion', 'reason': 'x' * 1001}),
        'assignment.reason',
      ),
      (
        'recordTransaction',
        {
          'accountId': _accountA,
          'amount': one,
          'occurredAt': '2026-12-24T00:00:00Z',
          'intent': 'everyday',
          'assignment': {'type': 'fromCushion', 'reason': 'x' * 1001},
        },
        'assignment.reason',
      ),
      for (final (amount, field) in [
        (tooMuch, 'amount.minor'),
        ({'minor': -1, 'currency': 'EUR'}, 'amount'),
      ])
        (
          'saveTransferRule',
          {
            'toAccountId': _accountA,
            'amount': amount,
            'target': {'type': 'cushion'},
          },
          field,
        ),
    ]) {
      expect(
        await server.command(token, type, payload),
        isError(422, 'invalidPayload', {'field': 'payload.$field'}),
        reason: '$type $field',
      );
    }

    expect(await server.dump(), before);
    // 20 parts are not too many: there is only no such transaction.
    expect(
      await server.command(token, 'assign', splits(20, one)),
      isError(422, 'notFound'),
    );
  });

  test('a session that ends during the wait gets no data', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final keeper = await server.token('anna', _password);
    // Like vektor-admin, does not wake the requests of the server.
    final admin = testAuthService(server.db, server.clock, server.random);

    for (final (name, end, wakes)
        in <(String, Future<void> Function(String token), bool)>[
          ('logout', server.logout, true),
          (
            'terminated',
            (_) async => server.command(keeper, 'terminateSession', {
              'sessionId': await server.sessionId('anna', deviceB),
            }),
            true,
          ),
          (
            'password changed',
            (_) => server.changePassword(keeper, _password, _password),
            true,
          ),
          ('reset by vektor-admin', (_) => admin.resetPassword('anna'), false),
        ]) {
      final token = await server.token('anna', _password, deviceId: deviceB);
      final since = (await server.sync(token)).json!['rev']! as int;
      final timers = HeldTimers(_maxWait);
      final reply = timers.run(
        () => server.sync(token, since: since, wait: 25),
      );
      await timers.waitFor(1);

      await end(token);
      if (!wakes) timers.fire();

      expect(
        await reply.timeout(_answerTimeout),
        isError(401, 'sessionTerminated'),
        reason: name,
      );
    }
  });

  test('a session has one long-poll, a new one ends the old', () async {
    final server = await AuthHarness.start();
    await server.createUser('anna', _password);
    final first = await server.token('anna', _password);
    final second = await server.token('anna', _password);
    final since = (await server.sync(first)).json!['rev']! as int;
    final timers = HeldTimers(_maxWait);
    Future<Reply> poll(String token) =>
        timers.run(() => server.sync(token, since: since, wait: 25));

    final other = poll(second);
    await timers.waitFor(1);
    final old = poll(first);
    await timers.waitFor(2);
    final replaced = poll(first);

    final empty = {'rev': since, 'changes': isEmpty, 'hasMore': false};
    expect((await old.timeout(_answerTimeout)).json, empty);

    // The end of the old one has not made the server forget the new one.
    final current = poll(first);
    expect((await replaced.timeout(_answerTimeout)).json, empty);
    await timers.waitFor(2);
    expect(timers.active, 2);

    await server.command(first, 'updateSettings', {'language': 'ru'});
    for (final reply in [other, current]) {
      final batch = SyncBatch.fromJson(
        (await reply.timeout(_answerTimeout)).json,
      );
      expect(batch.changes, hasLength(1));
    }
    expect(server.revs.hasListeners, isFalse);
  });
}
