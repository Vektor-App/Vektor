import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'date_field.dart';
import 'reason_field.dart';

/// The everyday spending of each period, for the first time or another one from
/// some day on (UC-4, UC-10).
class EverydayScreen extends StatefulWidget {
  const EverydayScreen({
    required this.data,
    required this.currency,
    required this.today,
    required this.firstDay,
    required this.from,
    this.item,
    this.amount,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: closed ones are not rewritten. Null without one.
  final LocalDate? firstDay;

  /// The day that is shown first.
  final LocalDate from;

  /// What to change, with all its versions. Null: it is not set yet.
  final PlanItem? item;

  /// The one of the hint.
  final Money? amount;

  @override
  State<EverydayScreen> createState() => _EverydayScreenState();
}

class _EverydayScreenState extends State<EverydayScreen> {
  late final _amount = TextEditingController(
    text: switch (widget.amount ?? _on(widget.from)) {
      null => '',
      final amount => moneyInputText(context, amount),
    },
  );
  final _reason = TextEditingController();
  late var _from = widget.from;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Money? _on(LocalDate day) =>
      (widget.item?.at(day) as EverydaySpending?)?.amount;

  void _handleChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EverydayScreen(:data, :currency, :today, :firstDay, :item) = widget;
    final amount = AmountField.parse(_amount.text, currency);
    final was = _on(_from);
    final reason = _reason.text.trim();
    final missing = amount == null
        ? texts.everydayMissing
        : item == null
        ? null
        : amount == was
        ? texts.planUnchanged
        : reason.isEmpty
        ? texts.planReasonMissing
        : null;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => item == null
                ? AddPlanItem(
                    id,
                    data: EverydaySpending(amount!),
                    effectiveFrom: _from,
                  )
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: EverydaySpending(amount!),
                    effectiveFrom: _from,
                    reason: reason,
                  ),
      missing: missing,
      header: (_) => BackHeader(
        title: texts.payoutEveryday,
        subtitle: item == null ? texts.everydayWhat : texts.planChange,
      ),
      label: item == null ? texts.save : texts.planChangeSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      builder: (errorOf, submit) => [
        SunBlock(
          child: AmountField(
            label: texts.everydayEach,
            controller: _amount,
            currency: currency,
            isLarge: true,
            hint: was == null ? null : texts.planWas(moneyText(context, was)),
            textInputAction: item == null
                ? TextInputAction.done
                : TextInputAction.next,
            onChanged: (_) => _handleChange(),
            onSubmitted: item == null ? submit : null,
          ),
        ),
        if (item != null)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                DateField(
                  label: texts.planFrom,
                  value: _from,
                  today: today,
                  first: firstDay,
                  hint: texts.planFromHint,
                  onChanged: (day) => setState(() => _from = day),
                ),
                ReasonField(
                  controller: _reason,
                  error: errorOf('reason'),
                  onChanged: _handleChange,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
