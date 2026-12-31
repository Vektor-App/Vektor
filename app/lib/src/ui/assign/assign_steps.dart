import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/transfer.dart';
import '../debts/debt_form_screen.dart';
import '../exchange/assign_exchange_screen.dart';
import '../ledger/record_form_screen.dart';
import '../money_text.dart';
import '../payment/payment_text.dart';
import '../payout/payout_card.dart';
import '../plan/plan_item_name.dart';
import '../savings/open_split.dart';
import '../savings/savings_text.dart';
import '../savings/split_screen.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'assign_parts.dart';
import 'assign_subject.dart';
import 'own_transfer_screen.dart';
import 'spend_screen.dart';
import 'which_screen.dart';

/// Each asks for the rest of one answer and gives what is saved, null when
/// nothing is.
typedef AssignStep = Future<Assignment?> Function(
  BuildContext context,
  AssignSubject subject,
);

Future<Assignment?> openWhichEvent(
  BuildContext context,
  AssignSubject subject,
) {
  final texts = AppLocalizations.of(context);
  final events = subject.events;
  Money plannedOf(EventOption option) =>
      subject.shown.feed?.canSpend.terms
          .where((term) => term.kind == CanSpendTermKind.events)
          .expand((term) => term.items)
          .where(
            (item) =>
                item.id == option.itemId && item.occurrence == option.date,
          )
          .firstOrNull
          ?.planned ??
      option.event.amount;

  return _openWhich(
    context,
    subject,
    title: texts.assignWhichEvent,
    subtitle: texts.eventKind,
    options: [
      for (final option in events)
        (
          assignment: EventSpend(option.itemId),
          name: option.event.name,
          note: amountAndDay(context, subject, plannedOf(option), option.date),
          effect: WarningBlock(
            tone: Tone.info,
            icon: Icons.flag_outlined,
            title: texts.assignEventEffect(
              moneyText(context, plannedOf(option)),
              moneyText(context, subject.spentOn(option) + subject.amount),
            ),
          ),
        ),
    ],
    isCurrent: (assignment) => switch ((assignment, subject.purpose)) {
      (EventSpend(:final itemId), EventSpend(itemId: final was)) =>
        itemId == was,
      _ => false,
    },
  );
}

Future<Assignment?> openWhichPayment(
  BuildContext context,
  AssignSubject subject,
) {
  final texts = AppLocalizations.of(context);
  final payments = subject.payments;
  final marked = subject.markedPayments;
  final feed = subject.shown.feed;
  final id = subject.transaction.id;

  return _openWhich(
    context,
    subject,
    title: texts.assignWhichPayment,
    subtitle: texts.paymentKind,
    options: [
      for (final PaymentView(:itemId, :occurrence, :amount, :transactionId)
          in payments)
        (
          assignment: PaymentPaid(itemId, occurrence),
          name:
              paymentOn(subject.items, itemId, occurrence)?.name ??
              texts.paymentKind,
          note: amountAndDay(context, subject, amount, occurrence),
          effect: transactionId == id
              ? null
              : WarningBlock(
                  tone: Tone.info,
                  icon: Icons.flag_outlined,
                  title: texts.assignPaid,
                  text: texts.assignPaidText,
                ),
        ),
    ],
    isCurrent: (assignment) =>
        assignment is PaymentPaid &&
        payments.any(
          (payment) =>
              payment.transactionId == id &&
              payment.itemId == assignment.itemId &&
              payment.occurrence == assignment.occurrence,
        ),
    isLikely: (assignment) =>
        assignment is PaymentPaid &&
        feed != null &&
        matchOf(feed, assignment.itemId, assignment.occurrence) == id,
    hidden: marked.isEmpty
        ? null
        : WarningBlock(
            tone: Tone.info,
            title: payments.isEmpty
                ? texts.assignPaymentsMarked
                : texts.assignPaymentsHidden,
            text: [
              for (final PaymentView(:itemId, :occurrence, :mark) in marked)
                texts.assignPaymentHidden(
                  paymentOn(subject.items, itemId, occurrence)?.name ??
                      texts.paymentKind,
                  (mark == PaymentMark.paid
                          ? texts.assignPaidElse
                          : paymentStateText(texts, mark, isAhead: false))
                      .toLowerCase(),
                ),
              texts.assignPaymentsHiddenText,
            ].join('\n'),
          ),
  );
}

