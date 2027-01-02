import 'dart:collection';

import 'package:vektor_core/vektor_core.dart';

import '../limits.dart';
import 'period_calendar.dart';
import 'purchase.dart';
import 'time_zone.dart';

/// What decides whether a free side of a transfer fits another one, besides the
/// account, the amount and the day.
typedef FreeSideKind = ({
  bool isEveryday,
  bool isInTransfer,
  bool isFromOutside,
  String? otherAccountId,
});

typedef _FreeSides =
    Map<
      (String, int, int),
      Map<FreeSideKind, SplayTreeMap<String, Transaction>>
    >;

/// All data of one user that the engine computes from. Nothing here is computed
/// from the current time. It does not change, except for [add].
class UserState {
  UserState({
    required this.rev,
    required this.currency,
    required this.timeZone,
    this.accounts = const [],
    this.second,
    this.snapshots = const [],
    this.transactions = const [],
    this.transfers = const [],
    this.reviewItems = const [],
    this.sources = const [],
    this.planItems = const [],
    this.periods = const [],
    this.payouts = const [],
    this.itemMarks = const [],
    this.deviations = const [],
    this.dismissedPairs = const [],
    this.reserveEntries = const [],
    this.savingsEvents = const [],
    this.debts = const [],
    this.shared = const [],
    this.hasLedgers = true,
    this.scenarios = const [],
    this.purposesBefore = const {},
    this.decidedSince = const {},
  });

  final int rev;

  /// The one of [accounts]: the primary one for the feed.
  final Currency currency;
  final TimeZone timeZone;

  /// Those in [currency], with their snapshots and transactions: the second
  /// currency is not in the feed (UC-21).
  final List<Account> accounts;

  /// The accounts of the second currency on their own, only for their balances.
  /// Null while its module is off.
  final UserState? second;

  /// In the order in which they were recorded.
  final List<BalanceSnapshot> snapshots;
  final List<Transaction> transactions;
  final List<Transfer> transfers;

  /// Those that wait for the user.
  final List<ReviewItem> reviewItems;
  final List<NotificationSource> sources;
  final List<PlanItem> planItems;
  final List<PeriodRef> periods;
  final List<ConfirmedPayout> payouts;
  final List<ItemMark> itemMarks;
  final List<Deviation> deviations;

  /// The transactions that the user called different, by their ids.
  final List<(String, String)> dismissedPairs;

  /// What went to the contingency reserve and out of it, up to the open period.
  final List<Money> reserveEntries;

  /// What changed the goals and the cushion besides the transfers to them.
  final List<SavingsEvent> savingsEvents;

  /// With the people outside the app, also with the archived ones.
  final List<DebtRecord> debts;

  /// What counts in the ledgers with the joint payers, each in the currency of
  /// its ledger, which need not be [currency].
  final List<SharedRecord> shared;

  /// Else only the own transactions among [shared] are known, and nobody sees
  /// the ledgers.
  final bool hasLedgers;

  /// The what-if scenarios that are on. Empty while their module is off.
  final List<Scenario> scenarios;

  /// What transactions of an archived account were for when it was archived, by
  /// their ids: of those where the user has said something else since.
  final Map<String, Assignment?> purposesBefore;

  /// The records of an archived account that waited as possible duplicates when
  /// it was archived, and do not any more.
  final Set<String> decidedSince;

  /// What the numbers of the user are computed from. An archived account changes
  /// nothing until it is back (UC-25.1): what was for something then still is,
  /// what the user has said since does not count, nor do its holds, also when
  /// the bank has posted or cancelled them.
  late final UserState counted = _findCounted();

  /// The holds of the archived accounts, with what is merged into them, and what
  /// was only a possible duplicate then.
  late final Set<String> ignoredInArchive = _findIgnored();

  /// An archived account is in no calculation.
  late final List<Account> activeAccounts = [
    for (final account in accounts)
      if (account.isActive) account,
  ];

  /// The accounts of "can spend" and of everyday spending.
  late final List<Account> everydayAccounts = [
    for (final account in activeAccounts)
      if (account.type == AccountType.everyday) account,
  ];

  /// The transactions that change a balance, by account and id.
  late final Map<String, Map<String, Transaction>> _countedTransactions =
      _count();

  /// Their ids by account and by the day of any of their records.
  late final Map<(String, int), Set<String>> _byDay = _sortByDay();

