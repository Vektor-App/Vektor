import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../choice_screen.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../payout/payout_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'change_scope.dart';
import 'date_field.dart';
import 'delete_item_screen.dart';
import 'plan_item_text.dart';
import 'plan_note.dart';
import 'reason_field.dart';

/// A new yearly event, or another one from some day on (UC-5, UC-10).
class EventFormScreen extends StatefulWidget {
  const EventFormScreen({
    required this.data,
    required this.currency,
    required this.today,
    required this.firstDay,
    required this.payouts,
    this.item,
    this.scope,
    this.isChangedOnce = false,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final LocalDate today;

  /// Of the current period: closed ones are not rewritten. Null without one.
  final LocalDate? firstDay;

  /// The ones ahead. Empty without a forecast.
  final List<PayoutView> payouts;

  /// The event to change, with all its versions. Null: a new one.
  final PlanItem? item;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  /// The event of the open period is moved away or skipped this time.
  final bool isChangedOnce;

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  late var _from = _firstFrom;
  late final _was = _on(_from) ?? _first;
  late final _amount = TextEditingController(
    text:
        widget.scope?.typed.text ??
        switch (_was) {
          null => '',
          YearlyEvent(:final amount) => moneyInputText(context, amount),
        },
  );
  late final _name = TextEditingController(text: _was?.name);
  final _reason = TextEditingController();
  late var _hasDate = _was?.month == null;
  late var _date = _was?.date;
  late var _month = _was?.month;
  late var _repeats = _was?.repeats ?? true;

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    _reason.dispose();
    super.dispose();
  }

  YearlyEvent? _on(LocalDate day) => widget.item?.at(day) as YearlyEvent?;

  YearlyEvent? get _first =>
      widget.item?.contentFrom(widget.today).firstOrNull as YearlyEvent?;

  /// Today, but the event of this period that has come already changes too.
  LocalDate get _firstFrom {
    final EventFormScreen(:item, :today, :firstDay) = widget;
    final event = _first;
    if (item == null || event == null) return today;

    final start = item.versions.first.effectiveFrom;
    final date = firstDay == null ? null : nextEvent(event, firstDay);
    final from = date != null && date.compareTo(today) < 0 ? date : today;

    return start.compareTo(from) > 0 ? start : from;
  }

  /// Which payout an event on [day] is subtracted from. Null when the forecast
  /// does not reach it.
  String? _payoutHint(AppLocalizations texts, LocalDate? day) {
    final EventFormScreen(:payouts, :today) = widget;
    if (day == null || payouts.isEmpty) return null;

    final last = payouts.last.expectedDate;
    if (day.compareTo(inNextMonth(last, last.day)) >= 0) return null;

    final payout = payouts
        .where((payout) => payout.expectedDate.compareTo(day) <= 0)
        .lastOrNull;

    return payout == null
        ? widget.isChangedOnce
              ? null
              : texts.eventThisPeriod
        : texts.eventFromPayout(
            payoutDayText(context, payout.expectedDate, today: today),
          );
  }

  void _handleChange() => setState(() {});

  void _handleMonth(LocalDate month) => setState(() => _month = month);

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final EventFormScreen(:data, :currency, :today, :firstDay, :item) = widget;
    String text(LocalDate day) => dayText(context, day, today: today);

    final amount = AmountField.parse(_amount.text, currency);
    final name = _name.text.trim();
    final isNameLong = name.length > maxNameLength;
    final (date, month) = _hasDate ? (_date, null) : (null, _month);
    final day = date ?? month;
    final event = amount == null || day == null
        ? null
        : YearlyEvent(
            name: name,
            date: date,
            month: month,
            amount: amount,
            repeats: _repeats,
          );
    final was = _on(_from);
    final reason = _reason.text.trim();
    final deletedFrom = item?.deletedFrom;
    final next = item == null || event == null ? null : nextEvent(event, _from);
    final missing = amount == null || amount.minor == 0
        ? texts.thresholdMissing
        : name.isEmpty
        ? texts.accountNameMissing
        : isNameLong
        ? texts.accountNameRefused
        : day == null
        ? _hasDate
              ? texts.eventDateMissing
              : texts.eventMonthMissing
        : item == null
        ? null
        : deletedFrom != null && _from.compareTo(deletedFrom) >= 0
        ? texts.planDeletedMissing(text(deletedFrom))
        : next == null
        ? texts.paymentDateEarly(text(day))
        : '${event?.toJson()}' == '${was?.toJson()}'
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
                    data: event!,
                    // One that has passed in this period counts too.
                    effectiveFrom: day!.compareTo(today) < 0 ? day : today,
                  )
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: event!,
                    effectiveFrom: _from,
                    reason: reason,
                  ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: item == null ? texts.eventNew : texts.eventKind,
        subtitle: item == null ? texts.eventKind : texts.planChange,
      ),
      label: item == null ? texts.eventAddIt : texts.planChangeSave,
      runningLabel: item == null ? texts.accountAdding : texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {'reason': texts.planReasonRefused},
      unconfirmedText: planUnconfirmed(texts, isNew: item == null),
      unconfirmedLeave: planLeave(texts, isNew: item == null),
      finalRefusal: item == null ? null : (error) => planRefusal(texts, error),
      onDone: () => closeWith(context, texts.planSaved),
      secondary: item == null || deletedFrom != null
          ? null
          : ({required mayBeApplied}) => DeleteItemButton(
              isEnabled: !mayBeApplied,
              builder: (context) => DeleteItemScreen(
                data: data,
                item: item,
                text: [
                  _was!.name,
                  moneyText(context, _was.amount),
                  eventText(context, _was, today),
                ].join(', '),
                today: today,
                firstDay: firstDay,
                from: today,
              ),
            ),
      builder: (errorOf, _) => [
        ?widget.scope?.question,
        if (deletedFrom != null)
          PlannedDeletion(day: deletedFrom, today: today),
        SunBlock(
          child: AmountField(
            label: texts.eventAmount,
            controller: _amount,
            currency: currency,
            isLarge: true,
            hint: was == null
                ? null
                : texts.planWas(moneyText(context, was.amount)),
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              widget.scope?.typed.text = _amount.text;
              _handleChange();
            },
          ),
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenFields,
            children: [
              LabeledField(
                label: texts.accountName,
                controller: _name,
                error: isNameLong ? texts.accountNameRefused : null,
                textInputAction: TextInputAction.done,
                onChanged: (_) => _handleChange(),
              ),
              ChipField(
                label: texts.entryWhen,
                chips: [
                  for (final (hasDate, label) in [
                    (true, texts.eventOnDate),
                    (false, texts.eventInMonth),
                  ])
                    Chip(
                      label: label,
                      isSelected: hasDate == _hasDate,
                      onTap: () => setState(() => _hasDate = hasDate),
                    ),
                ],
              ),
              if (_hasDate)
                DateField(
                  label: texts.eventDate,
                  value: _date,
                  today: today,
                  first: firstDay,
                  hint: _payoutHint(texts, item == null ? date : next),
                  onChanged: (day) => setState(() => _date = day),
                )
              else
                _MonthField(
                  value: _month,
                  from: firstDay ?? today,
                  onChanged: _handleMonth,
                ),
              ChipField(
                label: texts.eventRepeat,
                chips: [
                  for (final (repeats, label) in [
                    (true, texts.eventEveryYear),
                    (false, texts.eventOnce),
                  ])
                    Chip(
                      label: label,
                      isSelected: repeats == _repeats,
                      onTap: () => setState(() => _repeats = repeats),
                    ),
                ],
              ),
              if (item != null) ...[
                DateField(
                  label: texts.planFrom,
                  value: _from,
                  today: today,
                  first: firstDay,
                  hint: next == null ? null : texts.eventCountsFrom(text(next)),
                  error: day != null && next == null
                      ? texts.paymentDateEarly(text(day))
                      : null,
                  onChanged: (day) => setState(() => _from = day),
                ),
                ReasonField(
                  controller: _reason,
                  error: errorOf('reason'),
                  onChanged: _handleChange,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The month of an event whose day is not known.
class _MonthField extends StatelessWidget {
  const _MonthField({
    required this.value,
    required this.from,
    required this.onChanged,
  });

  /// Of the list, enough for the next event and the one after it.
  static const _count = 24;

  /// Its first day.
  final LocalDate? value;

  /// The first month begins on this day or later.
  final LocalDate from;
  final ValueChanged<LocalDate> onChanged;

  Future<void> _handleTap(BuildContext context) async {
    final first = from.day == 1 ? from.month : from.month + 1;
    final months = {
      ?value,
      for (var i = 0; i < _count; i++)
        if (DateTime.utc(from.year, first + i) case final month)
          LocalDate(month.year, month.month, 1),
    }.toList()..sort();
    final chosen = await Navigator.of(context).push(
      MaterialPageRoute<String>(
        builder: (context) => ChoiceScreen(
          title: AppLocalizations.of(context).paymentMonth,
          values: [for (final month in months) '$month'],
          selected: '$value',
          labelOf: (month) => monthText(context, LocalDate.parse(month)),
        ),
      ),
    );

    if (chosen != null && context.mounted) onChanged(LocalDate.parse(chosen));
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return LabeledField.choice(
      label: texts.paymentMonth,
      value: switch (value) {
        null => texts.choose,
        final month => monthText(context, month),
      },
      hint: texts.eventMonthHint,
      onTap: () => _handleTap(context),
    );
  }
}
