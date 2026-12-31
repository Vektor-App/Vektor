import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../history/transaction_text.dart';
import '../ledger/ledger_builder.dart';
import '../ledger/ledger_text.dart';
import '../money_text.dart';
import '../pairs/pair_text.dart';
import '../seen_whole.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'review_card.dart';

/// The line in the place of a [ReviewCard]: what the transaction is now.
class DecidedCard extends StatelessWidget {
  const DecidedCard({
    required this.transaction,
    required this.currency,
    required this.choice,
    required this.isLast,
    required this.isRunning,
    required this.onUndo,
    required this.today,
    this.showsCode = false,
    this.transfer,
    this.what,
    this.byReserve,
    this.recoveryDate,
    this.onTakeSaved,
    this.debt,
    this.isDebtOff = false,
    this.isExchangeOff = false,
    this.linked,
    this.isSharedOff = false,
    this.refusal,
    super.key,
  });

  final AccountTransaction transaction;

  /// Of the account.
  final Currency currency;

  /// Of the [currency], see `Settings.showsCode`.
  final bool showsCode;

  /// Of the user. What the transaction is can be another decision, made before.
  final Assignment choice;

  /// Decided last: it is scrolled to.
  final bool isLast;

  /// The "Undo" of this card is on its way.
  final bool isRunning;

  /// Null: not now.
  final VoidCallback? onUndo;

  /// Of the user.
  final LocalDate today;

  /// The one that it is a side of.
  final Transfer? transfer;

  /// The name of the savings pot that it was paid from, of the only one that it
  /// was set aside in, of the event or of the payment.
  final String? what;

  /// What the line for people did not cover.
  final Money? byReserve;

  /// When the cushion that it was paid from is full again.
  final LocalDate? recoveryDate;

  /// Takes the money for it out of the savings. Null: there is none.
  final VoidCallback? onTakeSaved;

  /// The one that it is for. Null: it is for something else.
  final LinkedDebt? debt;

  /// It is for a debt, and the module of debts is off: it stays so.
  final bool isDebtOff;

  /// The same with an exchange and the module of the second currency.
  final bool isExchangeOff;

  /// The record of a shared ledger that it is for. Null: it is for something
  /// else.
  final LinkedRecord? linked;

  /// It is for one, and the module of the shared expenses is off.
  final bool isSharedOff;

  /// Why the last "Undo" was refused.
  final Widget? refusal;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = signedText(
      context,
      Money(transaction.minor, currency),
      showsCode: showsCode,
    );
    final purpose = transfer?.assignment;
    final now =
        purpose ??
        transaction.assignment ??
        (transaction.isTransfer ? const OwnTransfer() : null);
    final title = now.runtimeType != choice.runtimeType
        ? null
        : switch (now) {
            Everyday() => texts.reviewDoneEveryday(amount),
            LargeOther() => texts.reviewDoneLarge(amount),
            OtherIncome() => texts.reviewDoneIncome(amount),
            OwnTransfer() => texts.reviewDoneTransfer(amount),
            FromGoal() || FromCushion() => texts.reviewDoneSaved(amount, what!),
            ToSavings() when what != null => texts.reviewDoneSetAside(
              amount,
              what!,
            ),
            EventSpend() || PaymentPaid() => texts.reviewDoneAs(amount, what!),
            Debt() when debt != null => texts.reviewDoneAs(
              amount,
              debtKindText(texts, debt!.record.kind).toLowerCase(),
            ),
            _ => texts.reviewDoneAs(
              amount,
              purposeText(texts, transaction, now),
            ),
          };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenCards,
      children: [
        ?refusal,
        SeenWhole(
          hasMessage: isLast,
          child: Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: title == null ? Tone.info : Tone.ok,
              title: title ?? texts.reviewDoneBefore(amount),
              text: title == null
                  ? transactionKindText(texts, transaction, purpose: purpose)
                  : switch ((recoveryDate, byReserve)) {
                      (final day?, _) => texts.potRecovery(
                        dayText(context, day, today: today),
                      ),
                      (_, final byReserve?) when byReserve.minor > 0 =>
                        texts.assignFromReserve(moneyText(context, byReserve)),
                      _ when what != null => switch (now) {
                        ToSavings(from: MoneyOrigin.own) => texts.originOwn,
                        ToSavings(from: MoneyOrigin.outside) =>
                          texts.originOutside,
                        _ => null,
                      },
                      _ when isDebtOff => texts.debtModuleOff,
                      _ when isExchangeOff => texts.exchangeModuleOff,
                      _ when now is Exchange => texts.exchangeUndoSplits,
                      _ when debt != null => texts.debtUndoDeletes(
                        debt!.person.name,
                      ),
                      _ when isSharedOff => texts.ledgerModuleOff,
                      _ when linked != null => _undoShared(texts, linked!),
                      _ => null,
                    },
              actions: [
                if (!isDebtOff &&
                    !isExchangeOff &&
                    !isSharedOff &&
                    linked?.pair.status != PairStatus.broken &&
                    (canUndoReview(transaction, transfer) || isTaken(purpose)))
                  TextButton(
                    onPressed: onUndo,
                    child: Text(
                      isRunning ? texts.planUndoRunning : texts.undo,
                      semanticsLabel: '${texts.undo}, $amount',
                    ),
                  ),
                if (onTakeSaved != null && transaction.assignment is LargeOther)
                  TextButton(
                    onPressed: onTakeSaved,
                    child: Text(
                      texts.reviewTakeSaved,
                      semanticsLabel: '${texts.reviewTakeSaved}, $amount',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  static String _undoShared(AppLocalizations texts, LinkedRecord linked) {
    final name = partnerText(texts, linked.pair);

    return linked.pair.status == PairStatus.broken
        ? brokenPurposeText(texts, linked.pair)
        : switch (linked.follows) {
            true => texts.ledgerUndoDeletes(name),
            false => texts.ledgerUndoKeeps(name),
            null => texts.ledgerMayFollow,
          };
  }
}

/// The rule of `Unassign` for what was in the queue. What was taken from the
/// savings and what a rule has set aside have their own ways back.
bool canUndoReview(AccountTransaction transaction, Transfer? transfer) =>
    !(transfer?.isByRule ?? false) &&
    switch (transfer?.assignment ?? transaction.assignment) {
      Everyday() ||
      PeopleUnexpected() ||
      LargeOther() ||
      EventSpend() ||
      PaymentPaid() ||
      OwnTransfer() ||
      ToSavings() ||
      OtherIncome() ||
      Debt() ||
      Shared() ||
      Settlement() ||
      Exchange() => true,
      _ => false,
    };
