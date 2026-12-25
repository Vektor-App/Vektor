import 'package:vektor_core/vektor_core.dart';

import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/item_mark.dart';
import '../../local/savings_event.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../plan/plan_items.dart';

/// Not marked when the period closes. Without an occurrence it is a
/// contribution.
class OpenItem {
  const OpenItem(
    this.ref,
    this.kind, {
    required this.amount,
    required this.canBeCarried,
  });

  final ItemRef ref;

  /// Payments, events or contributions.
  final PayoutDeductionKind kind;
  final Money amount;
  final bool canBeCarried;
}

/// What a payout closes and what it opens, as the server will count it, for the
/// questions before it is confirmed (UC-9.2, UC-9.3).
class PayoutPlan {
  PayoutPlan({
    required this.feed,
    required this.items,
    required this.accounts,
    required this.inflowId,
    required this.marks,
    required this.transfers,
    required this.savingsEvents,
    required this.transactions,
    required this.timeZone,
    required this.expected,
    required this.actual,
  });

  final FeedView feed;

  /// The plan.
  final List<PlanItem> items;
  final List<Account> accounts;

  /// The transaction of the payout. Null: none is chosen.
  final String? inflowId;
  final List<ItemMark> marks;
  final List<Transfer> transfers;
  final List<SavingsEvent> savingsEvents;
  final List<AccountTransaction> transactions;

  /// Of the user.
  final String timeZone;
  final LocalDate expected;

  /// The first day of the new period.
  final LocalDate actual;

  late final _zero = Money(0, feed.canSpend.untilPayout.currency);
  late final _byId = {for (final side in transactions) side.id: side};

  /// The items are divided by the earlier of the two dates, the money by the
  /// actual one.
  late final LocalDate _firstOfNext = expected.compareTo(actual) < 0
      ? expected
      : actual;

  /// What was set aside on the first day of the new period or later: it is of
  /// that period.
  late final Map<SavingsTarget, Money> _early = _depositsFrom(actual);

  /// What has come from outside since then: it deposits no contribution.
  late final Map<SavingsTarget, Money> _earlyOutside = _depositsFrom(
    actual,
    isFromOutside: true,
  );

  /// What has changed the pots besides the transfers since then, below zero when
  /// more was taken out than came back.
  Money _earlyEvents(SavingsView view) => Money(
    _eventsSince(view).fold(0, (sum, event) => sum + event.amount),
    _zero.currency,
  );

  Iterable<SavingsEvent> _eventsSince(SavingsView view) => savingsEvents.where(
    (event) =>
        event.target == view.target &&
        !event.isOpening &&
        dayOf(inTimeZone(event.at, timeZone)).compareTo(actual) >= 0,
  );

  /// What the closed period leaves. The initial one closes without a list.
  late final List<OpenItem> openItems = feed.current.kind != PeriodKind.regular
      ? const []
      : [
          for (final (kind, items) in [
            (PayoutDeductionKind.payments, _payments),
            (PayoutDeductionKind.events, _events),
          ])
            for (final CanSpendItem(:id, :amount, :occurrence) in items)
              if (occurrence!.compareTo(_firstOfNext) < 0)
                OpenItem(
                  ItemRef(id, occurrence),
                  kind,
                  amount: _zero - amount,
                  canBeCarried: !_isCarried(ItemRef(id, occurrence)),
                ),
          for (final view in feed.savings)
            if (_leftOf(view) case final left when left.minor > 0)
              OpenItem(
                ItemRef(view.itemId),
                PayoutDeductionKind.contributions,
                amount: left,
                // The next contributions to it catch up.
                canBeCarried: view.date == null,
              ),
        ];

  /// What the "for people and the unexpected" line gives to the reserve.
  late final Money toReserve = switch (feed.current.reserve) {
    final reserve? when feed.current.kind == PeriodKind.regular =>
      reserve.expenses.fold(
        reserve.lineLeft,
        (sum, expense) =>
            _isEarly(_byId[expense.transactionId]) ? sum + expense.byLine : sum,
      ),
    _ => _zero,
  };

