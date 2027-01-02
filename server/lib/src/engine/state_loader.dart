import 'package:vektor_core/vektor_core.dart';

import '../store/scenario_store.dart';
import '../store/scoped_db.dart';
import '../store/settings_store.dart';
import '../store/shared_store.dart';
import '../store/state_store.dart';
import 'time_zone.dart';
import 'user_state.dart';

abstract final class StateLoader {
  /// The accounts of [role]: the engine computes in one currency. Null until the
  /// user has set this currency and the time zone: before that nothing can be
  /// computed. The transactions [without] are as if not recorded yet.
  static Future<UserState?> load(
    ScopedDb db, {
    CurrencyRole role = CurrencyRole.primary,
    Set<String> without = const {},
  }) async {
    final user = await loadFeedUser(db);
    final settings = await loadSettings(db);
    if (user.timeZone == null || _currencyOf(settings, role) == null) {
      return null;
    }

    return _state(
      await loadStateRows(db),
      user,
      settings,
      role,
      without: without,
    );
  }

  static Currency? _currencyOf(Settings settings, CurrencyRole role) =>
      currencies[switch (role) {
        CurrencyRole.primary => settings.primaryCurrency,
        CurrencyRole.second => settings.secondCurrency,
      }];

  static UserState _state(
    StateRows rows,
    FeedUser user,
    Settings settings,
    CurrencyRole role, {
    Set<String> without = const {},
  }) {
    final currency = _currencyOf(settings, role)!;
    // Nobody sees them while their module is off (UC-24), so nothing about them
    // waits for the user then.
    final hidden = {
      if (role == CurrencyRole.primary && !settings.hasSecondCurrency)
        for (final row in rows.accounts)
          if (row['currency_role'] == CurrencyRole.second.name) row['id'],
    };
    final hiddenTransactions = {
      for (final row in rows.transactions)
        if (hidden.contains(row['account_id'])) row['id'],
    };
    final accounts = [
      for (final row in rows.accounts)
        if (row['currency_role'] == role.name) _account(row),
    ];
    final accountIds = {for (final account in accounts) account.id};
    bool isLoaded(Row row) => accountIds.contains(row['account_id']);

    final unseen = <Object?, Map<String, String?>>{};

    for (final row in rows.unseenRecords) {
      (unseen[row['snapshot_id']] ??= {})[row['transaction_id']! as String] =
          row['instead_id'] as String?;
    }

    final hasLedgers = settings.modules.contains(Module.sharedExpenses);
    final versions = <Object?, List<PlanVersion>>{};

    for (final row in rows.planVersions) {
      (versions[row['item_id']] ??= []).add(_version(row));
    }

    return UserState(
      rev: user.rev,
      currency: currency,
      timeZone: TimeZone(user.timeZone!),
      accounts: accounts,
      second:
          role == CurrencyRole.primary &&
              settings.hasSecondCurrency &&
              _currencyOf(settings, CurrencyRole.second) != null
          ? _state(rows, user, settings, CurrencyRole.second)
          : null,
      snapshots: [
        for (final row in rows.snapshots.where(isLoaded))
          _snapshot(row, currency, unseen[row['id']]),
      ],
      transactions: [
        for (final row in rows.transactions.where(isLoaded))
          if (!without.contains(row['id'])) _transaction(row, currency),
      ],
      transfers: [
        for (final row in rows.transfers)
          Transfer(
            id: row['id']! as String,
            assignment: _assignment(row),
            debitId: row['debit_tx'] as String?,
            creditId: row['credit_tx'] as String?,
            otherAccountId: row['other_account'] as String?,
            isByRule: row['by_rule']! as bool,
            ruleAppliedAt: row['rule_applied_at'] as DateTime?,
          ),
      ],
      reviewItems: [
        for (final row in rows.reviewItems)
          if (!hiddenTransactions.contains(row['transaction_id']))
            ReviewItem(
              id: row['id']! as String,
              kind: ReviewItemKind.values.byName(row['kind']! as String),
              transactionId: row['transaction_id'] as String?,
              otherTransactionId: row['other_transaction_id'] as String?,
            ),
      ],
      sources: [
        for (final row in rows.sources)
          NotificationSource(
            deviceId: row['device_id']! as String,
            package: row['package']! as String,
            appLabel: row['app_label']! as String,
            heardAt: row['heard_at']! as DateTime,
            silenceDays: row['silence_days']! as int,
            isWarningHidden: row['warning_hidden']! as bool,
          ),
      ],
      planItems: [
        for (final row in rows.planItems)
          PlanItem(
            id: row['id']! as String,
            isArchived: row['status'] == 'archived',
            versions: versions[row['id']] ?? const [],
          ),
      ],
      periods: [
        for (final row in rows.periods)
          PeriodRef(
            id: row['id']! as String,
            kind: PeriodKind.values.byName(row['kind']! as String),
            start: _date(row['start_date'])!,
            end: _date(row['end_date']),
            payoutId: row['payout_id'] as String?,
            nextExpectedDate: _date(row['next_expected_date']),
            contributions: _contributions(row['allocation']),
          ),
      ],
      payouts: [
        for (final row in rows.payouts)
          ConfirmedPayout(
            id: row['id']! as String,
            dates: (
              expected: _date(row['expected_date'])!,
              actual: _date(row['actual_date']),
            ),
            amount: Money(row['amount']! as int, currency),
            transactionId: row['transaction_id'] as String?,
          ),
      ],
      itemMarks: [
        for (final row in rows.itemMarks)
          ItemMark(
            item: _itemRef(row),
            kind: _markKinds[row['mark']]!,
            transactionId: row['transaction_id'] as String?,
            periodId: row['period_id'] as String?,
            carriedTo: row['carried_to'] as String?,
            isAfterPayout: row['is_after_payout']! as bool,
          ),
      ],
      deviations: [
        for (final row in rows.deviations)
          Deviation(
            id: row['id']! as String,
            periodId: row['period_id']! as String,
            item: _itemRef(row),
            change: DeviationChange.fromJson(row['change']),
            after: {...?(row['after_transactions'] as List<Object?>?)?.cast()},
          ),
      ],
      dismissedPairs: [
        for (final row in rows.dismissedPairs)
          (row['tx_a']! as String, row['tx_b']! as String),
      ],
      // The reserve is in the primary currency.
      reserveEntries: [
        if (role == CurrencyRole.primary)
          for (final row in rows.reserveEntries)
            Money(row['amount']! as int, currency),
      ],
      // So are the goals and the cushion.
      savingsEvents: [
        if (role == CurrencyRole.primary)
          for (final row in rows.savingsEvents)
            SavingsEvent(
              kind: _savingsEventKinds[row['kind']]!,
              target: SavingsTarget.fromJson(row['target']),
              amount: Money(row['amount']! as int, currency),
              at: row['at']! as DateTime,
              transactionId: row['transaction_id'] as String?,
            ),
      ],
      // And the debts, while their module is on (UC-24).
      debts: [
        if (role == CurrencyRole.primary && settings.hasDebts)
          for (final row in rows.debts)
            DebtRecord(
              id: row['id']! as String,
              counterpartyId: row['counterparty_id']! as String,
              isActive: row['is_active']! as bool,
              kind: DebtKind.values.byName(row['kind']! as String),
              amount: Money(row['amount']! as int, currency),
              date: _date(row['date'])!,
              expectedDate: _date(row['expected_date']),
              transactionId: row['transaction_id'] as String?,
            ),
      ],
      // The ledgers too, each in its own currency. While their module is off
      // nobody sees them, but what the user has said of an own transaction
      // stays. One in the second currency is hidden with that.
      shared: [
        if (role == CurrencyRole.primary)
          for (final row in rows.shared)
            if ((hasLedgers || row['transaction_id'] != null) &&
                (settings.hasSecondCurrency ||
                    row['currency'] != settings.secondCurrency))
              _shared(row),
      ],
      hasLedgers: hasLedgers,
      // They are a part of the feed, while their module is on.
      scenarios: [
        if (role == CurrencyRole.primary &&
            settings.modules.contains(Module.scenarios))
          for (final row in rows.scenarios)
            Scenario(
              id: row['id']! as String,
              name: row['name']! as String,
              changes: readScenarioChanges(row['changes']),
            ),
      ],
      purposesBefore: {
        for (final row in rows.changesInArchive)
          if (row['is_renamed']! as bool)
            row['id']! as String: switch (row['was']) {
              null => null,
              final was => switch (Assignment.fromJson(was)) {
                // What it did with the pot is undone already, but it was not
                // everyday spending.
                ToSavings() ||
                FromGoal() ||
                FromCushion() => const OwnTransfer(),
                final purpose => purpose,
              },
            },
      },
      decidedSince: {
        for (final row in rows.changesInArchive)
          if (row['is_decided']! as bool) row['id']! as String,
      },
    );
  }