  late final Map<String, List<Transaction>> _unknown = {
    for (final MapEntry(:key, :value) in _countedTransactions.entries)
      key: [
        for (final transaction in value.values)
          if (transaction.discrepancyOf != null) transaction,
        for (final transaction in transactions)
          if (transaction.discrepancyOf != null &&
              transaction.isDeleted &&
              transaction.mergedInto == null &&
              transaction.accountId == key)
            transaction,
      ],
  };

  /// By the id of the transaction that counts, when it has other records.
  late final Map<String, Purchase> _purchases = _merge();

  /// The transfers to the goals and the cushion.
  late final List<Deposit> deposits = _deposits();

  late final Map<String, Transfer> _transfers = {
    for (final transfer in transfers) transfer.id: transfer,
  };

  /// The ids of the transactions by their transfer, also of deleted ones.
  late final Map<String?, Set<String>> _sides = _sortSides();

  late final Map<String, Transaction> byId = {
    for (final transaction in transactions) transaction.id: transaction,
  };

  /// Where they are in [transactions].
  late final Map<String, int> _places = {
    for (final (i, transaction) in transactions.indexed) transaction.id: i,
  };

  late final Map<String, SharedRecord> _shared = {
    for (final record in shared) record.id: record,
  };

  late final Map<String, SnapshotMoment> _moments = {
    for (final snapshot in snapshots) snapshot.id: snapshot.moment,
  };

  late final Map<String, List<BalanceSnapshot>> _snapshots = _sortSnapshots();

  /// By moment, of equal ones the one recorded first goes first.
  List<BalanceSnapshot> snapshotsOf(String accountId, {DateTime? from}) {
    final all = _snapshots[accountId] ?? const [];
    if (from == null) return all;

    var (first, end) = (0, all.length);

    while (first < end) {
      final middle = (first + end) ~/ 2;

      if (all[middle].moment.at.isBefore(from)) {
        first = middle + 1;
      } else {
        end = middle;
      }
    }

    return all.sublist(first);
  }

  /// The ids of those that were not the freshest one of their account when they
  /// were recorded.
  late final Set<String> notCompared = _findNotCompared();

  /// Those of [timeZone], remembered: each balance is compared with many
  /// transactions.
  LocalDate dateOf(DateTime moment) =>
      _dates[moment] ??= timeZone.dateOf(moment);

  /// The start of the next day.
  DateTime endOf(LocalDate day) =>
      _ends[day] ??= timeZone.startOf(dayAfter(day));

  late final Map<DateTime, LocalDate> _dates = {};
  late final Map<LocalDate, DateTime> _ends = {};

  SnapshotMoment momentOf(String snapshotId) => _moments[snapshotId]!;

  PeriodRef? get openPeriod =>
      periods.where((period) => period.end == null).firstOrNull;

  Iterable<Transaction> transactionsOf(String? accountId) =>
      _countedTransactions[accountId]?.values ?? const [];

  /// Those of them that have a record near [date], see [matchingDays].
  Iterable<Transaction> transactionsNear(String accountId, LocalDate date) {
    final counted = _countedTransactions[accountId];
    final day = _epoch.daysUntil(date);

    return {
      for (var i = day - matchingDays; i <= day + matchingDays; i++)
        ...?_byDay[(accountId, i)],
    }.map((id) => counted![id]!);
  }

  /// The ids of the unknown ones of a balance that wait for the user.
  late final Set<String?> waitingUnknown = {
    for (final item in reviewItems)
      if (item.kind == ReviewItemKind.discrepancy) item.transactionId,
  };

  /// Those of them that stand for the difference of a balance. Also the deleted
  /// ones: they still are a part of the difference, as everyday spending.
  List<Transaction> unknownOf(String accountId) =>
      _unknown[accountId] ?? const [];