  /// The payout of [amount] against the plan of the new period, with the
  /// [carried] items and the [edited] amounts, which are not cut further. Null
  /// without a forecast of this payout: only the server knows that plan then.
  AllocationView? allocation(
    Money amount, {
    Set<ItemRef> carried = const {},
    Map<ItemRef, Money> edited = const {},
  }) {
    final payout = feed.payouts.firstOrNull;
    if (payout == null || payout.expectedDate != expected) return null;

    final groups = {
      for (final PayoutDeduction(:kind, :items) in payout.deductions)
        kind: items,
    };
    List<CanSpendItem> withMoved(
      PayoutDeductionKind kind,
      List<CanSpendItem> ofThis,
    ) => [
      for (final item in ofThis)
        if (carried.contains(ItemRef(item.id, item.occurrence)) ||
            item.occurrence!.compareTo(_firstOfNext) >= 0 &&
                item.occurrence!.compareTo(expected) < 0)
          item,
      ...?groups[kind],
    ];
    final amounts = _possible(edited);
    final deductions = [
      for (final (kind, items) in [
        (
          PayoutDeductionKind.payments,
          withMoved(PayoutDeductionKind.payments, _payments),
        ),
        (
          PayoutDeductionKind.everyday,
          groups[PayoutDeductionKind.everyday] ?? const <CanSpendItem>[],
        ),
        (
          PayoutDeductionKind.events,
          withMoved(PayoutDeductionKind.events, _events),
        ),
        (
          PayoutDeductionKind.line,
          groups[PayoutDeductionKind.line] ?? const <CanSpendItem>[],
        ),
        (
          PayoutDeductionKind.contributions,
          _contributions(
            groups[PayoutDeductionKind.contributions] ?? const [],
            carried,
          ),
        ),
      ])
        if (items.isNotEmpty)
          _group(kind, [for (final item in items) _editedOf(item, amounts)]),
    ];
    var extra = _zero;

    // Also for a goal that is closed since.
    for (final MapEntry(key: target, value: early) in _early.entries) {
      final view = feed.savings
          .where((view) => view.target == target)
          .firstOrNull;
      final above = view == null
          ? early
          : early - _contributionTo(view, deductions);
      if (above.minor > 0) extra += above;
    }

    return AllocationView.of(
      amount,
      deductions,
      order: order,
      cushionId: feed.savings
          .where((view) => view.target == SavingsTarget.cushion)
          .firstOrNull
          ?.itemId,
      used: {
        for (final PayoutDeduction(:kind, :items) in deductions)
          for (final CanSpendItem(:id) in items)
            if (kind == PayoutDeductionKind.everyday)
              ItemRef(id): _everyday
            else if (kind == PayoutDeductionKind.line)
              ItemRef(id): _people,
        for (final view in feed.savings)
          ItemRef(view.itemId): ?_early[view.target],
        ...edited,
      },
      extra: extra.minor > 0 ? extra : null,
    );
  }

  /// What the goal [view] still needs beyond what it has and what the
  /// [allocation] still plans for it.
  Money roomOf(SavingsView view, AllocationView allocation) {
    final missing = view.size - view.accumulated;
    final left = _contributionTo(view, allocation.deductions) - _earlyTo(view);

    return left.isNegative ? missing : missing - left;
  }

  /// What [deductions] have for [view].
  Money _contributionTo(SavingsView view, List<PayoutDeduction> deductions) => [
    for (final PayoutDeduction(:kind, :items) in deductions)
      if (kind == PayoutDeductionKind.contributions)
        for (final item in items)
          if (item.id == view.itemId) _zero - item.amount,
  ].fold(_zero, (sum, amount) => sum + amount);

  /// The most important first, with what the plan does not rank.
  late final List<PriorityRef> order = rankingOf(
    items,
    switch (planItemOf<Priorities>(items, expected)?.at(expected)) {
      Priorities(:final order) => order,
      _ => const [],
    },
    expected,
    feed,
  );