  static const _markKinds = {
    'paid': MarkKind.paid,
    'skipped': MarkKind.skipped,
    'outside': MarkKind.outside,
    'carried': MarkKind.carried,
    'not_marked': MarkKind.notMarked,
  };

  static const _savingsEventKinds = {
    'opening': SavingsEventKind.opening,
    'spent': SavingsEventKind.spent,
    'withdrawal': SavingsEventKind.withdrawal,
    'cancel': SavingsEventKind.cancel,
    'move': SavingsEventKind.move,
    'deadline_passed': SavingsEventKind.deadlinePassed,
  };

  static Account _account(Row row) => Account(
    id: row['id']! as String,
    type: AccountType.values.byName(row['type']! as String),
    isActive: row['status'] == 'active',
  );

  static BalanceSnapshot _snapshot(
    Row row,
    Currency currency,
    Map<String, String?>? unseen,
  ) => BalanceSnapshot(
    id: row['id']! as String,
    accountId: row['account_id']! as String,
    amount: Money(row['amount']! as int, currency),
    isPosted: row['kind'] == 'posted',
    source: BalanceSource.values.byName(row['source']! as String),
    moment: SnapshotMoment(
      row['moment']! as DateTime,
      row['moment_rank']! as int,
      date: _date(row['date']),
    ),
    recordedAt: row['recorded_at']! as DateTime,
    transactionId: row['transaction_id'] as String?,
    rev: row['rev']! as int,
    unseen: unseen ?? {},
  );

