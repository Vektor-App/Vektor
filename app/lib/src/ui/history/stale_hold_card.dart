import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account_transaction.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../debts/debt_text.dart';
import '../debts/debts_builder.dart';
import '../ledger/ledger_builder.dart';
import '../money_text.dart';
import '../pill.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'transaction_text.dart';

/// A hold that the bank has not posted for a long time: the user says what
/// became of it (UC-18).
class StaleHoldCard extends StatefulWidget {
  const StaleHoldCard({
    required this.data,
    required this.hold,
    required this.isOfTransfer,
    required this.debt,
    required this.ledger,
    required this.hasSecond,
    required this.currency,
    required this.today,
    required this.isOffline,
    required this.onOpen,
    super.key,
  });

  final UserData data;
  final AccountTransaction hold;

  /// With both sides.
  final bool isOfTransfer;

  /// Of the hold. Null: it has none, or it is not shown.
  final LinkedDebt? debt;

  /// Null until it is read.
  final LedgerData? ledger;

  /// The module of the second currency is on. While it is off, no exchange is
  /// taken apart.
  final bool hasSecond;

  /// Of the account.
  final Currency currency;

  /// Of the user.
  final LocalDate today;
  final bool isOffline;

  /// Opens its page.
  final VoidCallback onOpen;

  @override
  State<StaleHoldCard> createState() => _StaleHoldCardState();
}

class _StaleHoldCardState extends State<StaleHoldCard> with SingleAction {
  HoldDecision? _choice;

  void _handleAnswer(HoldDecision choice, String done) {
    final StaleHoldCard(:data, :hold) = widget;
    final id = data.newCommandId();
    // The card is gone before the answer is here.
    final messenger = ScaffoldMessenger.of(context);

    _choice = choice;
    start(() async {
      final result = await data.submit(
        ResolveHold(id, transactionId: hold.id, decision: choice),
      );
      // Null: another device was first, and can have said something else.
      if (result == null) return;

      messenger
        ..removeCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(done)));
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final StaleHoldCard(:hold, :isOffline) = widget;
    final amount = moneyText(context, Money(hold.minor, widget.currency));
    final isExchange = hold.assignment is Exchange;
    final canCancel = widget.hasSecond || !isExchange;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              texts.staleHoldTitle,
              style: textTheme.titleMedium!,
            ),
          ),
          MergeSemantics(
            // With a long name or a large font the amount goes to the next line.
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpace.inline,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    WholeWords(
                      transactionName(texts, hold),
                      style: textTheme.bodyLarge!,
                    ),
                    Text(
                      texts.staleHoldSince(
                        dayText(context, hold.occurredOn, today: widget.today),
                      ),
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Pill(label: texts.staleHold, tone: Tone.warn),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text(texts.staleHoldText),
          if (hold.assignment is PaymentPaid) Text(texts.staleHoldPaid),
          if (hold.assignment is Debt)
            Text(switch (widget.debt) {
              null => texts.staleHoldDebtOff,
              (:final person, :final record, balance: _) => texts.staleHoldDebt(
                debtKindText(texts, record.kind).toLowerCase(),
                person.name,
              ),
            }),
          if (hold.assignment?.sharedRecordId != null)
            Text(switch (widget.ledger?.recordFor(hold.assignment)?.follows) {
              true when widget.ledger!.isOn => texts.ledgerStaleHold,
              true => texts.ledgerStaleHoldOff,
              false => texts.ledgerStaleHoldStays,
              null => texts.ledgerMayFollow,
            }),
          if (isExchange)
            Text(
              widget.hasSecond
                  ? texts.staleHoldExchange
                  : texts.staleHoldExchangeOff,
            ),
          if (widget.isOfTransfer) Text(texts.staleHoldTransfer),
          buildAction(
            ({required isRunning, required isEdited, required error}) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (error != null) _refusal(texts, error),
                Wrap(
                  spacing: AppSpace.inline,
                  runSpacing: AppSpace.inline,
                  children: [
                    for (final (choice, label, done) in [
                      (
                        HoldDecision.cancelled,
                        texts.staleHoldCancel,
                        texts.staleHoldCancelled(amount),
                      ),
                      (
                        HoldDecision.keep,
                        texts.staleHoldKeep,
                        texts.staleHoldKept(amount),
                      ),
                    ])
                      SecondaryButton(
                        label: isRunning && choice == _choice
                            ? texts.saving
                            : label,
                        semanticsLabel: '$label, $amount',
                        onPressed:
                            isRunning ||
                                isOffline ||
                                choice == HoldDecision.cancelled && !canCancel
                            ? null
                            : () => _handleAnswer(choice, done),
                      ),
                    TextButton(
                      onPressed: widget.onOpen,
                      child: Text(
                        texts.transferOpen,
                        semanticsLabel: '${texts.transferOpen}, $amount',
                      ),
                    ),
                  ],
                ),
                if (isOffline) ButtonNote(texts.connectionNeeded),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _refusal(AppLocalizations texts, DomainError error) =>
      switch (error.code) {
        DomainErrorCode.closedPeriodsNotRewritten => SeenWhole(
          child: Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: texts.planClosed,
              text: texts.staleHoldClosed,
            ),
          ),
        ),
        DomainErrorCode.payoutLinked ||
        DomainErrorCode.invalidPayload ||
        DomainErrorCode.savingsUsed => RefusalBlock(
          code: error.code,
          unavailableText: texts.staleHoldUsed,
        ),
        _ => RefusalBlock(code: error.code, params: error.params),
      };
}