  /// The payments of this period that are not marked, below zero like the lines
  /// of the forecast.
  late final List<CanSpendItem> _payments = [
    for (final payment in feed.current.payments)
      if (payment.mark == PaymentMark.unpaid)
        CanSpendItem(
          id: payment.itemId,
          amount: _zero - payment.amount,
          occurrence: payment.occurrence,
        ),
  ];

  /// The events of this period without an expense.
  late final List<CanSpendItem> _events = [
    for (final CanSpendTerm(:kind, :items) in feed.canSpend.terms)
      if (kind == CanSpendTermKind.events)
        for (final item in items)
          if (item.occurrence != null && (item.spent?.minor ?? 0) == 0)
            CanSpendItem(
              id: item.id,
              amount: item.amount,
              occurrence: item.occurrence,
            ),
  ];

  /// Once is enough.
  bool _isCarried(ItemRef ref) =>
      marks.any((mark) => mark.item == ref && mark.carriedTo != null);

  /// The rest of the contribution of this period.
  Money _leftOf(SavingsView view) {
    final rest = view.contribution - view.deposited + _earlyTo(view);
    final missing = _missing(view);
    final left =
        view.target != SavingsTarget.cushion && missing.minor < rest.minor
        ? missing
        : rest;

    return left.isNegative ? _zero : left;
  }

  Money _earlyTo(SavingsView view) => _early[view.target] ?? _zero;

  Money _outsideTo(SavingsView view) => _earlyOutside[view.target] ?? _zero;

  Money _accumulatedBefore(SavingsView view) =>
      view.accumulated - _earlyTo(view) - _outsideTo(view) - _earlyEvents(view);

  /// Before the new period.
  Money _missing(SavingsView view) => view.size - _accumulatedBefore(view);

  /// A goal does not get more than it needs.
  Map<ItemRef, Money> _possible(Map<ItemRef, Money> edited) => {
    ...edited,
    for (final view in feed.savings)
      if (edited[ItemRef(view.itemId)] case final amount?
          when view.target != SavingsTarget.cushion &&
              amount.minor > _missing(view).minor)
        ItemRef(view.itemId): _missing(view).isNegative
            ? _zero
            : _missing(view),
  };

  /// The forecast counts on every contribution of this period. One that was not
  /// made changes the next one.
  List<CanSpendItem> _contributions(
    List<CanSpendItem> forecast,
    Set<ItemRef> carried,
  ) {
    final result = {for (final item in forecast) item.id: item};

    for (final view in feed.savings) {
      final left = _leftOf(view);
      if (left.minor == 0 &&
          _earlyTo(view).minor == 0 &&
          _outsideTo(view).minor == 0 &&
          _eventsSince(view).isEmpty) {
        continue;
      }

      final data = items
          .where((item) => item.id == view.itemId)
          .firstOrNull
          ?.at(expected);
      final missing = _missing(view);
      final more = carried.contains(ItemRef(view.itemId)) ? left : _zero;
      final contribution = switch (data) {
        Goal(date: null, :final contribution?) => _smaller(
          _smaller(contribution, _larger(missing, _zero)) + more,
          missing + _earlyTaken(view),
        ),
        Goal(date: _?) => switch (_payoutsLeft(view)) {
          > 0 && final count when missing.minor > 0 => missing.divCeil(count),
          _ => _zero,
        },
        Cushion(:final contribution) => contribution + more,
        _ => null,
      };
      if (contribution == null) continue;

      if (contribution.minor > 0) {
        result[view.itemId] = CanSpendItem(
          id: view.itemId,
          amount: _zero - contribution,
        );
      } else {
        result.remove(view.itemId);
      }
    }

    return [...result.values];
  }

  /// What was taken out of [view] on the first day of the new period or later:
  /// it can be set aside again, also when it is back.
  Money _earlyTaken(SavingsView view) => Money(
    _eventsSince(view)
        .where((event) => event.amount < 0)
        .fold(0, (sum, event) => sum - event.amount),
    _zero.currency,
  );

