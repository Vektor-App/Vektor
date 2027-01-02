import '../commands/command.dart';
import '../feed_view/can_spend_view.dart';
import '../feed_view/feed_view.dart';
import '../feed_view/warning.dart';
import '../limits.dart';
import '../money/money.dart';

/// A record of this device that the feed of the server does not have yet. A
/// notification with a balance is two of them.
sealed class PendingRecord {
  const PendingRecord({required this.accountId});

  final String accountId;
}

class PendingTransaction extends PendingRecord {
  const PendingTransaction({
    required super.accountId,
    required this.amount,
    required this.occurredAt,
    this.isHold = false,
    this.notificationKey,
    this.replacesKnownHold = false,
  });

  /// Negative for an expense.
  final Money amount;
  final DateTime occurredAt;
  final bool isHold;

  /// The posting of a hold has the same one.
  final String? notificationKey;

  /// It is the posting of a hold that the server has.
  final bool replacesKnownHold;
}

class PendingBalance extends PendingRecord {
  const PendingBalance({
    required super.accountId,
    required this.amount,
    required this.kind,
    required this.at,
    required this.source,
  });

  final Money amount;
  final BalanceKind kind;
  final DateTime at;
  final BalanceSource source;
}

/// The numbers of the server with what this device has not sent yet (D-2).
abstract final class ProvisionalFeed {
  /// The [records] are in the order of their creation, one can be from before
  /// another: like the server this goes by their time. The apps [heard] are not
  /// silent any more. Throws [MoneyOutOfRange] like every sum.
  static FeedView apply(
    FeedView feed,
    List<PendingRecord> records, {
    Set<({String deviceId, String package})> heard = const {},
  }) {
    if (records.isEmpty && heard.isEmpty) return feed;

    final current = feed.current;
    final balances = {
      for (final balance in current.balances) balance.accountId: balance,
    };
    final holds = <PendingTransaction>[];

    for (final record in _byTime(records)) {
      final balance = balances[record.accountId];
      if (balance == null) continue;

      balances[record.accountId] = switch (record) {
        PendingTransaction() => _add(balance, record, holds),
        PendingBalance() => _replace(balance, record),
      };
    }

    return FeedView(
      rev: feed.rev,
      computedFor: feed.computedFor,
      current: CurrentPeriodView(
        kind: current.kind,
        start: current.start,
        balances: [...balances.values],
        archivedBalances: current.archivedBalances,
        reviewCount: current.reviewCount,
        everydaySpent: current.everydaySpent,
        everydayLeft: current.everydayLeft,
        payments: current.payments,
        reserve: current.reserve,
        allocation: current.allocation,
      ),
      canSpend: _canSpend(feed.canSpend, balances, records),
      payouts: feed.payouts,
      savings: feed.savings,
      debts: feed.debts,
      shared: feed.shared,
      warnings: [
        for (final warning in feed.warnings)
          if (warning is! Silence ||
              !heard.contains((
                deviceId: warning.deviceId,
                package: warning.package,
              )))
            warning,
      ],
      suggestions: feed.suggestions,
      hints: feed.hints,
      layers: feed.layers,
      // Without a record the numbers are those of the server.
      provisional: records.isNotEmpty,
    );
  }

  static List<PendingRecord> _byTime(List<PendingRecord> records) {
    DateTime timeOf(PendingRecord record) => switch (record) {
      PendingTransaction(:final occurredAt) => occurredAt,
      PendingBalance(:final at) => at,
    };
    final sorted = records.indexed.toList()
      ..sort((a, b) {
        final byTime = timeOf(a.$2).compareTo(timeOf(b.$2));

        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });

    return [for (final (_, record) in sorted) record];
  }