  /// [transaction] was recorded, and nothing else has changed but that it waits
  /// as a possible duplicate of [firstId], when there is one. Everything else is
  /// for a new state. A line of a statement is not among [transactionsNear]: the
  /// next lines of it are never the same as this one.
  void add(Transaction transaction, {String? firstId}) {
    final Transaction(:id, :accountId, :occurredOn) = transaction;
    // Before the lists change.
    final counted = _countedTransactions[accountId] ??= {};
    final all = byId;
    final places = _places;
    final days = _byDay[(accountId, _epoch.daysUntil(occurredOn))] ??= {};
    final waiting = _undecided;
    final purchases = _purchases;
    places[id] = transactions.length;
    transactions.add(transaction);
    all[id] = transaction;

    if (firstId == null) {
      counted[id] = transaction;
    } else {
      final first = counted[firstId]!;
      final purchase = purchaseOf(first);
      final joined = Purchase(purchase.first, [
        ...purchase.others,
        transaction,
      ]);
      waiting[id] = firstId;
      purchases[firstId] = joined;
      counted[firstId] = first.withStatus(joined.status);
      days.add(firstId);
    }
  }

  /// [t], which counts, is a side of [transfer] now, new or with this side. What
  /// is computed from the purposes is for a new state.
  void join(Transaction t, Transfer transfer) {
    final Transaction(:id, :accountId, transferId: was) = t;
    final counted = _countedTransactions[accountId]!;
    final joined = byId[id]!.inTransfer(transfer.id);
    final sides = _sides;
    final free = _freeSides;
    Iterable<Transaction> changed() => {
      id,
      ...?sides[transfer.id],
    }.map((id) => _countedTransactions[byId[id]!.accountId]?[id]).nonNulls;

    for (final side in changed()) {
      free[_dayKeyOf(side)]?[_kindOf(side)]?.remove(side.id);
    }

    _transfers[transfer.id] = transfer;
    transactions[_places[id]!] = joined;
    byId[id] = joined;
    counted[id] = counted[id]!.inTransfer(transfer.id);
    if (_purchases[id] case final purchase?) {
      _purchases[id] = Purchase(joined, purchase.others);
    }
    sides[was]?.remove(id);
    (sides[transfer.id] ??= {}).add(id);

    for (final side in changed()) {
      if (isFreeSide(side)) _addFreeSide(free, side);
    }
  }

  /// Whether another transaction can be the other side of [t]. Not when the user
  /// has said what it was for. An unknown transaction of a balance is one side
  /// only after the user has said so.
  bool isFreeSide(Transaction t) => t.transferId != null
      ? !hasOtherSide(t)
      : t.discrepancyOf == null &&
            (t.assignment == null || t.assignment is Everyday);

  /// The free sides of an account with this amount, [shift] days after [day], by
  /// what they are and then by id: a statement can have thousands of equal ones.
  Iterable<MapEntry<FreeSideKind, SplayTreeMap<String, Transaction>>>
  freeSidesOf(String accountId, int minor, LocalDate day, {int shift = 0}) =>
      _freeSides[(accountId, minor, _epoch.daysUntil(day) + shift)]?.entries ??
      const [];

  late final _FreeSides _freeSides = _sortFreeSides();

  _FreeSides _sortFreeSides() {
    final _FreeSides sorted = {};

    for (final counted in _countedTransactions.values) {
      counted.values.where(isFreeSide).forEach((t) => _addFreeSide(sorted, t));
    }

    return sorted;
  }

  void _addFreeSide(_FreeSides sides, Transaction t) =>
      ((sides[_dayKeyOf(t)] ??= {})[_kindOf(t)] ??= SplayTreeMap())[t.id] = t;

  static (String, int, int) _dayKeyOf(Transaction t) =>
      (t.accountId, t.amount.minor, _epoch.daysUntil(t.occurredOn));

  FreeSideKind _kindOf(Transaction t) {
    final transfer = transferOf(t);

    return (
      isEveryday: t.assignment is Everyday,
      isInTransfer: transfer != null,
      isFromOutside: switch (transfer?.assignment) {
        final ToSavings it => it.isFromOutside,
        _ => false,
      },
      otherAccountId: transfer?.otherAccountId,
    );
  }

  /// Whether another transaction is in the transfer of [t].
  bool hasOtherSide(Transaction t) =>
      _sides[t.transferId]?.any((id) => id != t.id) ?? false;

  /// What is known of [transaction], one that counts or a new one.
  Purchase purchaseOf(Transaction transaction) =>
      _purchases[transaction.id] ?? Purchase(transaction);

  /// The records of an account that do not count, with those that count instead of
  /// them.
  Map<String, String> uncountedOf(String accountId) => {
    for (final t in transactions)
      if (t.accountId == accountId && !t.isCancelled && !t.isDeleted)
        if (t.mergedInto ?? _undecided[t.id] case final first?)
          t.id: _undecided[first] ?? first,
  };

