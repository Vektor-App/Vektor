import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../control.dart';
import '../done_message.dart';
import '../empty_state.dart';
import '../money_text.dart';
import '../payment/payment_expense.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'inflow_choice.dart';
import 'payout_data_builder.dart';

/// Another inflow for the payout of the current period (UC-9).
class ReplaceTransactionScreen extends StatefulWidget {
  const ReplaceTransactionScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  State<ReplaceTransactionScreen> createState() =>
      _ReplaceTransactionScreenState();
}

class _ReplaceTransactionScreenState extends State<ReplaceTransactionScreen> {
  String? _chosen;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PayoutDataBuilder(
    data: widget.data,
    timeZone: widget.timeZone,
    builder: (context, data) {
      final texts = AppLocalizations.of(context);
      final ReplaceTransactionScreen(:currency, :timeZone) = widget;
      final header = BackHeader(
        title: texts.payoutInflow,
        onBack: () => Navigator.of(context).maybePop(),
      );
      final period = data?.periods
          .where((period) => period.end == null)
          .firstOrNull;
      final payout = data?.payouts
          .where((payout) => payout.id == period?.payoutId)
          .firstOrNull;
      if (data == null || period == null || payout == null) {
        return ScreenLayout(
          header: header,
          children: [
            AppCard(
              child: Text(
                data == null ? texts.devicesLoading : texts.payoutThisNone,
              ),
            ),
          ],
        );
      }

      final PayoutData(:shown, :items, :transactions) = data;
      final linked = transactions
          .where((transaction) => transaction.id == payout.transactionId)
          .firstOrNull;
      final inflows = inflowsOf(
        transactions,
        shown.accounts,
        items,
        expected: payout.expected,
        start: period.start,
      );
      final chosen = inflows
          .where((inflow) => inflow.id == _chosen)
          .firstOrNull;
      if (inflows.isEmpty) {
        return ScreenLayout(
          header: header,
          children: [
            EmptyState(
              title: texts.payoutNoOther,
              text: texts.payoutNoOtherText,
            ),
          ],
        );
      }

      final isOther = chosen != null && chosen.minor != payout.amount;
      final reason = _reason.text.trim();
      final missing = chosen == null
          ? texts.payoutChooseMissing
          : isOther && reason.isEmpty
          ? texts.planReasonMissing
          : null;
      String money(int minor) => moneyText(context, Money(minor, currency));

      return CommandForm(
        data: widget.data,
        command: missing == null
            ? (id) => ReplacePayoutTransaction(
                id,
                payoutId: payout.id,
                transactionId: chosen!.id,
                reason: isOther ? reason : null,
              )
            : null,
        missing: missing,
        header: (_) => header,
        label: linked == null ? texts.payoutLinkAction : texts.payoutReplace,
        runningLabel: texts.saving,
        fieldErrors: {'reason': texts.planReasonRefused},
        finalRefusal: (error) => switch (error.code) {
          DomainErrorCode.alreadyReviewed ||
          DomainErrorCode.invalidPayload ||
          DomainErrorCode.notFound
              when error.params['field'] != 'payload.reason' =>
            WarningBlock(
              tone: Tone.warn,
              title: texts.payoutInflowUsed,
              text: texts.payoutInflowUsedText,
            ),
          _ => null,
        },
        onDone: () => closeWith(context, texts.payoutReplaced),
        builder: (errorOf, _) => [
          CardGroup(
            children: [
              AppCard(
                hasRows: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final inflow in [?linked, ...inflows])
                      if (expenseText(
                            context,
                            inflow,
                            shown.allAccounts,
                            now: shown.now,
                            timeZone: timeZone,
                          )
                          case (:final name, :final note))
                        Builder(
                          builder: (context) => ChoiceOption(
                            label: '${money(inflow.minor)} · $name',
                            note: inflow.id == linked?.id
                                ? '$note · ${texts.payoutLinked}'
                                : note,
                            isSelected: inflow.id == (_chosen ?? linked?.id),
                            onTap: Locked.of(context)
                                ? null
                                : () => setState(
                                    () => _chosen = inflow.id == linked?.id
                                        ? null
                                        : inflow.id,
                                  ),
                          ),
                        ),
                  ],
                ),
              ),
              if (isOther) ...[
                WarningBlock(
                  tone: Tone.warn,
                  title: texts.payoutAmountDiffers,
                  text: [
                    texts.payoutAmountDiffersText(
                      money(chosen.minor),
                      money(payout.amount),
                    ),
                    if (payout.amount == 0) texts.payoutCutsBack,
                  ].join(' '),
                ),
                AppCard(
                  child: ReasonField(
                    controller: _reason,
                    error: errorOf('reason'),
                    onChanged: () => setState(() {}),
                  ),
                ),
              ],
            ],
          ),
        ],
      );
    },
  );
}
