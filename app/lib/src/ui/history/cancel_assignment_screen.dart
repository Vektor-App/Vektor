import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Split;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../../local/settings.dart';
import '../../local/user_data.dart';
import '../accounts/restore_first.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../entry/closed_period.dart';
import '../exchange/exchange_builder.dart';
import '../exchange/exchange_text.dart';
import '../feed/feed_notes.dart';
import '../ledger/ledger_text.dart';
import '../module_off_block.dart';
import '../money_text.dart';
import '../payout/payout_data_builder.dart';
import '../savings/pot_screen.dart';
import '../savings/savings_text.dart';
import '../savings/savings_used.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'balance_effect.dart';
import 'correction_effect.dart';
import 'transaction_gone.dart';
import 'transaction_summary.dart';
import 'transaction_text.dart';

/// Asks before the [transaction] is not for [assignment] any more, with what
/// that changes. Closes with what has changed, for the screen under it.
class CancelAssignmentScreen extends StatefulWidget {
  const CancelAssignmentScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transaction,
    required this.assignment,
    super.key,
  });

  final UserData data;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final AccountTransaction transaction;

  /// Of its transfer, else its own.
  final Assignment assignment;

  @override
  State<CancelAssignmentScreen> createState() => _CancelAssignmentScreenState();
}

class _CancelAssignmentScreenState extends State<CancelAssignmentScreen> {
  /// What the screen has shown when the command was sent. The answer comes after
  /// the new data.
  PayoutData? _sent;

  /// The answer to it can be lost.
  var _wasSent = false;

  Future<void> _send(Command command, PayoutData shown) async {
    _sent = shown;
    _wasSent = true;

    try {
      await widget.data.submit(command);
    } on Exception {
      if (mounted) setState(() => _sent = null);
      rethrow;
    }
  }

  /// Whether nothing changes yet: the account is in the archive, and what is
  /// said about its expenses counts when it is back.
  bool _isLater(PayoutData data) =>
      (widget.assignment is EventSpend ||
          widget.assignment is PeopleUnexpected) &&
      !data.shown.accounts.any(
        (account) => account.id == widget.transaction.accountId,
      );