/// The only option is chosen already, unless there are [hidden] ones.
Future<Assignment?> _openWhich(
  BuildContext context,
  AssignSubject subject, {
  required String title,
  required String subtitle,
  required List<WhichOption> options,
  required bool Function(Assignment assignment) isCurrent,
  bool Function(Assignment assignment)? isLikely,
  Widget? hidden,
}) {
  int? find(bool Function(Assignment assignment) isIt) {
    final index = options.indexWhere((option) => isIt(option.assignment));

    return index < 0 ? null : index;
  }

  final current = find(isCurrent);

  return Navigator.of(context).push(
    MaterialPageRoute<Assignment>(
      builder: (_) => WhichScreen(
        subject: subject,
        title: title,
        subtitle: subtitle,
        options: options,
        current: current,
        selected:
            current ??
            (options.length == 1 && hidden == null
                ? 0
                : find(isLikely ?? (_) => false)),
        hidden: hidden,
      ),
    ),
  );
}

Future<Assignment?> openOwnTransfer(
  BuildContext context,
  AssignSubject subject,
) => Navigator.of(context).push(
  MaterialPageRoute<Assignment>(
    builder: (_) => OwnTransferScreen(subject: subject),
  ),
);

/// Whom the money was lent to or came back from (UC-20).
Future<Assignment?> openDebt(
  BuildContext context,
  AssignSubject subject,
) async {
  final AssignSubject(:data, :currency, :timeZone, :purpose) = subject;
  final navigator = Navigator.of(context);
  final record = purpose is! Debt
      ? null
      : (await data.debtRecords.first)
            .where((record) => record.id == purpose.recordId)
            .firstOrNull;
  final isSaved = await navigator.push(
    MaterialPageRoute<bool>(
      builder: (_) => DebtFormScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        subject: subject,
        record: record,
      ),
    ),
  );

  return isSaved == true ? _savedOr(subject, const Debt('')) : null;
}

/// A purchase for both joint payers (UC-23).
Future<Assignment?> openShared(BuildContext context, AssignSubject subject) =>
    _openRecord(context, subject, const Shared(''));

/// Money that one of two joint payers gave the other (UC-23).
Future<Assignment?> openSettlement(
  BuildContext context,
  AssignSubject subject,
) => _openRecord(context, subject, const Settlement(''));

Future<Assignment?> _openRecord<T extends Assignment>(
  BuildContext context,
  AssignSubject subject,
  T chosen,
) async {
  final AssignSubject(:data, :currency, :timeZone, :purpose, :linked) = subject;
  // Its own record is corrected, to that of the other one it is only linked.
  final record = purpose is T && (linked?.follows ?? false)
      ? linked!.record
      : null;
  final isSaved = await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => RecordFormScreen(
        data: data,
        currency: currency,
        timeZone: timeZone,
        isSettlement: chosen is Settlement,
        record: record,
        subject: record == null ? subject : null,
      ),
    ),
  );

  return isSaved == true ? _savedOr(subject, chosen) : null;
}

/// What the other side of an exchange was (UC-21).
Future<Assignment?> openExchange(
  BuildContext context,
  AssignSubject subject,
) async {
  final isSaved = await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => AssignExchangeScreen(subject: subject),
    ),
  );

  return isSaved == true ? _savedOr(subject, const Exchange('')) : null;
}

/// The dialog of the payout, with this inflow.
Future<Assignment?> openPayout(
  BuildContext context,
  AssignSubject subject,
) async {
  final AssignSubject(:data, :currency, :timeZone, :transaction, :shown) =
      subject;
  await openConfirmPayout(
    context,
    data: data,
    currency: currency,
    timeZone: timeZone,
    expected: subject.payout!,
    today: dayOf(shown.now),
    inflow: transaction,
  );

  final assignment = await _savedPurpose(subject);

  return assignment is Payout ? assignment : null;
}