  static Transaction _transaction(Row row, Currency currency) => Transaction(
    id: row['id']! as String,
    accountId: row['account_id']! as String,
    amount: Money(row['amount']! as int, currency),
    source: BalanceSource.values.byName(row['source']! as String),
    occurredAt: row['occurred_at'] as DateTime?,
    occurredOn: _date(row['occurred_on'])!,
    status: TransactionStatus.values.byName(row['status']! as String),
    assignment: _assignment(row),
    transferId: row['transfer_id'] as String?,
    mergedInto: row['merged_into'] as String?,
    isDeleted: row['is_deleted']! as bool,
    discrepancyOf: row['discrepancy_of_snapshot'] as String?,
    notificationKey: row['notification_key'] as String?,
    statementKey: row['statement_key'] as String?,
    externalId: row['external_id'] as String?,
    importId: row['import_id'] as String?,
    importRev: row['import_rev'] as int?,
    deviceId: row['device_id'] as String?,
    ownAmount: switch (row['own_amount']) {
      final int minor => Money(minor, currency),
      _ => null,
    },
    ownStatus: switch (row['own_status']) {
      final String status => TransactionStatus.values.byName(status),
      _ => null,
    },
    recordedRev: row['recorded_rev']! as int,
    difference: Money(row['difference']! as int, currency),
  );

  static SharedRecord _shared(Row row) {
    final entry = sharedEntryOf(row);
    final SharedEntry(:id, :pairId, :amount, :payer, :date, :shares) = entry;
    // Of a settlement the whole of it changes the balance.
    final owed = shares == null
        ? amount
        : Shares.split(amount, shares, payer).other;

    return SharedRecord(
      id: id,
      pairId: pairId,
      claim: payer == Payer.me ? owed : Money(-owed.minor, owed.currency),
      date: date,
      transactionId: row['transaction_id'] as String?,
      isOtherCurrency: row['is_other_currency']! as bool,
    );
  }

  static PlanVersion _version(Row row) => PlanVersion(
    id: row['id']! as String,
    kind: PlanVersionKind.values.byName(row['kind']! as String),
    effectiveFrom: _date(row['effective_from'])!,
    isFixed: row['is_fixed']! as bool,
    data: switch (row['data']) {
      null => null,
      final data => PlanItemData.fromJson(data),
    },
  );

  /// Those of an allocation, which has them negative.
  static Map<String, Money> _contributions(Object? allocation) => {
    if (allocation case final List<Object?> groups)
      for (final group in groups.map(PayoutDeduction.fromJson))
        if (group.kind == PayoutDeductionKind.contributions)
          for (final CanSpendItem(:id, :amount, :planned) in group.items)
            id: planned ?? Money(0, amount.currency) - amount,
  };

  static ItemRef _itemRef(Row row) =>
      ItemRef(row['item_id']! as String, _date(row['occurrence']));

  static Assignment? _assignment(Row row) => switch (row['assignment']) {
    null => null,
    final assignment => Assignment.fromJson(assignment),
  };

  /// A date comes from the database as its midnight in UTC.
  static LocalDate? _date(Object? value) => switch (value) {
    final DateTime date => LocalDate(date.year, date.month, date.day),
    _ => null,
  };
}
