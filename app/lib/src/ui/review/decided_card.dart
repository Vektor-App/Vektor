import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/transfer.dart';
import '../day_text.dart';
import '../history/transaction_text.dart';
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
    this.purpose,
    this.savedIn,
    this.recoveryDate,
    this.onTakeSaved,
    this.refusal,
    super.key,
  });

  final AccountTransaction transaction;

  /// Of the account.
  final Currency currency;

  /// Of the user. What the transaction is can be another decision, made before.
  final ReviewChoice choice;

  /// Decided last: it is scrolled to.
  final bool isLast;

  /// The "Undo" of this card is on its way.
  final bool isRunning;

  /// Null: not now.
  final VoidCallback? onUndo;

  /// Of the user.
  final LocalDate today;

  /// Of its transfer.
  final Assignment? purpose;

  /// The name of the savings pot that it was paid from.
  final String? savedIn;

  /// When the cushion that it was paid from is full again.
  final LocalDate? recoveryDate;

  /// Takes the money for it out of the savings. Null: there is none.
  final VoidCallback? onTakeSaved;

  /// Why the last "Undo" was refused.
  final Widget? refusal;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final amount = signedText(context, Money(transaction.minor, currency));
    final title = switch ((choice, transaction.assignment)) {
      (ReviewChoice.everyday, Everyday()) => texts.reviewDoneEveryday(amount),
      (ReviewChoice.keep, LargeOther()) => texts.reviewDoneLarge(amount),
      (ReviewChoice.keep, OtherIncome()) => texts.reviewDoneIncome(amount),
      (ReviewChoice.savings, _) when savedIn != null => texts.reviewDoneSaved(
        amount,
        savedIn!,
      ),
      (ReviewChoice.keep, null)
          when transaction.isTransfer && !isTaken(purpose) =>
        texts.reviewDoneTransfer(amount),
      _ => null,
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
                  : switch (recoveryDate) {
                      null => null,
                      final day => texts.potRecovery(
                        dayText(context, day, today: today),
                      ),
                    },
              actions: [
                if (canUndoReview(transaction) || isTaken(purpose))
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
}

/// The rule of `Unassign` for what was in the queue.
bool canUndoReview(AccountTransaction transaction) =>
    !transaction.isTransfer &&
    !transaction.isMerged &&
    switch (transaction.assignment) {
      Everyday() || LargeOther() || OtherIncome() => true,
      _ => false,
    };
