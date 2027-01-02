import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'confirmed_payout_screen.dart';
import 'payout_data_builder.dart';

/// "Is this the delayed payout?" after "there will be no payout" (UC-9).
class DelayedPayoutScreen extends StatefulWidget {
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
  State<DelayedPayoutScreen> createState() => _DelayedPayoutScreenState();
}

class _DelayedPayoutScreenState extends State<DelayedPayoutScreen> {
  /// There were cuts to take back when the answer was sent.
  var _hadCuts = false;

  /// The payout belongs to the open period.
  Future<void> _submit(Command command) async {
    final UserData(:periods, :deviations) = widget.data;
    final open = (await periods.first)
        .where((period) => period.end == null)
        .firstOrNull;
    final changes = await deviations.first;
    // Sent again after a lost answer, they can be gone already.
    _hadCuts =
        _hadCuts ||
        changes.any((change) => change.isCut && change.periodId == open?.id);

    await widget.data.submit(command);
  }

  void _handleDone() {
    final DelayedPayoutScreen(:data, :currency, :timeZone) = widget;
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).payoutCutsUndone;

    // Whether it is enough is said there.
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ConfirmedPayoutScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
        ),
      ),
    );
    if (_hadCuts) messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) => PayoutDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, shown) {
      final DelayedPayoutScreen(:data, :currency, :timeZone, :transactionId) =
          widget;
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
        send: _submit,
        onDone: _handleDone,
        onOtherDone: () => closeWith(context, texts.payoutDelayedOther),
        builder: (_, _) => [
          AppCard(
            child: PaymentExpense(
              transaction: inflow,
              accounts: shown.shown.allAccounts,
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
                      AtMost.of(Text(text, style: textTheme.bodyMedium)),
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