  static Money _smaller(Money a, Money b) => a.minor < b.minor ? a : b;

  static Money _larger(Money a, Money b) => a.minor > b.minor ? a : b;

  /// With this payout. Those of the view begin with the one before it.
  int _payoutsLeft(SavingsView view) =>
      (view.payoutsLeft ?? 0) -
      (feed.current.kind == PeriodKind.regular ? 1 : 0);

  CanSpendItem _editedOf(CanSpendItem item, Map<ItemRef, Money> edited) =>
      switch (edited[ItemRef(item.id, item.occurrence)]) {
        null => item,
        final amount => CanSpendItem(
          id: item.id,
          amount: _zero - amount,
          occurrence: item.occurrence,
          planned: _zero - item.amount,
        ),
      };

  PayoutDeduction _group(PayoutDeductionKind kind, List<CanSpendItem> items) =>
      PayoutDeduction(
        kind: kind,
        amount: items.fold(_zero, (sum, item) => sum + item.amount),
        items: items,
      );

  bool _isEarly(AccountTransaction? side) =>
      side != null && side.occurredOn.compareTo(actual) >= 0;

  /// What the new period has spent already.
  late final Money _everyday = everydayOf(
    transactions.where((side) => side.id != inflowId && _isEarly(side)),
    accounts,
    _zero,
  );
  late final Money _people = peopleOf(transactions.where(_isEarly), _zero);

  Map<SavingsTarget, Money> _depositsFrom(
    LocalDate day, {
    bool isFromOutside = false,
  }) => depositsOf(
    transfers,
    _byId,
    _zero,
    (occurredOn) => occurredOn.compareTo(day) >= 0,
    isFromOutside: isFromOutside,
  );
}

/// What [transactions] have taken from the everyday [accounts] in the primary
/// currency without another purpose. What came back is subtracted.
Money everydayOf(
  Iterable<AccountTransaction> transactions,
  List<Account> accounts,
  Money zero,
) {
  final ids = {
    for (final Account(:id, :type, :isPrimary) in accounts)
      if (isPrimary && type == AccountType.everyday) id,
  };

  return spentOf(
    transactions.where(
      (transaction) =>
          ids.contains(transaction.accountId) &&
          !transaction.isTransfer &&
          switch (transaction.assignment) {
            null || Everyday() => true,
            _ => false,
          },
    ),
    zero,
  );
}

/// For people and the unexpected.
Money peopleOf(Iterable<AccountTransaction> transactions, Money zero) =>
    spentOf(
      transactions.where(
        (transaction) => transaction.assignment is PeopleUnexpected,
      ),
      zero,
    );

Money spentOf(Iterable<AccountTransaction> transactions, Money zero) => Money(
  transactions.fold(0, (sum, transaction) => sum - transaction.minor),
  zero.currency,
);

/// What was set aside with the [transfers] on the days that [isIn] accepts, or
/// what has come from outside on them.
/// [byId] are the transactions.
Map<SavingsTarget, Money> depositsOf(
  List<Transfer> transfers,
  Map<String, AccountTransaction> byId,
  Money zero,
  bool Function(LocalDate day) isIn, {
  bool isFromOutside = false,
}) {
  final result = <SavingsTarget, Money>{};

  for (final (:debitId, :creditId, :assignment, otherAccountId: _, isByRule: _)
      in transfers) {
    final side = byId[debitId] ?? byId[creditId];
    if (assignment is! ToSavings ||
        assignment.isFromOutside != isFromOutside ||
        side == null ||
        !isIn(side.occurredOn)) {
      continue;
    }

    for (final Split(:target, :amount) in assignment.splits) {
      result[target] = (result[target] ?? zero) + amount;
    }
  }

  return result;
}

LocalDate dayBefore(LocalDate day) {
  final before = DateTime.utc(day.year, day.month, day.day - 1);

  return LocalDate(before.year, before.month, before.day);
}
