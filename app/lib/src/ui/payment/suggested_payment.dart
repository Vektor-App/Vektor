import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../refusal_block.dart';
import '../screen_layout.dart';
import '../seen_whole.dart';
import '../single_action.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';

/// A transaction that looks like a payment: it is confirmed with one tap
/// (UC-4.3), and right after it this can be undone in the same place. The device
/// does not have the transaction itself.
class SuggestedPayment extends StatefulWidget {
  const SuggestedPayment({
    required this.data,
    required this.match,
    required this.name,
    required this.amount,
    required this.account,
    required this.today,
    required this.onOpen,
    this.isConfirmed = false,
    super.key,
  });

  final UserData data;
  final PaymentMatch match;

  /// Of the payment, and its amount in the plan.
  final String name;
  final Money amount;

  /// The name of the account. Null when it is not known.
  final String? account;

  /// Of the user.
  final LocalDate today;

  /// Opens the payment.
  final VoidCallback onOpen;

  /// The payment is marked as paid with the transaction.
  final bool isConfirmed;

  @override
  State<SuggestedPayment> createState() => _SuggestedPaymentState();
}

class _SuggestedPaymentState extends State<SuggestedPayment> with SingleAction {
  /// The last one that was sent.
  PaymentMark? _sent;

  @override
  void didUpdateWidget(SuggestedPayment oldWidget) {
    super.didUpdateWidget(oldWidget);

    // It is lower than the offer: on a small phone it can be above the edge.
    if (widget.isConfirmed && !oldWidget.isConfirmed) {
      unawaited(showMessage(null));
    }
  }

  void _handleMark(PaymentMark mark) {
    final SuggestedPayment(:data, :match) = widget;

    _sent = mark;
    start(
      () => data.submit(
        MarkPayment(
          data.newCommandId(),
          itemId: match.itemId,
          occurrence: match.occurrence,
          mark: mark,
          transactionId: mark == PaymentMark.paid ? match.transactionId : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final SuggestedPayment(:match, :name, :amount, :account, :today, :onOpen) =
        widget;

    return buildAction(({
      required isRunning,
      required isEdited,
      required error,
    }) {
      final next = widget.isConfirmed ? PaymentMark.unpaid : PaymentMark.paid;
      // The answer was lost, but it is done.
      final refusal = error == null || _sent != next
          ? null
          : RefusalBlock(code: error.code);

      if (widget.isConfirmed) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            ?refusal,
            SeenWhole(
              child: Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.ok,
                  title: texts.paymentConfirmed(name),
                  actions: [
                    TextButton(
                      onPressed: isRunning ? null : () => _handleMark(next),
                      child: Text(texts.undo),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      return AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.betweenCards,
          children: [
            Semantics(
              header: true,
              child: WholeWords(
                texts.paymentIsThis(name),
                style: textTheme.titleLarge!,
              ),
            ),
            MatchText(
              account: account,
              text: texts.paymentPlanHas(
                moneyText(context, amount),
                dayText(context, match.occurrence, today: today),
              ),
            ),
            ?refusal,
            MainButton(
              label: isRunning ? texts.saving : texts.paymentYes,
              onPressed: isRunning ? null : () => _handleMark(next),
            ),
            SecondaryButton(
              label: texts.paymentOpen,
              onPressed: isRunning ? null : onOpen,
            ),
          ],
        ),
      );
    });
  }
}

/// What is known of the transaction.
class MatchText extends StatelessWidget {
  const MatchText({required this.account, required this.text, super.key});

  /// Null when it is not known.
  final String? account;
  final String text;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(switch (account) {
            null => texts.entryExpense,
            final account => texts.paymentExpenseOn(account),
          }, style: textTheme.bodyLarge),
          Text(
            text,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
