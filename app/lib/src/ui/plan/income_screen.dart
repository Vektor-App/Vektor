import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'date_field.dart';
import 'income_fields.dart';
import 'income_input.dart';
import 'reason_field.dart';
import 'plan_note.dart';

/// Another expected income from some day on (UC-3).
class IncomeScreen extends StatefulWidget {
  const IncomeScreen({
    required this.data,
    required this.currency,
    required this.item,
    required this.today,
    required this.firstDay,
    required this.from,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// The expected income with all its versions.
  final PlanItem item;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: closed ones are not rewritten. Null without one.
  final LocalDate? firstDay;

  /// The day that is shown first.
  final LocalDate from;

  @override
  State<IncomeScreen> createState() => _IncomeScreenState();
}

class _IncomeScreenState extends State<IncomeScreen> {
  late final _income = IncomeInput.of(
    context,
    _on(widget.from) ??
        widget.item.contentFrom(widget.today).first as ExpectedIncome,
  );
  final _reason = TextEditingController();
  late var _from = widget.from;

  @override
  void dispose() {
    _income.dispose();
    _reason.dispose();
    super.dispose();
  }

  ExpectedIncome? _on(LocalDate day) => widget.item.at(day) as ExpectedIncome?;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final IncomeScreen(:data, :currency, :item, :today, :firstDay) = widget;

    final income = _income.read(currency);
    final reason = _reason.text.trim();
    final isSame = '${income?.toJson()}' == '${_on(_from)?.toJson()}';
    final missing =
        _income.missing(texts, currency) ??
        (isSame
            ? texts.planUnchanged
            : reason.isEmpty
            ? texts.planReasonMissing
            : null);

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => RevisePlanItem(
              id,
              itemId: item.id,
              data: income!,
              effectiveFrom: _from,
              reason: reason,
            ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: texts.incomeExpected,
        subtitle: texts.planChange,
      ),
      label: texts.planChangeSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      unconfirmedText: planUnconfirmed(texts, isNew: false),
      unconfirmedLeave: planLeave(texts, isNew: false),
      onDone: () => closeWith(context, texts.planSaved),
      builder: (errorOf, _) => [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenFields,
            children: [
              IncomeFields(
                input: _income,
                currency: currency,
                onChanged: () => setState(() {}),
              ),
              DateField(
                label: texts.planFrom,
                value: _from,
                today: today,
                first: firstDay,
                onChanged: (day) => setState(() => _from = day),
              ),
              ReasonField(
                controller: _reason,
                error: errorOf('reason'),
                onChanged: () => setState(() {}),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
