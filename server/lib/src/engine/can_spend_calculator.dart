import 'package:vektor_core/vektor_core.dart';

import 'balance_calculator.dart';
import 'debt_ledger.dart';
import 'period_calendar.dart';
import 'plan_resolver.dart';
import 'savings_ledger.dart';
import 'user_state.dart';
import 'yearly_events.dart';

/// "Can spend" until the next payout (UC-8).
abstract final class CanSpendCalculator {
  static CanSpendView compute(UserState state, DateTime now) {
    final today = state.timeZone.dateOf(now);
    final payout = state.openPeriod?.nextExpectedDate;
    final (from, to) = paymentDates(state, today);
    final reserve = SavingsLedger.reserve(state, today);
    final zero = Money(0, state.currency);
    final terms = [
      _term(CanSpendTermKind.balances, state, [
        for (final account in state.everydayAccounts)
          if (BalanceCalculator.current(state, account.id) case final balance?)
            CanSpendItem(id: account.id, amount: balance.available),
      ]),
      if (reserve != null && reserve.amount.minor > 0)
        _term(CanSpendTermKind.reserve, state, [
          CanSpendItem(id: reserve.accountId, amount: zero - reserve.amount),
        ]),
      if (_contributions(state, today) case final items when items.isNotEmpty)
        _term(CanSpendTermKind.contributions, state, items),
      if ([...carriedPayments(state), ...payments(state, from, to)]
          case final items when items.isNotEmpty)
        _term(CanSpendTermKind.payments, state, items),
      if ([
            ...YearlyEvents.carried(state),
            ...YearlyEvents.between(state, from, to),
          ]
          case final items when items.isNotEmpty)
        _term(CanSpendTermKind.events, state, items),
      if (_line(state, reserve, today) case final item?)
        _term(CanSpendTermKind.line, state, [item]),
      if (DebtLedger.untilPayout(state, to, today) case final items
          when items.isNotEmpty)
        _term(CanSpendTermKind.debts, state, items),
    ];

    return CanSpendView(
      untilPayout: _sum(state, terms.map((term) => term.amount)),
      terms: terms,
      nextExpectedPayout: payout,
      delayed: payout != null && today.compareTo(payout) > 0,
      balanceAsOf: _oldBalance(state, now),
    );
  }

  /// The undeposited contributions of the current period.
  static List<CanSpendItem> _contributions(UserState state, LocalDate today) =>
      [
        for (final SavingsPot(:itemId, :contribution, :deposited, :left)
            in SavingsLedger.pots(state, today))
          if (left.minor > 0)
            CanSpendItem(
              id: itemId,
              amount: Money(0, state.currency) - left,
              planned: contribution,
              spent: deposited,
            ),
      ];

  /// What is left of the "for people and the unexpected" line of the current
  /// period, which can be nothing. Null when it has no line.
  static CanSpendItem? _line(
    UserState state,
    ReserveView? reserve,
    LocalDate today,
  ) {
    final line = reserve?.line;
    if (line == null) return null;

    final zero = Money(0, state.currency);

    return CanSpendItem(
      id: PlanResolver.current(
        state,
        today,
      ).items.entries.firstWhere((entry) => entry.value is PeopleLine).key,
      amount: zero - reserve!.lineLeft,
      planned: line,
      spent: SavingsLedger.peopleExpenses(
        state,
        state.openPeriod!,
      ).fold<Money>(zero, (sum, expense) => sum - expense.amount),
    );
  }

  /// The first day of the payments of the current period, and the first one
  /// after them. Without a payout schedule the period has no end: then it is a
  /// month from [today].
  static (LocalDate, LocalDate) paymentDates(UserState state, LocalDate today) {
    final period = state.openPeriod;
    final opening = state.payouts
        .where((payout) => payout.id == period?.payoutId)
        .firstOrNull;

    return (
      opening == null
          ? period?.start ?? today
          : PeriodCalendar.firstItemDate(opening.dates),
      period?.nextExpectedDate ?? monthAfter(today),
    );
  }

  /// The mandatory payments that the user can mark, by date: those of the
  /// current period with those carried to it, and while the payout is late,
  /// those of the month ahead. One that is marked stays when the payout moves
  /// before it.
  static List<PaymentView> markablePayments(UserState state, LocalDate today) {
    if (state.openPeriod == null) return const [];

    final (from, to) = paymentDates(state, today);
    final end = today.compareTo(to) > 0 ? monthAfter(today) : to;
    // The day of a payment can have changed within its month.
    final last = [
      end,
      for (final mark in state.itemMarks)
        if (mark.item.occurrence case final date?) monthAfter(date),
    ].reduce((a, b) => a.compareTo(b) > 0 ? a : b);

    return [
      ..._carriedViews(state),
      for (final payment in _paymentViews(state, from, last))
        if (payment.occurrence.compareTo(end) < 0 ||
            payment.mark != PaymentMark.unpaid)
          payment,
    ]..sort((a, b) {
      final byDate = a.occurrence.compareTo(b.occurrence);

      return byDate != 0 ? byDate : a.itemId.compareTo(b.itemId);
    });
  }

