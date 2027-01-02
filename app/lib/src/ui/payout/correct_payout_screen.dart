import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/confirmed_payout.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../money_text.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'payout_text.dart';

/// Another amount of the payout of the current period, with a reason (UC-9).
class CorrectPayoutScreen extends StatefulWidget {
  const CorrectPayoutScreen({
    required this.data,
    required this.currency,
    required this.payout,
    required this.free,
    super.key,
  });

  final UserData data;
  final Currency currency;
  final ConfirmedPayout payout;

  /// What is not allocated now. Null when it is not known.
  final Money? free;

  @override
  State<CorrectPayoutScreen> createState() => _CorrectPayoutScreenState();
}

class _CorrectPayoutScreenState extends State<CorrectPayoutScreen> {
  late final _amount = TextEditingController(
    text: moneyInputText(context, Money(widget.payout.amount, widget.currency)),
  );
  final _reason = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final CorrectPayoutScreen(:data, :currency, :payout, :free) = widget;
    final was = Money(payout.amount, currency);
    final amount = AmountField.parse(_amount.text, currency);
    final reason = _reason.text.trim();
    // An inflow is linked, so something has come.
    final isZero = amount?.minor == 0 && payout.transactionId != null;
    final missing = amount == null || isZero
        ? texts.thresholdMissing
        : amount == was
        ? texts.payoutSameMissing
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;
    // The cuts of "no payout" are taken back, only the server knows them.
    final isBack = payout.amount == 0 && (amount?.minor ?? 0) > 0;
    final after = amount == null || amount == was || free == null || isBack
        ? null
        : free + amount - was;

    return CommandForm(
      data: data,
      command: missing == null
          ? (id) => CorrectPayout(
              id,
              payoutId: payout.id,
              amount: amount!,
              reason: reason,
            )
          : null,
      missing: missing,
      header: (_) => BackHeader(
        title: texts.payoutCorrect,
        onBack: () => Navigator.of(context).maybePop(),
      ),
      label: texts.save,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {
        'amount': texts.thresholdMissing,
        'reason': texts.planReasonRefused,
      },
      onDone: () => closeWith(context, texts.payoutCorrected),
      builder: (errorOf, _) => [
        SunBlock(
          child: AmountField(
            label: texts.payoutReceived,
            controller: _amount,
            currency: currency,
            isLarge: true,
            autofocus: true,
            hint: texts.payoutWas(moneyText(context, was)),
            error: errorOf('amount'),
            onChanged: (_) => setState(() {}),
          ),
        ),
        CardGroup(
          children: [
            AppCard(
              child: ReasonField(
                controller: _reason,
                error: errorOf('reason'),
                onChanged: () => setState(() {}),
              ),
            ),
            AtMost(
              width: AtMost.line,
              child: ButtonNote(texts.payoutCorrectNote),
            ),
          ],
        ),
        if (isBack) WarningBlock(tone: Tone.info, title: texts.payoutCutsBack),
        if (after != null)
          WarningBlock(
            tone: after.isNegative ? Tone.warn : Tone.ok,
            title: after.isNegative
                ? texts.payoutAfterShort(missingText(context, after))
                : after.minor == 0
                ? texts.payoutFits
                : texts.payoutAfterLeft(moneyText(context, after)),
            text: texts.payoutAfterText,
          ),
      ],
    );
  }
}
