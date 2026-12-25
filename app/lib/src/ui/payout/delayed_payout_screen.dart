import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'confirmed_payout_screen.dart';
import 'payout_data_builder.dart';

/// "Is this the delayed payout?" after "there will be no payout" (UC-9).
class DelayedPayoutScreen extends StatelessWidget {
  const DelayedPayoutScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.transactionId,
    super.key,
  });

  final UserData data;
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Of the inflow.
  final String transactionId;

  @override
  Widget build(BuildContext context) => PayoutDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, shown) {
      final texts = AppLocalizations.of(context);
      final textTheme = Theme.of(context).textTheme;
      final header = BackHeader(
        title: texts.payoutDelayedAsk,
        onBack: () => Navigator.of(context).maybePop(),
      );
      final inflow = shown?.transactions
          .where((transaction) => transaction.id == transactionId)
          .firstOrNull;
      if (shown == null || inflow == null) {
        return ScreenLayout(
          header: header,
          children: [
            AppCard(
              child: Text(
                shown == null
                    ? texts.devicesLoading
                    : texts.payoutInflowMissing,
              ),
            ),
          ],
        );
      }

      final amount = moneyText(context, Money(inflow.minor, currency));

      return CommandForm(
        data: data,
        command: (id) => AnswerDelayedPayout(
          id,
          transactionId: transactionId,
          isPayout: true,
        ),
        isApplied: (command) =>
            command is AnswerDelayedPayout &&
            (command.isPayout
                ? inflow.assignment is Payout
                : inflow.assignment is OtherIncome),
        header: (_) => header,
        label: texts.payoutDelayedYes,
        runningLabel: texts.saving,
        others: [
          (
            label: texts.payoutDelayedNo,
            command: (id) => AnswerDelayedPayout(
              id,
              transactionId: transactionId,
              isPayout: false,
            ),
            isFilled: true,
          ),
        ],
        // Whether it is enough is said there.
        onDone: () => Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ConfirmedPayoutScreen(
              data: data,
              currency: currency,
              timeZone: timeZone,
            ),
          ),
        ),
        onOtherDone: () => closeWith(context, texts.payoutDelayedOther),
        builder: (_, _) => [
          AppCard(
            child: PaymentExpense(
              transaction: inflow,
              accounts: shown.shown.accounts,
              currency: currency,
              now: shown.shown.now,
              timeZone: timeZone,
            ),
          ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                for (final (title, text) in [
                  (
                    texts.payoutDelayedYes,
                    '${texts.payoutDelayedYesText(amount)} '
                        '${texts.payoutCutsBack}',
                  ),
                  (texts.payoutDelayedNo, texts.payoutDelayedNoText),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: textTheme.titleMedium),
                      Text(text, style: textTheme.bodyMedium),
                    ],
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}