  /// The mandatory payments from [from] up to [to], without [to], that are not
  /// settled.
  static List<CanSpendItem> payments(
    UserState state,
    LocalDate from,
    LocalDate to,
  ) => _unpaid(state, _paymentViews(state, from, to));

  /// Those that were open at the end of the last period, were carried to the
  /// open one and are not settled.
  static List<CanSpendItem> carriedPayments(UserState state) =>
      _unpaid(state, _carriedViews(state));

  /// All that the open period has to pay, also what is paid already: `spent` is
  /// what the money before its payout has paid.
  static List<CanSpendItem> plannedPayments(UserState state, LocalDate today) {
    final (from, to) = paymentDates(state, today);

    return [
      for (final view in [
        ..._carriedViews(state),
        ..._paymentViews(state, from, to),
      ])
        if (view.mark == PaymentMark.unpaid || view.mark == PaymentMark.paid)
          _item(
            state,
            view,
            spent: _isPaidAhead(state, view) ? view.amount : null,
          ),
    ];
  }

  /// Without a transaction it was, when it was marked before the payout.
  static bool _isPaidAhead(UserState state, PaymentView view) {
    final PaymentView(:itemId, :occurrence, :mark, :transactionId) = view;
    if (mark != PaymentMark.paid) return false;

    final item = state.planItems.firstWhere((item) => item.id == itemId);
    final transaction = state.accounts
        .expand((account) => state.transactionsOf(account.id))
        .where((transaction) => transaction.id == transactionId)
        .firstOrNull;

    return transaction == null
        ? !PeriodCalendar.markOf(state, item, occurrence)!.isAfterPayout
        : transaction.occurredOn.compareTo(state.openPeriod!.start) < 0;
  }

  static List<CanSpendItem> _unpaid(UserState state, List<PaymentView> views) =>
      [
        for (final view in views)
          if (view.mark == PaymentMark.unpaid) _item(state, view),
      ];

  static CanSpendItem _item(
    UserState state,
    PaymentView view, {
    Money? spent,
  }) => CanSpendItem(
    id: view.itemId,
    amount: Money(0, state.currency) - view.amount,
    occurrence: view.occurrence,
    spent: spent,
  );

  static List<PaymentView> _carriedViews(UserState state) => [
    for (final (item, date) in PeriodCalendar.carried(state))
      if (item.at(date) case final MandatoryPayment payment)
        _paymentView(state, item, payment, date),
  ];

  static List<PaymentView> _paymentViews(
    UserState state,
    LocalDate from,
    LocalDate to,
  ) => [
    for (final item in state.planItems)
      if (!item.isArchived)
        for (final date in PeriodCalendar.occurrences(item, from, to))
          if (item.at(date) case final MandatoryPayment payment)
            _paymentView(state, item, payment, date),
  ];

  /// A mark settles the payment, whatever was paid. A deviation of the open
  /// period replaces the plan.
  static PaymentView _paymentView(
    UserState state,
    PlanItem item,
    MandatoryPayment payment,
    LocalDate date,
  ) {
    final mark = PeriodCalendar.markOf(state, item, date);
    final change = PeriodCalendar.changeOf(state, item, date);

    return PaymentView(
      itemId: item.id,
      occurrence: date,
      amount: change is SetAmount ? change.amount : payment.amount,
      mark: switch (mark?.kind) {
        MarkKind.paid => PaymentMark.paid,
        MarkKind.skipped => PaymentMark.skipped,
        MarkKind.outside => PaymentMark.outside,
        MarkKind.carried ||
        MarkKind.notMarked ||
        null => change is Skip ? PaymentMark.skipped : PaymentMark.unpaid,
      },
      transactionId: mark?.transactionId,
    );
  }

  /// The moment of the oldest balance, if it is too old.
  static DateTime? _oldBalance(UserState state, DateTime now) {
    final moments = [
      for (final account in state.everydayAccounts)
        ?BalanceCalculator.current(state, account.id)?.asOf,
    ]..sort();
    final oldest = moments.firstOrNull;

    return oldest != null && now.difference(oldest) > oldBalanceAfter
        ? oldest
        : null;
  }

  static CanSpendTerm _term(
    CanSpendTermKind kind,
    UserState state,
    List<CanSpendItem> items,
  ) => CanSpendTerm(
    kind: kind,
    amount: _sum(state, items.map((item) => item.amount)),
    items: items,
  );

  static Money _sum(UserState state, Iterable<Money> amounts) =>
      amounts.fold(Money(0, state.currency), (sum, amount) => sum + amount);
}