  /// Whether the user has to say if something is the same as [transaction].
  bool isAwaited(Transaction transaction) =>
      _undecided.containsValue(transaction.id);

  bool isDismissed(String a, String b) =>
      dismissedPairs.any((pair) => pair == (a, b) || pair == (b, a));

  Transfer? transferOf(Transaction transaction) =>
      _transfers[transaction.transferId];

  /// A side of a transfer has the assignment of the transfer.
  Assignment? _assignmentOf(Transaction transaction) =>
      switch (transaction.transferId) {
        null => transaction.assignment,
        final id => _transfers[id]!.assignment,
      };

  /// The expenses of all accounts whose assignment [isMeant].
  Iterable<Transaction> expensesFor(bool Function(Assignment?) isMeant) =>
      accounts
          .expand((account) => transactionsOf(account.id))
          .where(
            (transaction) =>
                transaction.amount.isNegative &&
                isMeant(_assignmentOf(transaction)),
          );

  /// Whether the user, a rule or a merged transfer said what [transaction] was
  /// for. The rest is everyday spending (UC-4.6).
  bool isLabelled(Transaction transaction) {
    if (transaction.transferId case final id?) {
      // Without an assignment it still is a transfer between own accounts.
      return _transfers[id]!.assignment is! Everyday;
    }

    return switch (transaction.assignment) {
      null || Everyday() => false,
      _ => true,
    };
  }

  /// The record that [transaction] is of. Null also for one that the other one
  /// of the pair has deleted.
  SharedRecord? sharedOf(Transaction transaction) =>
      _shared[transaction.assignment?.sharedRecordId];

  /// Both sides of a transfer are one deposit.
  List<Deposit> _deposits() {
    final sides = <String, List<Transaction>>{};

    for (final transaction in _countedTransactions.values.expand(
      (counted) => counted.values,
    )) {
      if (_assignmentOf(transaction) is ToSavings) {
        (sides[transaction.transferId ?? transaction.id] ??= []).add(
          transaction,
        );
      }
    }

    return [
      for (final transactions in sides.values)
        Deposit(
          splits: (_assignmentOf(transactions.first)! as ToSavings).splits,
          isFromOutside:
              (_assignmentOf(transactions.first)! as ToSavings).isFromOutside,
          date:
              (transactions
                          .where((side) => side.amount.isNegative)
                          .firstOrNull ??
                      transactions.first)
                  .occurredOn,
          isCredited: transactions.any((side) => !side.amount.isNegative),
          transactionIds: [for (final side in transactions) side.id],
          ruleAppliedAt: transferOf(transactions.first)?.ruleAppliedAt,
        ),
    ];
  }

  /// The same data with [item] in the plan, instead of the one with its id, and
  /// with [event]. The items stay in the order of their ids.
  UserState withPlanItem(PlanItem item, [SavingsEvent? event]) => _copy(
    planItems: [
      for (final other in planItems)
        if (other.id != item.id) other,
      item,
    ]..sort((a, b) => a.id.compareTo(b.id)),
    savingsEvents: [...savingsEvents, ?event],
  );

  /// The same data after the account is archived, or after it is back. Null when
  /// that changes nothing but whether its balance counts.
  UserState? withOther(Account account) {
    final Account(:id, :type, :isActive) = account;
    bool isOf(String transactionId) => byId[transactionId]?.accountId == id;
    final hasMore = isActive
        ? transactionsOf(id).any((t) => _isHeld(t) && isLabelled(t))
        : purposesBefore.keys.any(isOf) || ignoredInArchive.any(isOf);
    if (!hasMore) return null;

    return _copy(
      accounts: [
        for (final other in accounts)
          other.id == id
              ? Account(id: id, type: type, isActive: !isActive)
              : other,
      ],
      purposesBefore: {
        for (final MapEntry(:key, :value) in purposesBefore.entries)
          if (!isOf(key)) key: value,
      },
      decidedSince: {
        for (final merged in decidedSince)
          if (!isOf(merged)) merged,
      },
    );
  }