/// As the server has recorded it.
Future<Assignment?> _savedPurpose(AssignSubject subject) async =>
    (await subject.data.transactions.first)
        .where((other) => other.id == subject.transaction.id)
        .firstOrNull
        ?.assignment;

/// The [chosen] one when another device was first with the queue, which then says
/// that the transaction was reviewed before.
Future<Assignment?> _savedOr<T extends Assignment>(
  AssignSubject subject,
  T chosen,
) async {
  final saved = await _savedPurpose(subject);

  return subject.itemId != null && saved is! T ? chosen : saved;
}

/// The other side is not known, but its account [other] is.
Future<Assignment?> openAloneSplit(
  BuildContext context,
  AssignSubject subject,
  Account other,
) => _openSplit(
  context,
  subject,
  fromName: subject.isExpense ? subject.account!.name : other.name,
  to: subject.isExpense ? other : subject.account!,
  // A deposit from it. The server knows where an expense went to.
  fromId: subject.isExpense ? null : other.id,
);

/// Nothing is known about the other side, so it is asked where the money is from.
Future<Assignment?> openInflowSplit(
  BuildContext context,
  AssignSubject subject,
) => _openSplit(context, subject, fromName: null, to: subject.account!);

/// Of a transfer with both sides.
Future<Assignment?> openWholeSplit(
  BuildContext context,
  AssignSubject subject,
) => _openSplit(
  context,
  subject,
  fromName: accountName(
    AppLocalizations.of(context),
    subject.shown.allAccounts,
    subject.debitAccountId!,
  ),
  to: subject.shown.accounts.firstWhere(
    (account) => account.id == subject.creditAccountId,
  ),
);

Future<Assignment?> _openSplit(
  BuildContext context,
  AssignSubject subject, {
  required String? fromName,
  required Account to,
  String? fromId,
}) async {
  final AssignSubject(
    :data,
    :timeZone,
    :amount,
    :transaction,
    :transfer,
    :savings,
    :shown,
  ) = subject;
  final isSaved = await Navigator.of(context).push(
    MaterialPageRoute<bool>(
      builder: (_) => SplitScreen(
        data: data,
        timeZone: timeZone,
        amount: amount,
        fromName: fromName,
        toId: to.id,
        toName: to.name,
        day: transaction.occurredOn,
        savings: savings,
        splits: switch (subject.purpose) {
          ToSavings(:final splits) => {
            for (final split in splits) split.target: split.amount,
          },
          _ => proposeSplit(amount, subject.potsOn(to.id)),
        },
        asksOrigin: fromName == null,
        origin: transfer == null ? null : originOf(transfer),
        isOfOpenPeriod: isOfOpenPeriod(shown.feed!, transaction.occurredOn),
        command: (id, assignment) => subject.command(
          id,
          fromId != null && assignment is ToSavings
              ? ToSavings(assignment.splits, from: MoneyOrigin.own)
              : assignment,
          otherAccountId: fromId,
        ),
      ),
    ),
  );
  if (isSaved != true) return null;

  return transferOf(await data.transfers.first, transaction)?.assignment ??
      const OwnTransfer();
}

/// The other side is not known, but its account [other] is.
Future<Assignment?> openAloneSpend(
  BuildContext context,
  AssignSubject subject,
  Account other,
) => _openSpend(
  context,
  subject,
  fromId: subject.isExpense ? subject.transaction.accountId : other.id,
);

/// The account that the money left is known.
Future<Assignment?> openWholeSpend(
  BuildContext context,
  AssignSubject subject,
) => _openSpend(context, subject, fromId: subject.debitAccountId!);

Future<Assignment?> _openSpend(
  BuildContext context,
  AssignSubject subject, {
  required String fromId,
}) {
  final AssignSubject(
    :data,
    :currency,
    :timeZone,
    :transaction,
    :otherSide,
    :shown,
    :purpose,
    :itemId,
  ) = subject;

  return openSpend(
    context,
    data: data,
    currency: currency,
    timeZone: timeZone,
    // The money is taken by the side that left.
    debit: subject.isExpense ? transaction : otherSide ?? transaction,
    fromId: fromId,
    name: subjectName(AppLocalizations.of(context), subject),
    shown: shown,
    assignment: purpose,
    isReview: itemId != null,
  );
}