  /// [holds] are the unsent ones without a posting.
  static BalanceView _add(
    BalanceView balance,
    PendingTransaction record,
    List<PendingTransaction> holds,
  ) {
    final PendingTransaction(:accountId, :amount, :isHold, :notificationKey) =
        record;
    final BalanceView(:available, :posted) = balance;
    final hold = isHold || notificationKey == null || record.replacesKnownHold
        ? null
        : holds
              .where(
                (hold) =>
                    hold.accountId == accountId &&
                    hold.notificationKey == notificationKey &&
                    hold.amount == amount &&
                    !hold.occurredAt.isAfter(record.occurredAt),
              )
              .firstOrNull;
    holds.remove(hold);
    final isReplacing = record.replacesKnownHold || hold != null;
    if (isHold) holds.add(record);

    // Else the balance of the account has it already.
    final isAfter = record.occurredAt.isAfter(balance.asOf);
    final isCounted = !isReplacing && (isAfter || isHold && posted != null);

    return BalanceView(
      accountId: accountId,
      available: isCounted
          ? available + amount
          // The balance has the posting, its hold is still next to it.
          : isReplacing && posted != null && !isAfter
          ? available - amount
          : available,
      posted: posted != null && !isHold && isAfter ? posted + amount : posted,
      source: balance.source,
      asOf: balance.asOf,
      holds: isHold
          ? balance.holds + amount
          : isReplacing
          ? balance.holds - amount
          : balance.holds,
      besides: balance.besides,
      firstAt: balance.firstAt,
    );
  }

  static BalanceView _replace(BalanceView balance, PendingBalance record) {
    final PendingBalance(:amount, :kind, :at, :source) = record;
    // Another device has entered a newer one.
    if (at.isBefore(balance.asOf)) return balance;

    final isPosted = kind == BalanceKind.posted;

    return BalanceView(
      accountId: balance.accountId,
      // The holds are not in a posted one.
      available: isPosted ? amount + balance.holds : amount,
      posted: isPosted ? amount : null,
      source: source,
      asOf: at,
      holds: balance.holds,
      besides: balance.besides,
      firstAt: balance.firstAt,
    );
  }

  static CanSpendView _canSpend(
    CanSpendView view,
    Map<String, BalanceView> balances,
    List<PendingRecord> records,
  ) {
    var untilPayout = view.untilPayout;
    final terms = <CanSpendTerm>[];

    for (final term in view.terms) {
      final next = term.kind == CanSpendTermKind.balances
          ? _everyday(term, balances)
          : term;
      untilPayout += next.amount - term.amount;
      terms.add(next);
    }

    return CanSpendView(
      untilPayout: untilPayout,
      terms: terms,
      nextExpectedPayout: view.nextExpectedPayout,
      delayed: view.delayed,
      balanceAsOf: view.balanceAsOf == null
          ? null
          : _oldBalance(view, balances, records),
    );
  }

  static CanSpendTerm _everyday(
    CanSpendTerm term,
    Map<String, BalanceView> balances,
  ) {
    final items = [
      for (final CanSpendItem(:id, :amount) in term.items)
        CanSpendItem(id: id, amount: balances[id]?.available ?? amount),
    ];
    final zero = Money(0, term.amount.currency);

    return CanSpendTerm(
      kind: term.kind,
      amount: items.fold(zero, (sum, item) => sum + item.amount),
      items: items,
    );
  }

  /// The moment of the oldest everyday balance, if it was still too old when the
  /// last of the unsent balances was entered.
  static DateTime? _oldBalance(
    CanSpendView view,
    Map<String, BalanceView> balances,
    List<PendingRecord> records,
  ) {
    final now = records.whereType<PendingBalance>().lastOrNull?.at;
    final moments = [
      for (final term in view.terms)
        if (term.kind == CanSpendTermKind.balances)
          for (final item in term.items) ?balances[item.id]?.asOf,
    ]..sort();
    final oldest = moments.firstOrNull;
    if (now == null || oldest == null) return view.balanceAsOf;

    return now.difference(oldest) > oldBalanceAfter ? oldest : null;
  }
}