  UserState _findCounted() {
    if (purposesBefore.isEmpty && ignoredInArchive.isEmpty) return this;

    bool isIgnored(String? id) =>
        ignoredInArchive.contains(id) || purposesBefore.containsKey(id);

    return _copy(
      transactions: [
        for (final t in transactions)
          if (!ignoredInArchive.contains(t.id))
            purposesBefore.containsKey(t.id)
                ? t.withAssignment(purposesBefore[t.id])
                : t,
      ],
      itemMarks: [
        for (final mark in itemMarks)
          if (!isIgnored(mark.transactionId))
            mark
          else if (mark.carriedTo != null)
            ItemMark(
              item: mark.item,
              kind: MarkKind.carried,
              periodId: mark.periodId,
              carriedTo: mark.carriedTo,
            ),
      ],
      savingsEvents: [
        for (final event in savingsEvents)
          if (!isIgnored(event.transactionId)) event,
      ],
      debts: [
        for (final record in debts)
          if (switch (byId[record.transactionId]) {
            final t? when ignoredInArchive.contains(t.id) => !_isHeld(t),
            _ => true,
          })
            record,
      ],
      purposesBefore: const {},
      decidedSince: const {},
    );
  }

  Set<String> _findIgnored() => {
    for (final account in accounts)
      if (!account.isActive)
        for (final t in transactionsOf(account.id))
          if (_isHeld(t) || decidedSince.contains(t.id))
            for (final record in purchaseOf(t).records) record.id,
  };

  /// Whether [t] is a hold, or was one when its account was archived.
  bool _isHeld(Transaction t) {
    final records = purchaseOf(t).records;

    return t.isHold ||
        records.any((record) => record.isHold) &&
            records.any(
              (record) =>
                  !record.isHold &&
                  (decidedSince.contains(record.id) ||
                      _undecided.containsKey(record.id)),
            );
  }

  UserState _copy({
    List<Account>? accounts,
    List<Transaction>? transactions,
    List<PlanItem>? planItems,
    List<ItemMark>? itemMarks,
    List<SavingsEvent>? savingsEvents,
    List<DebtRecord>? debts,
    Map<String, Assignment?>? purposesBefore,
    Set<String>? decidedSince,
  }) => UserState(
    rev: rev,
    currency: currency,
    timeZone: timeZone,
    accounts: accounts ?? this.accounts,
    second: second,
    snapshots: snapshots,
    transactions: transactions ?? this.transactions,
    transfers: transfers,
    reviewItems: reviewItems,
    sources: sources,
    planItems: planItems ?? this.planItems,
    periods: periods,
    payouts: payouts,
    itemMarks: itemMarks ?? this.itemMarks,
    deviations: deviations,
    dismissedPairs: dismissedPairs,
    reserveEntries: reserveEntries,
    savingsEvents: savingsEvents ?? this.savingsEvents,
    debts: debts ?? this.debts,
    shared: shared,
    hasLedgers: hasLedgers,
    scenarios: scenarios,
    purposesBefore: purposesBefore ?? this.purposesBefore,
    decidedSince: decidedSince ?? this.decidedSince,
  );

  /// Of a possible duplicate only the transaction that came first counts until
  /// the user decides (spec "Account balance", item 5).
  Map<String, Map<String, Transaction>> _count() {
    final existing = {
      for (final transaction in transactions)
        if (transaction.isEffective) transaction.id,
    };
    final undecided = {
      for (final MapEntry(:key, :value) in _undecided.entries)
        if (existing.contains(value)) key,
    };
    final counted = <String, Map<String, Transaction>>{};

    for (final transaction in transactions) {
      if (transaction.isEffective && !undecided.contains(transaction.id)) {
        final purchase = _purchases[transaction.id];
        (counted[transaction.accountId] ??=
            {})[transaction.id] = purchase == null
            ? transaction
            : transaction.withStatus(purchase.status);
      }
    }

    return counted;
  }

  Set<String> _findNotCompared() {
    final freshest = <String, SnapshotMoment>{};
    final found = <String>{};

    for (final BalanceSnapshot(:id, :accountId, :moment) in snapshots) {
      if (freshest[accountId] case final last?
          when last.compareTo(moment) > 0) {
        found.add(id);
      } else {
        freshest[accountId] = moment;
      }
    }

    return found;
  }

