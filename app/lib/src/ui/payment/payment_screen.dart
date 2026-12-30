import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../accounts/restore_first.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../control.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../feed/feed_notes.dart';
import '../history/history_builder.dart';
import '../money_text.dart';
import '../plan/one_off_screen.dart';
import '../plan/plan_item_name.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'payment_expense.dart';
import 'payment_text.dart';

/// A mandatory payment of one date and what can be said about it (UC-4.3 and
/// UC-4.4).
class PaymentScreen extends StatelessWidget {
  const PaymentScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.itemId,
    required this.occurrence,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String itemId;
  final LocalDate occurrence;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => HistoryBuilder(
        data: data,
        timeZone: timeZone,
        title: texts.paymentKind,
        builder: (context, shown, transactions) {
          final items = planItems.data;

          if (items == null) {
            return ScreenLayout(
              header: BackHeader(title: texts.paymentKind),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          final feed = shown.feed;
          final today = dayOf(shown.now);
          final plan = paymentOn(items, itemId, occurrence);
          final payment = feed?.current.payments
              .where(
                (payment) =>
                    payment.itemId == itemId &&
                    payment.occurrence == occurrence,
              )
              .firstOrNull;
          final header = BackHeader(
            title: plan?.name ?? texts.paymentKind,
            subtitle: texts.paymentOn(
              dayText(context, occurrence, today: today),
            ),
          );
          final offline = shown.offlineSince == null
              ? null
              : OfflineMark(shown: shown);

          if (feed == null || payment == null) {
            return ScreenLayout(
              header: header,
              children: [
                ?offline,
                feed == null
                    ? NoFeedBlock(
                        isUnreadable: shown.isUnreadable,
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                      )
                    : WarningBlock(tone: Tone.info, title: texts.paymentGone),
              ],
            );
          }

          return _PaymentForm(
            data: data,
            feed: feed,
            payment: payment,
            transactions: transactions,
            accounts: shown.accounts,
            allAccounts: shown.allAccounts,
            currency: currency,
            now: shown.now,
            timeZone: timeZone,
            header: header,
            offline: offline,
          );
        },
      ),
    );
  }
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({
    required this.data,
    required this.feed,
    required this.payment,
    required this.transactions,
    required this.accounts,
    required this.allAccounts,
    required this.currency,
    required this.now,
    required this.timeZone,
    required this.header,
    required this.offline,
  });

  final UserData data;
  final FeedView feed;
  final PaymentView payment;

  /// All of this device.
  final List<AccountTransaction> transactions;
  final List<Account> accounts;

  /// With the archived ones.
  final List<Account> allAccounts;

  /// The primary one.
  final Currency currency;

  /// On the clocks of [timeZone].
  final DateTime now;
  final String timeZone;
  final Widget header;
  final Widget? offline;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  /// The id of the transaction that the user has chosen.
  String? _chosen;

  PaymentView get payment => widget.payment;

  Command Function(CommandId id) _to(
    PaymentMark mark, {
    String? transactionId,
  }) =>
      (id) => MarkPayment(
        id,
        itemId: payment.itemId,
        occurrence: payment.occurrence,
        mark: mark,
        transactionId: transactionId,
      );

  /// Also when only the answer was lost, or another device was faster.
  bool _isApplied(Command command) =>
      command is MarkPayment &&
      command.mark == payment.mark &&
      (command.transactionId ?? payment.transactionId) == payment.transactionId;