  /// By this screen, for the one under it.
  String _whatChanged(BuildContext context, PayoutData data) {
    final texts = AppLocalizations.of(context);
    final PayoutData(:items) = data;
    final assignment = widget.assignment;
    if (_isLater(data)) return '${texts.assignArchived}.';

    return [
      if (assignment case ToSavings(:final splits))
        for (final Split(:target, :amount) in splits)
          texts.cancelledSaved(
            moneyText(context, amount),
            targetName(texts, items, target),
          ),
      ?switch (assignment) {
        PaymentPaid(:final itemId) => texts.cancelledPayment(
          potName(texts, items, itemId),
        ),
        EventSpend(:final itemId) => texts.cancelledEvent(
          potName(texts, items, itemId),
        ),
        PeopleUnexpected() => texts.cancelledPeople,
        Debt() => texts.cancelledDebt,
        Exchange() => texts.cancelledExchange,
        Shared() || Settlement() => switch (data.ledger
            .recordFor(assignment)
            ?.follows) {
          true => texts.ledgerCancelledGone,
          false => texts.ledgerCancelledStays,
          null => texts.ledgerMayFollow,
        },
        _ => null,
      },
    ].join(' ');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.settings,
    builder: (_, settings) => StreamBuilder(
      stream: widget.data.allAccounts,
      builder: (_, accounts) => PayoutDataBuilder(
        data: widget.data,
        timeZone: widget.timeZone,
        builder: (context, live) =>
            _build(context, settings.data, _sent ?? live, accounts.data),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    Settings? settings,
    PayoutData? data,
    List<Account>? all,
  ) {
    final texts = AppLocalizations.of(context);
    final CancelAssignmentScreen(:currency, :timeZone, :assignment) = widget;

    if (settings == null || data == null) {
      return ScreenLayout(
        header: BackHeader(title: texts.assignCancelTitle),
        children: [AppCard(child: Text(texts.devicesLoading))],
      );
    }

    final PayoutData(:shown, :transactions, :transfers) = data;
    // Its account is in the second currency, and the module is off.
    final isHidden = settings.hides(currency);
    final transaction = isHidden
        ? widget.transaction
        : transactions
              .where((other) => other.id == widget.transaction.id)
              .firstOrNull;
    if (transaction == null) {
      return TransactionGone(title: texts.assignCancelTitle);
    }

    final now =
        transferOf(transfers, transaction)?.assignment ??
        transaction.assignment;
    if (!isHidden &&
        jsonEncode(now?.toJson()) != jsonEncode(assignment.toJson())) {
      final isCancelled = _wasSent && (now == null || now is OwnTransfer);
      final changed = _whatChanged(context, data);

      return ScreenLayout(
        header: BackHeader(
          title: texts.assignCancelTitle,
          onBack: isCancelled ? () => Navigator.of(context).pop(changed) : null,
        ),
        children: [
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.info,
              title: isCancelled
                  ? texts.assignCancelled
                  : texts.assignCancelChanged,
              text: isCancelled ? changed : texts.assignCancelChangedText,
            ),
          ),
        ],
      );
    }

    final accounts = all ?? shown.accounts;
    final otherSide = transaction.otherSideIn(transactions);
    final sides = [transaction, ?otherSide];
    final isLater = _isLater(data);
    final effect = isLater
        ? const CorrectionEffect()
        : correctionEffect(
            context,
            data,
            currency: currency,
            timeZone: timeZone,
            transaction: transaction,
            otherSide: otherSide,
            purpose: assignment,
            to: null,
          );
    final isUsed = effect.used.isNotEmpty;
    final isPaid = hasPaidClosed(data, assignment);
    final payer = archivedPayer(transaction, shown.feed, accounts);
    final isDebtOff = assignment is Debt && !data.debts.isOn;
    final isExchange = assignment is Exchange;
    final isExchangeOff = isExchange && !settings.hasSecondCurrency;
    final isShared = assignment.sharedRecordId != null;
    final isSharedOff = isShared && !data.ledger.isOn;
    final isOff = isDebtOff || isExchangeOff || isSharedOff || isHidden;
    final brokenWith = !isShared || isOff
        ? null
        : switch (data.ledger.linkedTo(assignment)?.pair) {
            final pair? when pair.status == PairStatus.active => null,
            final pair => pair,
          };
    // The module is on, and that side waits as a possible duplicate.
    final isSideHidden = isExchange && !isOff && otherSide == null;
    final summary = TransactionSummary(
      transaction: transaction,
      accountName: accountName(texts, accounts, transaction.accountId),
      otherAccount: otherAccountName(transaction, sides, accounts),
      purpose: assignment,
      currency: currency,
      showsCode: settings.showsCode(currency, assignment),
      now: shown.now,
      timeZone: timeZone,
    );

    return CommandForm(
      data: widget.data,
      command:
          isUsed ||
              isPaid ||
              payer != null ||
              isSideHidden ||
              brokenWith != null
          ? null
          : (id) => Unassign(
              id,
              transactionId: transaction.id,
              assignment: assignment,
            ),
      missing: isOff
          ? texts.moduleOff(
              isDebtOff
                  ? texts.debts
                  : isSharedOff
                  ? texts.sharedExpenses
                  : texts.secondCurrency,
            )
          : isUsed
          ? texts.savingsUsedFirst
          : isPaid
          ? texts.assignClosed
          : payer != null
          ? texts.paidArchived
          : isSideHidden
          ? texts.transferLocked
          : brokenWith != null
          ? texts.ledgerWhomGone
          : null,
      moduleOff: !isOff
          ? null
          : [
              if (shown.offlineSince != null) OfflineMark(shown: shown),
              if (isHidden)
                SecondCurrencyOff(data: widget.data)
              else ...[
                summary,
                ModuleOffBlock(
                  data: widget.data,
                  title: isDebtOff
                      ? texts.debtModuleOff
                      : isSharedOff
                      ? texts.ledgerModuleOff
                      : texts.exchangeModuleOff,
                ),
              ],
            ],
      send: (command) => _send(command, data),
      header: (_) => BackHeader(title: texts.assignCancelTitle),
      label: texts.byRuleUndo,
      runningLabel: texts.saving,
      finalRefusal: (error) =>
          unassignRefusal(context, widget.data, shown.feed?.savings, error),
      onDone: () => Navigator.of(context).pop(_whatChanged(context, data)),
      secondary: ({required mayBeApplied}) => TextButton(
        onPressed: mayBeApplied ? null : () => Navigator.of(context).pop(),
        child: Text(texts.withdrawalLeave),
      ),
      builder: (_, _) => [
        if (shown.offlineSince != null) OfflineMark(shown: shown),
        summary,
        if (isUsed)
          SavingsUsedBlock(
            data: widget.data,
            ids: effect.used,
            savings: shown.feed?.savings,
            onOpen: (itemId) => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PotScreen(
                  data: widget.data,
                  currency: currency,
                  timeZone: timeZone,
                  itemId: itemId,
                ),
              ),
            ),
          )
        else if (isPaid)
          WarningBlock(
            tone: Tone.bad,
            title: texts.assignClosed,
            text: texts.assignClosedText,
          )
        else if (payer != null)
          RestoreFirst(
            data: widget.data,
            account: payer,
            isOffline: shown.offlineSince != null,
          )
        else if (isSideHidden)
          ExchangeSideHidden(data: widget.data)
        else if (brokenWith != null)
          WarningBlock(
            tone: Tone.bad,
            title: brokenPurposeText(texts, brokenWith),
            text: texts.pairBrokenText,
          )
        else
          CardGroup(
            children: [
              BalanceEffect(
                shown: shown,
                timeZone: timeZone,
                was: const [],
                becomes: const [],
                effect: effect,
              ),
              if (isLater)
                WarningBlock(tone: Tone.info, title: texts.assignArchived),
              if (effect.correctsReserve)
                const ClosedPeriodNote(correctsReserve: true),
              Text(
                isExchange
                    ? texts.exchangeUndoText
                    : otherSide == null
                    ? texts.assignCancelStays
                    : texts.assignCancelTransfer,
              ),
            ],
          ),
      ],
    );
  }
}

/// Why the purpose of a transaction stays. Null: another try can help.
Widget? unassignRefusal(
  BuildContext context,
  UserData data,
  List<SavingsView>? savings,
  DomainError error,
) {
  final texts = AppLocalizations.of(context);

  return switch (error.code) {
    DomainErrorCode.savingsUsed => SavingsUsedBlock(
      data: data,
      ids: error.params['list'],
      savings: savings,
    ),
    DomainErrorCode.closedPeriodsNotRewritten => Semantics(
      liveRegion: true,
      child: WarningBlock(
        tone: Tone.bad,
        title: texts.assignClosed,
        text: texts.assignClosedText,
      ),
    ),
    _ => null,
  };
}