  Map<String, List<BalanceSnapshot>> _sortSnapshots() {
    int byMoment((int, BalanceSnapshot) a, (int, BalanceSnapshot) b) {
      final order = a.$2.moment.compareTo(b.$2.moment);

      return order != 0 ? order : a.$1.compareTo(b.$1);
    }

    final sorted = <String, List<BalanceSnapshot>>{};

    for (final (_, snapshot) in snapshots.indexed.toList()..sort(byMoment)) {
      (sorted[snapshot.accountId] ??= []).add(snapshot);
    }

    return sorted;
  }

  Map<(String, int), Set<String>> _sortByDay() {
    final sorted = <(String, int), Set<String>>{};

    for (final MapEntry(key: account, value: counted)
        in _countedTransactions.entries) {
      for (final transaction in counted.values) {
        for (final record in purchaseOf(transaction).records) {
          final day = _epoch.daysUntil(record.occurredOn);
          (sorted[(account, day)] ??= {}).add(transaction.id);
        }
      }
    }

    return sorted;
  }

  Map<String?, Set<String>> _sortSides() {
    final sorted = <String?, Set<String>>{};

    for (final Transaction(:id, :transferId) in transactions) {
      if (transferId != null) (sorted[transferId] ??= {}).add(id);
    }

    return sorted;
  }

  static final _epoch = LocalDate(1970, 1, 1);

  /// The possible duplicates that wait for the user, with the one that counts.
  late final Map<String?, String?> _undecided = {
    for (final item in reviewItems)
      if (item.kind == ReviewItemKind.duplicate)
        item.transactionId: item.otherTransactionId,
  };

  Map<String, Purchase> _merge() {
    final others = <String, List<Transaction>>{};

    for (final transaction in transactions) {
      if (transaction.mergedInto ?? _undecided[transaction.id]
          case final first?) {
        // The first one can wait with all that is merged into it.
        (others[_undecided[first] ?? first] ??= []).add(transaction.own);
      }
    }

    return {
      for (final transaction in transactions)
        if (others[transaction.id] case final records?)
          transaction.id: Purchase(transaction, records),
    };
  }
}

class Account {
  const Account({required this.id, required this.type, this.isActive = true});

  final String id;
  final AccountType type;
  final bool isActive;
}

class BalanceSnapshot {
  const BalanceSnapshot({
    required this.id,
    required this.accountId,
    required this.amount,
    this.isPosted = false,
    required this.source,
    required this.moment,
    required this.recordedAt,
    this.transactionId,
    this.rev = 0,
    this.unseen = const {},
  });

  final String id;
  final String accountId;
  final Money amount;

  /// Else it is the available balance.
  final bool isPosted;
  final BalanceSource source;
  final SnapshotMoment moment;
  final DateTime recordedAt;

  /// The transaction of the same notification.
  final String? transactionId;

  /// The one of its record. A transaction with a lower one was known then.
  final int rev;

  /// The records that were known and were not in its calculation, with those that
  /// counted instead of them, or with themselves when they were after it. Null: a
  /// line with only a date that the balance before it may have.
  final Map<String, String?> unseen;
}

enum TransactionStatus { hold, posted, cancelled }

class Transaction {
  const Transaction({
    required this.id,
    required this.accountId,
    required this.amount,
    required this.source,
    this.occurredAt,
    required this.occurredOn,
    this.status = TransactionStatus.posted,
    this.assignment,
    this.transferId,
    this.mergedInto,
    this.isDeleted = false,
    this.discrepancyOf,
    this.notificationKey,
    this.statementKey,
    this.externalId,
    this.importId,
    this.importRev,
    this.deviceId,
    this.ownAmount,
    this.ownStatus,
    this.recordedRev = 0,
    Money? difference,
  }) : difference = difference ?? amount;

  final String id;
  final String accountId;

  /// Negative for an expense.
  final Money amount;
  final BalanceSource source;

  /// Null for a statement line with only a date.
  final DateTime? occurredAt;
  final LocalDate occurredOn;
  final TransactionStatus status;

  /// Null in a transfer, which holds it.
  final Assignment? assignment;
  final String? transferId;

  /// The transaction that counts instead of this one.
  final String? mergedInto;
  final bool isDeleted;

  /// The snapshot whose difference from the calculated balance it stands for.
  final String? discrepancyOf;

  /// A bank app can use one key for several notifications.
  final String? notificationKey;

  /// Which line of a statement it is, and the import that brought it.
  final String? statementKey;
  final String? importId;

  /// The rev of that import: a later one has a larger. Null before the import is
  /// over. [recordedRev] can be that of an entry that the line has replaced.
  final int? importRev;