  Future<void> _handleChoose(
    List<AccountTransaction> paying,
    String? selected,
  ) async {
    final texts = AppLocalizations.of(context);
    final byId = {
      for (final transaction in paying)
        transaction.id: (
          text: expenseText(
            context,
            transaction,
            widget.accounts,
            now: widget.now,
            timeZone: widget.timeZone,
          ),
          amount: moneyText(context, Money(transaction.minor, widget.currency)),
        ),
    };
    String note(String id) => '${byId[id]!.amount} · ${byId[id]!.text.note}';

    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (_) => ChoiceScreen(
          title: texts.paymentWhich,
          values: [...byId.keys],
          selected: selected,
          labelOf: (id) => byId[id]!.text.name,
          noteOf: (_, id) => note(id),
          searchOf: (id) => '${byId[id]!.text.name} ${note(id)}',
        ),
      ),
    );

    if (chosen != null && mounted) setState(() => _chosen = chosen);
  }

  void _handleAmount() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OneOffScreen(
        data: widget.data,
        currency: widget.currency,
        timeZone: widget.timeZone,
        itemId: payment.itemId,
        occurrence: payment.occurrence,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final _PaymentForm(:data, :feed, :transactions, :header, :offline) = widget;
    final PaymentView(:itemId, :occurrence, :amount, :mark, :transactionId) =
        payment;
    final isAhead = isOfNextPeriod(payment, feed);
    final isUnpaid = mark == PaymentMark.unpaid;
    AccountTransaction? find(List<AccountTransaction> all, String? id) =>
        all.where((transaction) => transaction.id == id).firstOrNull;

    final paying = payingOf(transactions, widget.accounts);
    final match = matchOf(feed, itemId, occurrence);
    final expense = find(paying, _chosen) ?? find(paying, match);
    final paidWith = isUnpaid ? null : find(transactions, transactionId);
    final payer = archivedPayer(paidWith, feed, widget.allAccounts);

    final (label, command) = switch (mark) {
      PaymentMark.unpaid when expense != null => (
        texts.paymentPaidWith,
        _to(PaymentMark.paid, transactionId: expense.id),
      ),
      PaymentMark.unpaid => (
        isAhead ? texts.paymentMarkPaidAhead : texts.paymentMarkPaid,
        _to(PaymentMark.paid),
      ),
      PaymentMark.skipped => (texts.paymentBringBack, _to(PaymentMark.unpaid)),
      PaymentMark.paid ||
      PaymentMark.outside => (texts.paymentMarkUnpaid, _to(PaymentMark.unpaid)),
    };

    return CommandForm(
      data: data,
      command: payer == null ? command : null,
      missing: payer == null ? null : texts.paidArchived,
      isApplied: _isApplied,
      header: (_) => header,
      label: label,
      runningLabel: texts.saving,
      others: [
        if (isUnpaid && expense != null)
          (
            label: texts.paymentPaidWithout,
            command: _to(PaymentMark.paid),
            isFilled: true,
          ),
        // One of the next period can only be paid.
        if (isUnpaid && !isAhead)
          (
            label: texts.paymentSkip,
            command: _to(PaymentMark.skipped),
            isFilled: false,
          ),
      ],
      finalRefusal: (error) => switch (error.code) {
        DomainErrorCode.closedPeriodsNotRewritten ||
        DomainErrorCode.notFound ||
        DomainErrorCode.invalidPayload => WarningBlock(
          tone: Tone.bad,
          title: texts.paymentChanged,
          text: texts.paymentChangedText,
        ),
        _ => null,
      },
      secondary: isUnpaid && !isAhead
          ? ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied ? null : _handleAmount,
              child: Text(texts.oneOffAmount),
            )
          : null,
      builder: (_, _) => [
        ?offline,
        _State(
          label: paymentStateText(texts, mark, isAhead: isAhead && !isUnpaid),
          amount: amount,
        ),
        if (isUnpaid && paying.isNotEmpty)
          _Expense(
            title: texts.paymentWhich,
            expense: expense == null
                ? null
                : _expense(expense, looksRight: expense.id == match),
            choose: expense != null && paying.length == 1
                ? null
                : (
                    label: expense == null
                        ? texts.paymentChoose
                        : texts.paymentChooseOther,
                    onPressed: () => _handleChoose(paying, expense?.id),
                  ),
          ),
        if (paidWith != null)
          _Expense(title: texts.paymentPaidWith, expense: _expense(paidWith)),
        if (payer != null)
          RestoreFirst(data: data, account: payer, isOffline: offline != null),
        ?_note(context, isAhead: isAhead, isLinkShown: paidWith != null),
      ],
    );
  }

  PaymentExpense _expense(
    AccountTransaction transaction, {
    bool looksRight = false,
  }) => PaymentExpense(
    transaction: transaction,
    accounts: widget.allAccounts,
    currency: widget.currency,
    now: widget.now,
    timeZone: widget.timeZone,
    looksRight: looksRight,
  );

  /// What the mark means for the numbers.
  Widget? _note(
    BuildContext context, {
    required bool isAhead,
    required bool isLinkShown,
  }) {
    final texts = AppLocalizations.of(context);
    final PaymentView(:mark, :transactionId) = payment;
    final next = _next;
    final (title, text) = switch (mark) {
      _ when isAhead => (
        texts.paymentNextPeriod,
        mark == PaymentMark.unpaid ? texts.paymentNextPeriodText : null,
      ),
      PaymentMark.unpaid => (null, null),
      PaymentMark.skipped => (
        texts.paymentNotCounted,
        next == null
            ? texts.paymentPlanSame
            : texts.paymentNext(
                dayText(context, next, today: dayOf(widget.now)),
              ),
      ),
      PaymentMark.paid || PaymentMark.outside => (
        texts.paymentSettled,
        transactionId == null || isLinkShown ? null : texts.paymentLinked,
      ),
    };

    return title == null
        ? null
        : WarningBlock(
            tone: Tone.info,
            icon: Icons.flag_outlined,
            title: title,
            text: text,
          );
  }

  /// The date of the same item that the forecast has first.
  LocalDate? get _next => [
    for (final PayoutView(:deductions) in widget.feed.payouts)
      for (final PayoutDeduction(:kind, :items) in deductions)
        if (kind == PayoutDeductionKind.payments)
          for (final CanSpendItem(:id, :occurrence) in items)
            if (id == payment.itemId) ?occurrence,
  ].firstOrNull;
}

/// The main number of the screen.
class _State extends StatelessWidget {
  const _State({required this.label, required this.amount});

  final String label;
  final Money amount;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: textTheme.bodyLarge),
              MainNumber(amount: amount, style: textTheme.displayMedium),
            ],
          ),
        );
      },
    ),
  );
}

/// The transaction of the payment.
class _Expense extends StatelessWidget {
  const _Expense({required this.title, required this.expense, this.choose});

  final String title;

  /// Null: nothing looks right.
  final PaymentExpense? expense;
  final ({String label, VoidCallback onPressed})? choose;

  @override
  Widget build(BuildContext context) => AppCard(
    hasRows: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        for (final child in [
          Semantics(
            header: true,
            child: WholeWords(
              title,
              style: Theme.of(context).textTheme.titleMedium!,
            ),
          ),
          ?expense,
        ])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: child,
          ),
        // In line with them.
        if (choose case (:final label, :final onPressed)?)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: Locked.of(context) ? null : onPressed,
              child: Text(label),
            ),
          ),
      ],
    ),
  );
}
