import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../control.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../entry/entry_builder.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import 'change_scope.dart';
import 'date_field.dart';
import 'delete_item_screen.dart';
import 'payment_fields.dart';
import 'payment_input.dart';
import 'plan_effect.dart';
import 'plan_item_text.dart';
import 'plan_note.dart';
import 'reason_field.dart';

/// A new mandatory payment, or another one from some day on (UC-4, UC-10).
class PaymentFormScreen extends StatefulWidget {
  const PaymentFormScreen({
    required this.data,
    required this.currency,
    required this.accounts,
    required this.today,
    required this.feed,
    required this.from,
    this.item,
    this.scope,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// At least one.
  final List<Account> accounts;

  /// Of the user.
  final LocalDate today;

  /// Closed periods are not rewritten. Null when there is none now.
  final FeedView? feed;

  /// The day that is shown first.
  final LocalDate from;

  /// The payment to change, with all its versions. Null: a new one.
  final PlanItem? item;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  @override
  State<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends State<PaymentFormScreen> {
  late final _input = _inputOf(_on(widget.from) ?? _first);
  final _reason = TextEditingController();
  late var _from = widget.from;

  @override
  void dispose() {
    _input.dispose();
    _reason.dispose();
    super.dispose();
  }

  MandatoryPayment? _on(LocalDate day) =>
      widget.item?.at(day) as MandatoryPayment?;

  MandatoryPayment? get _first =>
      widget.item?.contentFrom(widget.today).first as MandatoryPayment?;

  PaymentInput _inputOf(MandatoryPayment? payment) {
    final input = payment == null
        ? PaymentInput()
        : PaymentInput.of(context, payment);
    if (widget.scope?.typed.text case final typed?) input.amount.text = typed;

    return input;
  }

  void _handleChange() => setState(() {});

  void _handleFrom(LocalDate day) => setState(() => _from = day);

  void _handleUntil(LocalDate? day) => setState(() => _input.until = day);

  /// Certain dates begin with the first one of them, so one in the past of this
  /// period counts too.
  LocalDate get _start {
    final dates = _input.dates;
    final isDates = _input.kind == PaymentKind.specificDates;
    if (widget.item != null || !isDates || dates.isEmpty) return _from;

    return dates.first.compareTo(_from) < 0 ? dates.first : _from;
  }

  /// A date that is new and would not count: the plan before the change stays.
  LocalDate? get _lostDate {
    if (widget.item == null || _input.kind != PaymentKind.specificDates) {
      return null;
    }

    final known = switch (_on(_from)?.frequency) {
      SpecificDates(:final dates) => dates,
      _ => const <LocalDate>[],
    };

    return _input.dates
        .where((date) => date.compareTo(_from) < 0 && !known.contains(date))
        .firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final PaymentFormScreen(:data, :currency, :accounts, :today, :feed, :item) =
        widget;
    // Of the current period.
    final firstDay = feed?.current.start;
    final deletedFrom = item?.deletedFrom;
    final PaymentInput(:kind, :until) = _input;
    String text(LocalDate day) => dayText(context, day, today: today);

    final account = accounts.firstWhere(
      (account) => account.id == _input.accountId,
      orElse: () => accounts.firstWhere(
        (account) => account.type == AccountType.everyday,
        orElse: () => accounts.first,
      ),
    );
    final payment = _input.read(currency, accountId: account.id, from: _from);
    final was = _on(_from);
    final shownFirst = _on(widget.from) ?? _first;
    final reason = _reason.text.trim();
    final start = switch (_input.start) {
      final start? when start.compareTo(_from) > 0 => start,
      _ => _from,
    };
    final isDates = kind == PaymentKind.specificDates;
    final endError = until != null && until.compareTo(start) < 0
        ? texts.paymentEndEarly(text(start))
        : null;
    final lostDate = _lostDate;
    final missing =
        _missing(texts) ??
        (lostDate != null
            ? texts.paymentDateEarly(text(lostDate))
            : endError ??
                  (item == null
                      ? null
                      : deletedFrom != null && _from.compareTo(deletedFrom) >= 0
                      ? texts.planDeletedMissing(text(deletedFrom))
                      : '${payment?.toJson()}' == '${was?.toJson()}'
                      ? texts.planUnchanged
                      : reason.isEmpty
                      ? texts.planReasonMissing
                      : null));

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => item == null
                ? AddPlanItem(id, data: payment!, effectiveFrom: _start)
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: payment!,
                    effectiveFrom: _from,
                    reason: reason,
                  ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: item == null ? texts.paymentNew : texts.paymentKind,
        subtitle: item == null ? texts.paymentKind : texts.planChange,
      ),
      label: item == null ? texts.paymentAddIt : texts.planChangeSave,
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
                  shownFirst!.name,
                  moneyText(context, shownFirst.amount),
                  frequencyText(context, shownFirst, today),
                ].join(', '),
                today: today,
                firstDay: firstDay,
                from: widget.from,
              ),
            ),
      builder: (errorOf, _) => [
        ?widget.scope?.question,
        if (deletedFrom != null)
          PlannedDeletion(day: deletedFrom, today: today),
        SunBlock(
          child: AmountField(
            label: texts.entryAmount,
            controller: _input.amount,
            currency: currency,
            isLarge: true,
            hint: was == null
                ? null
                : texts.planWas(moneyText(context, was.amount)),
            textInputAction: TextInputAction.next,
            onChanged: (_) {
              widget.scope?.typed.text = _input.amount.text;
              _handleChange();
            },
          ),
        ),
        if (item != null && was != null && payment != null)
          if (_isOfEachPayout(was, payment))
            PlanEffect(
              // Only the server knows the dates of another day.
              feed: _hasSameDates(was, payment) ? feed : null,
              item: item,
              from: _from,
              was: was.amount,
              amount: payment.amount,
              today: today,
            ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenFields,
            children: [
              LabeledField(
                label: texts.accountName,
                controller: _input.name,
                error: _isNameLong ? texts.accountNameRefused : null,
                textInputAction: TextInputAction.done,
                onChanged: (_) => _handleChange(),
              ),
              FrequencyFields(
                input: _input,
                today: today,
                firstDay: firstDay,
                nextPayout: feed?.canSpend.nextExpectedPayout,
                from: item == null ? _from : null,
                onChanged: _handleChange,
                onFrom: _handleFrom,
              ),
              AccountField(
                accounts: accounts,
                value: account,
                onChanged: (account) =>
                    setState(() => _input.accountId = account.id),
              ),
              if (item != null && kind == PaymentKind.everyNPeriods)
                DateField(
                  label: texts.paymentStart,
                  value: _input.start ?? _from,
                  today: today,
                  onChanged: (day) => setState(() => _input.start = day),
                ),
              if (item != null || !isDates)
                DateField(
                  label: texts.planFrom,
                  value: _from,
                  today: today,
                  first: firstDay,
                  hint: item == null ? null : texts.paymentFromHint,
                  onChanged: _handleFrom,
                ),
              if (!isDates || until != null)
                _UntilField(
                  value: until,
                  today: today,
                  first: start,
                  error: endError,
                  onChanged: _handleUntil,
                ),
              if (item != null)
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

  /// Then another amount changes every payout in the same way.
  bool _isOfEachPayout(MandatoryPayment was, MandatoryPayment payment) =>
      was.amount != payment.amount &&
      was.frequency is EveryPeriod &&
      payment.frequency is EveryPeriod &&
      was.to == null &&
      payment.to == null;

  bool _hasSameDates(MandatoryPayment was, MandatoryPayment payment) =>
      '${was.frequency.toJson()}' == '${payment.frequency.toJson()}' &&
      was.from == payment.from;

  bool get _isNameLong => _input.name.text.trim().length > maxNameLength;

  /// The first field that is not filled in yet.
  String? _missing(AppLocalizations texts) {
    final PaymentInput(:name, :kind, :month, :day, :dates) = _input;
    final amount = AmountField.parse(_input.amount.text, widget.currency);

    if (amount == null || amount.minor == 0) return texts.thresholdMissing;
    if (name.text.trim().isEmpty) return texts.accountNameMissing;
    if (_isNameLong) return texts.accountNameRefused;

    if (kind == PaymentKind.specificDates) {
      return dates.isEmpty ? texts.paymentDatesMissing : null;
    }

    if (kind == PaymentKind.onceAYear && month == null) {
      return texts.paymentMonthMissing;
    }

    return day == null ? texts.paymentDayMissing : null;
  }
}

/// The last day of a payment, if it has one.
class _UntilField extends StatelessWidget {
  const _UntilField({
    required this.value,
    required this.today,
    required this.first,
    required this.error,
    required this.onChanged,
  });

  final LocalDate? value;
  final LocalDate today;

  /// The first day that can be chosen.
  final LocalDate first;
  final String? error;

  /// Null: no end.
  final ValueChanged<LocalDate?> onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DateField(
          label: texts.paymentUntil,
          value: value,
          today: today,
          initial: first,
          first: first,
          empty: texts.paymentNoEnd,
          error: error,
          onChanged: onChanged,
        ),
        if (value != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: Locked.of(context) ? null : () => onChanged(null),
              child: Text(texts.paymentNoEndSet),
            ),
          ),
      ],
    );
  }
}