  /// The id that the bank has given the line.
  final String? externalId;

  /// The phone that caught the notification.
  final String? deviceId;

  /// What this record itself says, when those merged into it have changed it.
  final Money? ownAmount;
  final TransactionStatus? ownStatus;

  /// The rev of the user before it was recorded.
  final int recordedRev;

  /// Of an unknown one the whole difference of the balance, [amount] is what is
  /// left of it.
  final Money difference;

  bool get isHold => status == TransactionStatus.hold;

  bool get isCancelled => status == TransactionStatus.cancelled;

  /// As it was recorded.
  Transaction get own => ownAmount == null && ownStatus == null
      ? this
      : _copy(ownAmount ?? amount, ownStatus ?? status);

  Transaction withStatus(TransactionStatus status) =>
      status == this.status ? this : _copy(amount, status);

  /// As a side of a transfer, which has the assignment.
  Transaction inTransfer(String id) => _copy(
    amount,
    status,
    joined: id,
    ownAmount: ownAmount,
    ownStatus: ownStatus,
  );

  Transaction withAssignment(Assignment? assignment) => _copy(
    amount,
    status,
    isRenamed: true,
    purpose: assignment,
    ownAmount: ownAmount,
    ownStatus: ownStatus,
  );

  Transaction _copy(
    Money amount,
    TransactionStatus status, {
    String? joined,
    bool isRenamed = false,
    Assignment? purpose,
    Money? ownAmount,
    TransactionStatus? ownStatus,
  }) => Transaction(
    id: id,
    accountId: accountId,
    amount: amount,
    source: source,
    occurredAt: occurredAt,
    occurredOn: occurredOn,
    status: status,
    assignment: joined != null
        ? null
        : isRenamed
        ? purpose
        : assignment,
    transferId: joined ?? transferId,
    mergedInto: mergedInto,
    isDeleted: isDeleted,
    discrepancyOf: discrepancyOf,
    notificationKey: notificationKey,
    statementKey: statementKey,
    externalId: externalId,
    importId: importId,
    importRev: importRev,
    deviceId: deviceId,
    ownAmount: ownAmount,
    ownStatus: ownStatus,
    recordedRev: recordedRev,
    difference: difference,
  );

  bool get isEffective => !isCancelled && mergedInto == null && !isDeleted;
}

class Transfer {
  const Transfer({
    required this.id,
    this.assignment,
    this.debitId,
    this.creditId,
    this.otherAccountId,
    this.isByRule = false,
    this.ruleAppliedAt,
  });

  final String id;
  final Assignment? assignment;
  final String? debitId;
  final String? creditId;

  /// Of the side that is not visible yet, when it is known.
  final String? otherAccountId;

  /// A rule has set [assignment].
  final bool isByRule;

  /// When it did. Null when the user did.
  final DateTime? ruleAppliedAt;
}

enum ReviewItemKind { large, unrecognized, duplicate, discrepancy }

class ReviewItem {
  const ReviewItem({
    required this.id,
    required this.kind,
    this.transactionId,
    this.otherTransactionId,
  });

  final String id;
  final ReviewItemKind kind;

  /// Of a possible duplicate, the one that came later.
  final String? transactionId;

  /// The one that came first.
  final String? otherTransactionId;
}

/// An app whose notifications are read on a device.
class NotificationSource {
  const NotificationSource({
    required this.deviceId,
    required this.package,
    required this.appLabel,
    required this.heardAt,
    required this.silenceDays,
    required this.isWarningHidden,
  });

  final String deviceId;
  final String package;
  final String appLabel;

  /// Its last notification, or when it was chosen if there was none. Not before
  /// the last sign-in on the device: after a sign-out nothing is read.
  final DateTime heardAt;
  final int silenceDays;

  /// Until the next notification.
  final bool isWarningHidden;
}

/// A period from payout to payout.
class PeriodRef {
  const PeriodRef({
    required this.id,
    required this.kind,
    required this.start,
    this.end,
    this.payoutId,
    this.nextExpectedDate,
    this.contributions = const {},
  });

  final String id;
  final PeriodKind kind;

  /// The actual date of the payout that opened it.
  final LocalDate start;

  /// The first day of the next period. Null while the period is open.
  final LocalDate? end;
  final String? payoutId;

