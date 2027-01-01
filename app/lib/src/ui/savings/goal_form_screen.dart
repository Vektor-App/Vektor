import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/period.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../plan/date_field.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../plan/change_scope.dart';
import 'savings_effect.dart';
import 'savings_form.dart';

/// A new savings pot, or another one from some day on (UC-6, UC-10).
class GoalFormScreen extends StatefulWidget {
  const GoalFormScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    this.item,
    this.kind,
    this.date,
    this.isAmountFirst = false,
    this.from,
    this.scope,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The goal to change, with all its versions. Null: a new one.
  final PlanItem? item;

  /// Is chosen first. By default that of the [item], else "by a date".
  final GoalKind? kind;

  /// The new one of the [item]. Null: it stays.
  final LocalDate? date;

  /// Begins with the amount, to change that.
  final bool isAmountFirst;

  /// The day that is offered first. Null: that of the next payout.
  final LocalDate? from;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  @override
  State<GoalFormScreen> createState() => _GoalFormScreenState();
}

class _GoalFormScreenState extends State<GoalFormScreen> {
  late final _was =
      (switch (widget.from) {
                final from? => widget.item?.at(from),
                null => null,
              } ??
              widget.item?.versions
                  .map((version) => version.data)
                  .nonNulls
                  .lastOrNull)
          as Goal?;
  late final _target = _field(_was?.target);
  late final _name = TextEditingController(text: _was?.name);
  late final _contribution = switch (widget.scope?.typed.text) {
    null => _field(_was?.contribution),
    final typed => TextEditingController(text: typed),
  };
  final _opening = TextEditingController();
  final _reason = TextEditingController();
  late var _kind = widget.kind ?? _was?.kind ?? GoalKind.byDate;
  late var _date = widget.date ?? _was?.date;

  /// Null: the first savings account, for a change that of the goal.
  Account? _account;

  /// Null: the day that is offered first.
  LocalDate? _from;

  TextEditingController _field(Money? amount) => TextEditingController(
    text: amount == null ? '' : moneyInputText(context, amount),
  );

