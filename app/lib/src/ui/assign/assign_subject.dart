import 'package:vektor_core/vektor_core.dart';

import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/name_key.dart';
import '../../local/transfer.dart';
import '../../local/user_data.dart';
import '../debts/debts_builder.dart';
import '../feed/feed_builder.dart';
import '../ledger/ledger_builder.dart';
import '../payout/inflow_choice.dart';
import '../plan/plan_item_text.dart';

/// A yearly event with the date that an expense is for.
typedef EventOption = ({String itemId, YearlyEvent event, LocalDate date});

/// What is asked about: a transaction and what it can have been, all as it was
/// when the question was opened. So nothing on the screen changes because of the
/// answer itself.
class AssignSubject {
  const AssignSubject({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    required this.transfer,
    required this.all,
    required this.items,
    required this.shown,
    this.hasDebts = false,
    this.hasSecond = false,
    this.debt,
    this.ledger,
    this.itemId,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final AccountTransaction transaction;

  /// The one that it is a side of.
  final Transfer? transfer;

  /// The transactions of every account.
  final List<AccountTransaction> all;

  /// Of the plan.
  final List<PlanItem> items;
  final FeedData shown;

  /// The module of debts is on.
  final bool hasDebts;

  /// The module of the second currency is on.
  final bool hasSecond;

  /// The record that another answer deletes.
  final LinkedDebt? debt;

  /// The shared ledgers. Null: they are not asked about.
  final LedgerData? ledger;

  /// Of the "review" queue while the [transaction] waits there. Null: what was
  /// said about it changes.
  final String? itemId;

  /// What was said before.
  Assignment? get purpose => transfer?.assignment ?? transaction.assignment;

  bool get isExpense => transaction.minor < 0;

  Money get amount => Money(transaction.minor.abs(), currency);

  AccountTransaction? get otherSide => transaction.otherSideIn(all);

  /// A transfer with both sides stays one. An exchange can be taken apart.
  bool get isWhole =>
      purpose is! Exchange &&
      (otherSide != null || transaction.isTransfer && !_isAlone);

  /// Only one side of it is known.
  bool get _isAlone =>
      transfer != null &&
      (transfer!.debitId == null || transfer!.creditId == null);

  /// The rule of `Assign`. A closed goal and what a rule has set aside have their
  /// own ways.
  bool get canChange =>
      !(transfer?.isByRule ?? false) &&
      switch (purpose) {
        Payout() => false,
        // The ledger of a broken pair can only be read.
        Shared() || Settlement() => linked?.pair.status == PairStatus.active,
        // It counts at once, so the account has to be there, and the person too
        // (UC-20).
        Debt() => account != null && !(debt?.person.isArchived ?? false),
        // The other transaction is left alone then.
        Exchange() => account != null && _named(otherSide?.accountId) != null,
        _ => true,
      };

  /// Null: it is in the archive.
  Account? get account => _named(transaction.accountId);

  Account? _named(String? id) =>
      shown.accounts.where((account) => account.id == id).firstOrNull;

  /// The plan is in the primary currency.
  bool get isInPlan => !isWhole && (account?.isPrimary ?? true);

  /// It can have been a debt or a repayment. The debts are in the primary
  /// currency.
  bool get canBeDebt => hasDebts && !isWhole && (account?.isPrimary ?? false);

  /// The record that another answer deletes, or takes the transaction from.
  LinkedRecord? get linked => ledger?.linkedTo(purpose);

  /// It can be of a ledger with a joint payer, in the currency of the account.
  bool get canBeShared =>
      (ledger?.isOn ?? false) &&
      ledger!.activeIn(currency).isNotEmpty &&
      !isWhole &&
      account != null;

  /// It can be a side of an exchange, but not of one that is there already.
  bool get canBeExchange =>
      hasSecond && !isWhole && account != null && purpose is! Exchange;

  /// Those that can be the other side of an own transfer.
  List<Account> get others => [
    if (account case final own? when !isWhole)
      for (final other in shown.accounts)
        if (other.id != own.id && other.isPrimary == own.isPrimary) other,
  ];

  /// The one that was named as the other side.
  Account? get other => _named(transfer?.otherAccountId);

  String? get debitAccountId =>
      isExpense ? transaction.accountId : otherSide?.accountId;

  String? get creditAccountId =>
      isExpense ? otherSide?.accountId : transaction.accountId;

  List<SavingsView> get savings => shown.feed?.savings ?? const [];

  List<SavingsView> potsOn(String? accountId) => [
    for (final view in savings)
      if (view.accountId == accountId) view,
  ];

  /// What came to an account with savings, without its other side.
  bool get canBeSaved =>
      !isExpense &&
      !isWhole &&
      account != null &&
      potsOn(transaction.accountId).isNotEmpty;

  /// What a difference was is recorded first.
  List<SavingsView> spendableOn(String? accountId) =>
      transaction.kind == TransactionKind.discrepancy
      ? const []
      : potsOn(accountId);

  /// The nearest date goes first.
  List<EventOption> get events {
    final day = transaction.occurredOn;

    return [
      if (isExpense && isInPlan)
        for (final item in items)
          if (item.contentFrom(day).firstOrNull case final YearlyEvent event)
            (itemId: item.id, event: event, date: nearestEvent(event, day)),
    ]..sort((a, b) {
      final byDate = day
          .daysUntil(a.date)
          .abs()
          .compareTo(day.daysUntil(b.date).abs());

      return byDate != 0
          ? byDate
          : nameKey(a.event.name).compareTo(nameKey(b.event.name));
    });
  }

  /// Those that this expense can have paid, also the one that it has.
  List<PaymentView> get payments => [
    for (final payment in _allPayments)
      if (_canHavePaid(payment)) payment,
  ];

  /// The others: the user has said something else about them.
  List<PaymentView> get markedPayments => [
    for (final payment in _allPayments)
      if (!_canHavePaid(payment)) payment,
  ];

  bool get hasPayments => _allPayments.isNotEmpty;

  List<PaymentView> get _allPayments => isExpense && isInPlan && account != null
      ? shown.feed?.current.payments ?? const []
      : const [];

  bool _canHavePaid(PaymentView payment) => switch (payment.mark) {
    PaymentMark.unpaid => true,
    PaymentMark.paid =>
      payment.transactionId == null || payment.transactionId == transaction.id,
    _ => false,
  };

  /// The day of the payout that this inflow can be. Null: it cannot be one.
  LocalDate? get payout {
    final feed = shown.feed;
    final expected = feed?.canSpend.nextExpectedPayout;
    if (feed == null || expected == null) return null;

    return inflowsOf(
          [transaction],
          shown.accounts,
          items,
          expected: expected,
          start: feed.current.start,
        ).isEmpty
        ? null
        : expected;
  }

  /// What the events of [option] have cost without this [transaction].
  Money spentOn(EventOption option) => all
      .where(
        (other) =>
            other.id != transaction.id &&
            switch (other.assignment) {
              EventSpend(:final itemId) => itemId == option.itemId,
              _ => false,
            } &&
            nearestEvent(option.event, other.occurredOn) == option.date,
      )
      .fold(
        Money(0, currency),
        (sum, other) => sum - Money(other.minor, currency),
      );

  Command command(
    CommandId id,
    Assignment assignment, {
    String? otherAccountId,
  }) => switch ((assignment, itemId)) {
    (Everyday(), final itemId?) => MarkEveryday(id, reviewItemId: itemId),
    _ => Assign(
      id,
      transactionId: transaction.id,
      assignment: assignment,
      otherAccountId: otherAccountId,
      expectStatus: itemId == null ? null : ExpectedStatus.waiting,
    ),
  };
}

/// The date of [event] that an expense on [day] is for, as the server counts: the
/// nearest one, of two equally near ones the earlier.
LocalDate nearestEvent(YearlyEvent event, LocalDate day) {
  final dates = [
    for (var year = day.year - 1; year <= day.year + 1; year++)
      ?nextEvent(event, LocalDate(year, 1, 1)),
  ];
  if (dates.isEmpty) return (event.date ?? event.month)!;

  return dates.reduce(
    (a, b) => day.daysUntil(b).abs() < day.daysUntil(a).abs() ? b : a,
  );
}