  /// Null without a payout schedule.
  final LocalDate? nextExpectedDate;

  /// As they were allocated when the period opened, before the deviations, by
  /// plan item.
  final Map<String, Money> contributions;
}

/// Without [actual] the payout is not confirmed.
typedef PayoutDates = ({LocalDate expected, LocalDate? actual});

class ConfirmedPayout {
  const ConfirmedPayout({
    required this.id,
    required this.dates,
    required this.amount,
    this.transactionId,
  });

  final String id;
  final PayoutDates dates;

  /// The inflow, when it is known.
  final String? transactionId;
  final Money amount;
}

enum MarkKind { paid, skipped, outside, carried, notMarked }

class ItemMark {
  const ItemMark({
    required this.item,
    required this.kind,
    this.transactionId,
    this.periodId,
    this.carriedTo,
    this.isAfterPayout = false,
  });

  final ItemRef item;
  final MarkKind kind;

  /// What the payment was paid with.
  final String? transactionId;

  /// The period of the date. Null while that is not open.
  final String? periodId;

  /// The next period, when the item was open at the end of its own one and the
  /// user has carried it over. The mark is then that of this next period.
  final String? carriedTo;

  /// Set after the last payout was confirmed.
  final bool isAfterPayout;
}

class Deviation {
  const Deviation({
    required this.id,
    required this.periodId,
    required this.item,
    required this.change,
    this.after = const {},
  });

  final String id;
  final String periodId;
  final ItemRef item;
  final DeviationChange change;

  /// Of an extra contribution, the transactions of the transfers that it came on
  /// top of. One that is undone does not count any more.
  final Set<String> after;
}

/// Money for goals and the cushion.
class Deposit {
  const Deposit({
    required this.splits,
    required this.isFromOutside,
    required this.date,
    required this.isCredited,
    required this.transactionIds,
    this.ruleAppliedAt,
  });

  final List<Split> splits;

  /// Then it is not a contribution.
  final bool isFromOutside;

  /// Of the debit, when it is visible: from then on the money is not on the
  /// everyday account.
  final LocalDate date;

  /// Whether the savings account shows it.
  final bool isCredited;

  /// Its sides that are visible.
  final List<String> transactionIds;

  /// When a rule set it. Null when the user did.
  final DateTime? ruleAppliedAt;

  Money? amountFor(SavingsTarget target) =>
      splits.where((split) => split.target == target).firstOrNull?.amount;
}

enum SavingsEventKind {
  opening,
  spent,
  withdrawal,
  cancel,
  move,
  deadlinePassed,
}

class SavingsEvent {
  const SavingsEvent({
    required this.kind,
    required this.target,
    required this.amount,
    required this.at,
    this.transactionId,
  });

  final SavingsEventKind kind;
  final SavingsTarget target;

  /// What it adds to the accumulated amount: negative for a spend.
  final Money amount;
  final DateTime at;

  /// Of a spend, a withdrawal and its cancellation.
  final String? transactionId;
}

/// A loan or a repayment (UC-20).
class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.counterpartyId,
    this.isActive = true,
    required this.kind,
    required this.amount,
    required this.date,
    this.expectedDate,
    this.transactionId,
  });

  final String id;
  final String counterpartyId;

  /// Whether the person is not archived.
  final bool isActive;
  final DebtKind kind;

  /// Always positive.
  final Money amount;
  final LocalDate date;

  /// When the rest of it is expected back.
  final LocalDate? expectedDate;

  /// Whose money it is. Null for cash, or before the app.
  final String? transactionId;
}

/// A shared expense or a settlement (UC-23) that counts.
class SharedRecord {
  const SharedRecord({
    required this.id,
    required this.pairId,
    required this.claim,
    required this.date,
    this.transactionId,
    this.isOtherCurrency = false,
  });

  final String id;
  final String pairId;

  /// How much more the other one owes the user because of it, below zero the
  /// user owes more.
  final Money claim;
  final LocalDate date;

  /// Whose money it is. Null for cash and for what the other one has paid.
  final String? transactionId;

  /// The own money of it is on an account in another currency, so it changes
  /// nothing of what was spent.
  final bool isOtherCurrency;
}

/// A what-if scenario (UC-19).
class Scenario {
  const Scenario({required this.id, required this.name, required this.changes});

  final String id;
  final String name;
  final List<ScenarioChange> changes;
}