  @override
  void dispose() {
    _target.dispose();
    _name.dispose();
    _contribution.dispose();
    _opening.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _handleChange() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final GoalFormScreen(:data, :currency, :timeZone, :item) = widget;

    return SavingsFormBuilder(
      data: data,
      timeZone: timeZone,
      title: item == null ? texts.potNew : texts.potEditTitle,
      accountId: _account?.id ?? _was?.accountId,
      builder: (context, shown, account) {
        final feed = shown.feed;
        final today = dayOf(shown.now);
        final from = item == null
            ? today
            : _from ??
                  widget.from ??
                  changeFrom(item, feed?.canSpend.nextExpectedPayout, today);
        final was = item?.at(from) as Goal? ?? _was;
        final isByDate = _kind == GoalKind.byDate;
        final target = AmountField.parse(_target.text, currency);
        final contribution = AmountField.parse(_contribution.text, currency);
        final opening = AmountField.parse(_opening.text, currency);
        final name = _name.text.trim();
        final reason = _reason.text.trim();
        final isNameLong = name.length > maxNameLength;
        final date = isByDate ? _date : null;
        // One that has passed can stay when something else changes.
        final isPast = date != null && date.compareTo(today) < 0;
        final hasEach = contribution != null && contribution.minor > 0;
        final next =
            target == null ||
                target.minor == 0 ||
                (isByDate ? date == null : !hasEach)
            ? null
            : Goal(
                name: name,
                accountId: account.id,
                kind: _kind,
                target: target,
                date: date,
                contribution: isByDate ? null : contribution,
              );
        final missing = target == null || target.minor == 0
            ? texts.thresholdMissing
            : name.isEmpty
            ? texts.accountNameMissing
            : isNameLong
            ? texts.accountNameRefused
            : isByDate && date == null
            ? texts.potDateMissing
            : isPast && date != was?.date
            ? texts.potDatePassed
            : !isByDate && !hasEach
            ? texts.potEachMissing
            : item == null
            ? null
            : '${next?.toJson()}' == '${was?.toJson()}'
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
                        data: next!,
                        effectiveFrom: today,
                        opening: opening?.minor == 0 ? null : opening,
                      )
                    : RevisePlanItem(
                        id,
                        itemId: item.id,
                        data: next!,
                        effectiveFrom: from,
                        reason: reason,
                      ),
          missing: missing,
          header: (_) => BackHeader(
            onBack: () => Navigator.of(context).maybePop(),
            title: item == null ? texts.potNew : texts.potEditTitle,
          ),
          label: item == null ? texts.potAddIt : texts.planChangeSave,
          runningLabel: item == null ? texts.accountAdding : texts.saving,
          staysAboveKeyboard: true,
          fieldErrors: {
            'reason': texts.planReasonRefused,
            'opening': texts.potOpeningRefused,
          },
          unconfirmedText: planUnconfirmed(texts, isNew: item == null),
          unconfirmedLeave: planLeave(texts, isNew: item == null),
          finalRefusal: (error) => planRefusal(texts, error),
          onDone: () => closeWith(context, texts.planSaved),
          builder: (errorOf, _) => [
            ?widget.scope?.question,
            SunBlock(
              child: AmountField(
                label: texts.potAmount,
                controller: _target,
                currency: currency,
                isLarge: true,
                autofocus: widget.isAmountFirst,
                hint: was == null || was.target == target
                    ? null
                    : texts.planWas(moneyText(context, was.target)),
                textInputAction: TextInputAction.next,
                onChanged: (_) => _handleChange(),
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
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _handleChange(),
                  ),
                  ChipField(
                    label: texts.potKind,
                    chips: [
                      for (final (kind, label) in [
                        (GoalKind.byDate, texts.potKindDate),
                        (GoalKind.asap, texts.potAsap),
                      ])
                        Chip(
                          label: label,
                          isSelected: kind == _kind,
                          onTap: () => setState(() => _kind = kind),
                        ),
                    ],
                  ),
                  if (isByDate)
                    DateField(
                      label: texts.potDate,
                      value: _date,
                      today: today,
                      first: today,
                      hint: was?.date == null || was?.date == date
                          ? null
                          : texts.planWas(
                              dayText(context, was!.date!, today: today),
                            ),
                      error: isPast ? texts.potDatePassed : null,
                      onChanged: (day) => setState(() => _date = day),
                    )
                  else
                    AmountField(
                      label: texts.potEach,
                      controller: _contribution,
                      currency: currency,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) {
                        widget.scope?.typed.text = _contribution.text;
                        _handleChange();
                      },
                    ),
                  SavingsAccountField(
                    accounts: shown.planAccounts,
                    value: account,
                    onChanged: (account) => setState(() => _account = account),
                  ),
                  if (item == null)
                    AmountField(
                      label: texts.potOpening,
                      controller: _opening,
                      currency: currency,
                      hint: texts.potOpeningHint,
                      error: errorOf('opening'),
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _handleChange(),
                    )
                  else ...[
                    DateField(
                      label: texts.planFrom,
                      value: from,
                      today: today,
                      first: feed?.current.start,
                      hint: texts.planFromHint,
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
            if (next != null && feed != null && !isPast)
              _effect(feed, next, was, from, today, opening),
          ],
        );
      },
    );
  }

  /// The goal by a date keeps the contribution that the open period has
  /// allocated to it: a change counts from the next payout.
  Widget _effect(
    FeedView feed,
    Goal next,
    Goal? was,
    LocalDate from,
    LocalDate today,
    Money? opening,
  ) => StreamBuilder(
    stream: widget.data.periods,
    builder: (context, periods) {
      if (widget.item != null && !periods.hasData) {
        return const SizedBox.shrink();
      }

      final (:dates, :isNow) = payoutsFrom(feed, from);
      final payouts = (
        dates: dates,
        isNow:
            isNow &&
            !(next.date != null && _isAllocated(periods.data ?? const [])),
      );
      final there = setAsideBy(feed, widget.item?.id, payouts, opening);
      final wasDate = was?.date;

      return SavingsEffect(
        missing: next.target - there,
        contribution: next.contribution,
        date: next.date,
        payouts: payouts,
        today: today,
        isSame: switch (widget.item?.at(from)) {
          Goal(:final target, :final date, :final contribution) =>
            target == next.target &&
                date == next.date &&
                contribution == next.contribution,
          _ => false,
        },
        was: wasDate == null
            ? null
            : contributionByDate(was!.target - there, wasDate, payouts),
      );
    },
  );

  bool _isAllocated(List<Period> periods) {
    final open = periods.where((period) => period.end == null).firstOrNull;

    return open?.allocation.any(
          (group) =>
              group.kind == PayoutDeductionKind.contributions &&
              group.items.any((item) => item.id == widget.item?.id),
        ) ??
        false;
  }
}
