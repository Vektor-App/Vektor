import 'package:vektor_core/vektor_core.dart';

import 'time_zone.dart';

/// All data of one user that the engine computes from. Nothing here is computed
/// from the current time.
class UserState {
  UserState({
    required this.rev,
    required this.currency,
    required this.timeZone,
    this.accounts = const [],
    this.snapshots = const [],
    this.transactions = const [],
    this.transfers = const [],
    this.reviewItems = const [],
    this.planItems = const [],
    this.periods = const [],
    this.payouts = const [],
    this.itemMarks = const [],
    this.deviations = const [],
    this.dismissedPairs = const [],
  });

  final int rev;

  /// The one of [accounts]: the primary one for the feed.
  final Currency currency;
  final TimeZone timeZone;

  /// Those in [currency], with their snapshots and transactions: the second
  /// currency is not in the feed (UC-21).
  final List<Account> accounts;

  /// In the order in which they were recorded.
  final List<BalanceSnapshot> snapshots;
  final List<Transaction> transactions;
  final List<Transfer> transfers;

  /// Those that wait for the user.
  final List<ReviewItem> reviewItems;
  final List<PlanItem> planItems;
  final List<PeriodRef> periods;
  final List<ConfirmedPayout> payouts;
  final List<ItemMark> itemMarks;
  final List<Deviation> deviations;

  /// The transactions that the user called different, by their ids.
  final List<(String, String)> dismissedPairs;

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

  /// The transactions that change a balance, by account.
  late final Map<String, List<Transaction>> _countedTransactions = _count();

  late final Map<String, Transfer> _transfers = {
    for (final transfer in transfers) transfer.id: transfer,
  };

  late final Map<String, SnapshotMoment> _moments = {
    for (final snapshot in snapshots) snapshot.id: snapshot.moment,
  };

  SnapshotMoment momentOf(String snapshotId) => _moments[snapshotId]!;

  PeriodRef? get openPeriod =>
      periods.where((period) => period.end == null).firstOrNull;

  List<Transaction> transactionsOf(String accountId) =>
      _countedTransactions[accountId] ?? const [];

  bool isDismissed(String a, String b) =>
      dismissedPairs.any((pair) => pair == (a, b) || pair == (b, a));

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

  /// Of a possible duplicate only the transaction that came first counts until
  /// the user decides (spec "Account balance", item 5).
  Map<String, List<Transaction>> _count() {
    final existing = {
      for (final transaction in transactions)
        if (transaction.isEffective) transaction.id,
    };
    final undecided = {
      for (final item in reviewItems)
        if (item.kind == ReviewItemKind.duplicate &&
            existing.contains(item.otherTransactionId))
          item.transactionId,
    };
    final counted = <String, List<Transaction>>{};

    for (final transaction in transactions) {
      if (transaction.isEffective && !undecided.contains(transaction.id)) {
        (counted[transaction.accountId] ??= []).add(transaction);
      }
    }

    return counted;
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
    this.importId,
  });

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

  bool get isEffective =>
      status != TransactionStatus.cancelled && mergedInto == null && !isDeleted;
}

class Transfer {
  const Transfer({required this.id, this.assignment});

  final String id;
  final Assignment? assignment;
}

enum ReviewItemKind { large, unrecognized, duplicate, discrepancy }

class ReviewItem {
  const ReviewItem({
    required this.kind,
    this.transactionId,
    this.otherTransactionId,
  });

  final ReviewItemKind kind;

  /// Of a possible duplicate, the one that came later.
  final String? transactionId;

  /// The one that came first.
  final String? otherTransactionId;
}

class PlanItem {
  PlanItem({
    required String id,
    bool isArchived = false,
    required List<PlanVersion> versions,
  }) : this._(id, isArchived, _withoutUndone(versions));

  PlanItem._(this.id, this.isArchived, this.made) : versions = _inForce(made);

  final String id;
  final bool isArchived;

  /// Those that are not undone, in the order in which they were made. Empty when
  /// the creation of the item is undone.
  final List<PlanVersion> made;

  /// Those that are ever in force, by their dates. A deletion is the last one.
  final List<PlanVersion> versions;

  /// The content in force on [date]. Null before the first version and after a
  /// deletion.
  PlanItemData? at(LocalDate date) => versions
      .where((version) => version.effectiveFrom.compareTo(date) <= 0)
      .lastOrNull
      ?.data;

  /// The first day without the item. Null if it is not deleted.
  LocalDate? get deletedFrom => switch (versions.lastOrNull) {
    PlanVersion(kind: PlanVersionKind.deleted, :final effectiveFrom) =>
      effectiveFrom,
    _ => null,
  };

  /// The content in force on [date] and all that is planned for later. Empty for
  /// an archived item and for one that is deleted on [date].
  List<PlanItemData> contentFrom(LocalDate date) => [
    if (!isArchived) ...[
      ?at(date),
      for (final version in versions)
        if (version.effectiveFrom.compareTo(date) > 0) ?version.data,
    ],
  ];

  /// Of versions with one date the last made counts. A deletion is final:
  /// nothing planned after its date brings the item back.
  static List<PlanVersion> _inForce(List<PlanVersion> made) {
    final byDate = <LocalDate, PlanVersion>{};

    for (final version in made) {
      final date = version.effectiveFrom;
      if (byDate[date]?.kind != PlanVersionKind.deleted) byDate[date] = version;
    }

    final sorted = [
      for (final date in byDate.keys.toList()..sort()) byDate[date]!,
    ];
    final deletion = sorted.indexWhere(
      (version) => version.kind == PlanVersionKind.deleted,
    );

    return deletion < 0 ? sorted : sorted.sublist(0, deletion + 1);
  }

  static List<PlanVersion> _withoutUndone(List<PlanVersion> versions) {
    final left = <PlanVersion>[];

    for (final version in versions) {
      if (version.kind != PlanVersionKind.undo) {
        left.add(version);
      } else if (left.isNotEmpty) {
        left.removeLast();
      }
    }

    return left;
  }
}

enum PlanVersionKind { added, changed, deleted, undo }

/// The versions of an item are in the order in which they were made.
class PlanVersion {
  PlanVersion({
    required this.id,
    required this.kind,
    required this.effectiveFrom,
    this.isFixed = false,
    PlanItemData? data,
  }) : data = kind == PlanVersionKind.deleted ? null : data;

  final String id;
  final PlanVersionKind kind;
  final LocalDate effectiveFrom;

  /// Made before the open period: it cannot be undone any more (UC-10).
  final bool isFixed;

  /// Null for a deletion.
  final PlanItemData? data;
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
}

/// Without [actual] the payout is not confirmed.
typedef PayoutDates = ({LocalDate expected, LocalDate? actual});

class ConfirmedPayout {
  const ConfirmedPayout({required this.id, required this.dates});

  final String id;
  final PayoutDates dates;
}

enum MarkKind { paid, skipped, outside, carried, notMarked }

class ItemMark {
  const ItemMark({required this.item, required this.kind});

  final ItemRef item;
  final MarkKind kind;
}

class Deviation {
  const Deviation({
    required this.periodId,
    required this.item,
    required this.change,
  });

  final String periodId;
  final ItemRef item;
  final DeviationChange change;
}
