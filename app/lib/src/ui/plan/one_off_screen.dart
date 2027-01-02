import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../amount_field.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../empty_state.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../labeled_field.dart';
import '../money_text.dart';
import '../payment/payment_text.dart';
import '../screen_layout.dart';
import 'change_scope.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'date_field.dart';
import 'one_offs.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';
import 'plan_note.dart';

/// Skips, moves or changes one item of the plan in the open period only
/// (UC-10.5). Closes with true when it is done.
class OneOffScreen extends StatefulWidget {
  const OneOffScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.itemId,
    this.occurrence,
    this.scope,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String itemId;

  /// Of a payment or an event: its planned day.
  final LocalDate? occurrence;

  /// The question what to change, see `ChangeScope`. Null: it was not asked.
  final Scope? scope;

  ItemRef get _ref => ItemRef(itemId, occurrence);

  @override
  State<OneOffScreen> createState() => _OneOffScreenState();
}

class _OneOffScreenState extends State<OneOffScreen> {
  /// The item as it was when the change was sent. The feed can come before the
  /// rows do, and an event that has moved out is not in it any more.
  _Now? _asked;

  @override
  Widget build(BuildContext context) {
    final OneOffScreen(:data, :currency, :timeZone, :scope) = widget;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => OneOffBuilder(
        data: data,
        builder: (_, oneOffs) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final texts = AppLocalizations.of(context);
            final items = planItems.data;
            if (shown == null || items == null || oneOffs == null) {
              return ScreenLayout(
                header: BackHeader(title: texts.oneOffPeriodOnly),
                children: [
                  ?scope?.question,
                  AppCard(child: Text(texts.devicesLoading)),
                ],
              );
            }

            final feed = shown.feed;
            final now = feed == null
                ? null
                : _now(texts, feed, items, oneOffs, dayOf(shown.now)) ?? _asked;
            if (feed != null && now != null) {
              return _OneOffForm(
                data: data,
                currency: currency,
                scope: scope,
                item: widget._ref,
                now: now,
                oneOffs: oneOffs,
                feed: feed,
                today: dayOf(shown.now),
                offline: shown.offlineSince == null
                    ? null
                    : OfflineMark(shown: shown),
                onSubmit: () => _asked = now,
                onRefused: () => setState(() => _asked = null),
                amountText: moneyInputText(
                  context,
                  now.isSkipped ? now.planned ?? now.amount : now.amount,
                ),
              );
            }

            return ScreenLayout(
              header: BackHeader(title: texts.oneOffPeriodOnly),
              children: [
                ?scope?.question,
                if (shown.offlineSince != null) OfflineMark(shown: shown),
                if (feed == null)
                  NoFeedBlock(
                    isUnreadable: shown.isUnreadable,
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                  )
                else
                  EmptyState(
                    title: texts.oneOffGone,
                    text: texts.oneOffGoneText,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Null when the open period does not have the item, or when it is settled.
  _Now? _now(
    AppLocalizations texts,
    FeedView feed,
    List<PlanItem> items,
    OneOffs oneOffs,
    LocalDate today,
  ) {
    final OneOffScreen(:itemId, :occurrence, _ref: ref) = widget;
    final item = items.where((item) => item.id == itemId).firstOrNull;
    if (item == null || item.isArchived || oneOffs.periodId == null) {
      return null;
    }

    final content = switch (occurrence) {
      null => item.at(planDay(feed, today)),
      final day => paymentOn(items, itemId, day) ?? eventOn(items, itemId, day),
    };
    final name = planDataName(texts, content);
    final change = oneOffs.changeOf(ref)?.change;
    if (name == null) return null;

    final next = feed.canSpend.nextExpectedPayout;
    _Now of(Money planned) => (
      name: name,
      content: content!,
      amount: oneOffs.amountOf(ref, planned),
      planned: planned,
      isSkipped: change is Skip,
      deposited: null,
      later: next == null ? null : _amountOf(item.at(next)),
    );

    switch (content) {
      case MandatoryPayment(:final amount):
        final payment = feed.current.payments
            .where(
              (payment) =>
                  payment.itemId == itemId && payment.occurrence == occurrence,
            )
            .firstOrNull;

        return payment == null ||
                payment.mark != PaymentMark.unpaid ||
                isOfNextPeriod(payment, feed)
            ? null
            : (
                name: name,
                content: content,
                amount: payment.amount,
                planned: amount,
                isSkipped: false,
                deposited: null,
                later: null,
              );
      case YearlyEvent(:final amount):
        return oneOffs.eventIn(feed, itemId) == null ? null : of(amount);
      case EverydaySpending(:final amount):
        return of(amount);
      // The initial period has neither this nor the contributions.
      case PeopleLine(:final amount):
        return feed.current.kind == PeriodKind.regular ? of(amount) : null;
      case Goal() || Cushion():
        final view = feed.savings
            .where((view) => view.itemId == itemId)
            .firstOrNull;

        return view == null || feed.current.kind != PeriodKind.regular
            ? null
            : (
                name: name,
                content: content!,
                // With all that was added in this period.
                amount: view.contribution,
                planned: view.planned,
                isSkipped: change is Skip && view.contribution.minor == 0,
                deposited: view.deposited,
                later: null,
              );
      default:
        return null;
    }
  }

  static Money? _amountOf(PlanItemData? content) => switch (content) {
    EverydaySpending(:final amount) || PeopleLine(:final amount) => amount,
    _ => null,
  };
}

/// The item as the open period has it.
typedef _Now = ({
  String name,
  PlanItemData content,
  Money amount,

  /// Null: an older server does not say it.
  Money? planned,
  bool isSkipped,

  /// Of a contribution, what is set aside already.
  Money? deposited,

  /// What each period has from the next payout on. Only of the everyday spending
  /// and the line.
  Money? later,
});

enum _Choice { move, skip, amount }

class _OneOffForm extends StatefulWidget {
  const _OneOffForm({
    required this.data,
    required this.currency,
    required this.scope,
    required this.item,
    required this.now,
    required this.oneOffs,
    required this.feed,
    required this.today,
    required this.offline,
    required this.onSubmit,
    required this.onRefused,
    required this.amountText,
  });

  final UserData data;
  final Currency currency;
  final Scope? scope;
  final ItemRef item;
  final _Now now;
  final OneOffs oneOffs;
  final FeedView feed;

  /// Of the user.
  final LocalDate today;
  final Widget? offline;
  final VoidCallback onSubmit;
  final VoidCallback onRefused;

  /// What the field of the amount holds until the user types.
  final String amountText;

  @override
  State<_OneOffForm> createState() => _OneOffFormState();
}

class _OneOffFormState extends State<_OneOffForm> {
  /// Another device can open the next one meanwhile: this change is not for it.
  late final String _periodId = widget.oneOffs.periodId!;
  final _reason = TextEditingController();
  late var _choice = _choices.first;
  LocalDate? _day;

  /// What the user has typed instead of [was], what the field held. Null: it
  /// shows the amount as it is now, also after a change of another device.
  late ({String was, String text})? _typed = switch (widget.scope?.typed.text) {
    null => null,
    final text => (was: widget.amountText, text: text),
  };

  /// The last change that was sent.
  Command? _sent;

  /// The data shows that [_sent] is there, so nothing is unknown any more.
  bool get _isSentApplied => switch (_sent) {
    null => false,
    final sent => _isApplied(sent),
  };

  bool get _isEvent => widget.now.content is YearlyEvent;

  bool get _isPot =>
      widget.now.content is Goal || widget.now.content is Cushion;

  List<_Choice> get _choices => [
    if (_isEvent && !widget.oneOffs.isCarried(widget.item)) _Choice.move,
    _Choice.amount,
    // A payment is skipped on its own screen.
    if (_isEvent || _isPot || widget.now.content is PeopleLine) _Choice.skip,
  ];

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _handleChange() => setState(() {});

  void _handleAmount(String text) {
    widget.scope?.typed.text = text;
    setState(
      () => _typed = (was: _typed?.was ?? widget.amountText, text: text),
    );
  }

  Future<void> _send(Command command) {
    setState(() => _sent = command);

    return widget.data.submit(command);
  }

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final _OneOffForm(
      :data,
      :currency,
      :scope,
      :item,
      :now,
      :oneOffs,
      :feed,
      :today,
      :offline,
    ) = widget;

    if (oneOffs.periodId != _periodId) {
      return ScreenLayout(
        header: BackHeader(title: now.name),
        children: [
          ?scope?.question,
          EmptyState(title: texts.oneOffGone, text: texts.oneOffGoneText),
        ],
      );
    }

    final amount = AmountField.parse(
      _typed?.text ?? widget.amountText,
      currency,
    );
    final reason = _reason.text.trim();
    final day = _isEvent ? oneOffs.dayOf(item) : null;
    final planned = now.planned;
    final missing = switch (_choice) {
      _Choice.move when _day == null => texts.eventDateMissing,
      _Choice.move when _day == day && !now.isSkipped => texts.planUnchanged,
      _Choice.skip when now.isSkipped => texts.planUnchanged,
      _Choice.amount when amount == null => texts.payoutItemMissing,
      _Choice.amount when amount == now.amount => texts.planUnchanged,
      _ => null,
    };
    Command Function(CommandId id) to(
      DeviationChange change, {
      String? reason,
    }) =>
        (id) => SetDeviation(
          id,
          periodId: _periodId,
          item: item,
          change: change,
          reason: reason,
        );
    // Of the plan only the month can be known, a new day is a day.
    String text(LocalDate day) => occurrenceText(
      context,
      day == item.occurrence ? now.content as YearlyEvent : null,
      day,
      today: today,
    );

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : to(switch (_choice) {
              _Choice.move => MoveDate(_day!),
              _Choice.skip => const Skip(),
              _Choice.amount => SetAmount(amount!),
            }, reason: reason.isEmpty ? null : reason),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: now.name,
        subtitle: _periodText(texts),
      ),
      label: switch (_choice) {
        _Choice.move => texts.oneOffMoveEvent,
        _Choice.skip => _isPot ? texts.oneOffSkipPot : texts.oneOffSkipThis,
        _Choice.amount => texts.save,
      },
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      others: [
        if (planned != null && (now.isSkipped || now.amount != planned))
          (
            label: texts.oneOffBackToPlan(moneyText(context, planned)),
            command: to(SetAmount(planned)),
            isFilled: false,
          ),
        // Not to a day of a closed period.
        if ((item.occurrence, oneOffs.firstDay)
            case (final planned?, final first?)
            when _isEvent && day != planned && planned.compareTo(first) >= 0)
          (
            label: texts.oneOffBackTo(text(planned)),
            command: to(MoveDate(planned)),
            isFilled: false,
          ),
      ],
      fieldErrors: {'reason': texts.planReasonRefused},
      finalRefusal: _refusal,
      isApplied: _isApplied,
      send: _send,
      unconfirmedText: _isSentApplied
          ? null
          : planUnconfirmed(texts, isNew: false),
      unconfirmedLeave: _isSentApplied ? null : planLeave(texts, isNew: false),
      onSubmit: widget.onSubmit,
      onFailed: ({required isUnconfirmed}) {
        if (!isUnconfirmed) widget.onRefused();
      },
      onDone: () => closeWith(context, texts.oneOffSaved, true),
      builder: (errorOf, _) => [
        ?scope?.question,
        ?offline,
        ?_changed(context, text),
        CardGroup(
          children: [
            AppCard(
              child: CardFields(
                children: [
                  if (_choices.length > 1)
                    ChipField(
                      label: item.occurrence == null
                          ? texts.oneOffPeriod
                          : texts.oneOffTime,
                      chips: [
                        for (final choice in _choices)
                          Chip(
                            label: switch (choice) {
                              _Choice.move => texts.oneOffMove,
                              _Choice.skip => texts.oneOffSkip,
                              _Choice.amount => texts.oneOffAmount,
                            },
                            isSelected: choice == _choice,
                            onTap: () => setState(() => _choice = choice),
                          ),
                      ],
                    ),
                  if (_choice == _Choice.move)
                    DateField(
                      label: texts.oneOffNewDay,
                      value: _day,
                      initial: day,
                      today: today,
                      first: oneOffs.firstDay,
                      onChanged: (day) => setState(() => _day = day),
                    ),
                  if (_choice == _Choice.amount)
                    _Amount(
                      key: ValueKey(_typed?.was ?? widget.amountText),
                      text: _typed?.text ?? widget.amountText,
                      currency: currency,
                      hint: planned == null
                          ? null
                          : texts.payoutItemPlannedHint(
                              moneyText(context, planned),
                            ),
                      onChanged: _handleAmount,
                    ),
                  LabeledField(
                    label: texts.oneOffReason,
                    controller: _reason,
                    error: errorOf('reason'),
                    maxLines: 3,
                    onChanged: (_) => _handleChange(),
                  ),
                ],
              ),
            ),
            ?_tooMuch(context, amount),
            ?_effect(context, amount),
          ],
        ),
      ],
    );
  }

  bool _isApplied(Command command) {
    final _OneOffForm(:item, :now, :oneOffs) = widget;

    return switch ((command as SetDeviation).change) {
      Skip() => now.isSkipped,
      SetAmount(:final amount) => !now.isSkipped && now.amount == amount,
      MoveDate(:final date) => !now.isSkipped && oneOffs.dayOf(item) == date,
      ExtraContribution() => false,
    };
  }

  /// `Only for Dec 15 – Jan 14`.
  String _periodText(AppLocalizations texts) {
    final _OneOffForm(:feed, :today) = widget;
    final start = feed.current.start;
    final next = feed.canSpend.nextExpectedPayout;
    String text(LocalDate day) => dayText(context, day, today: today);

    return start == null || next == null || next.compareTo(today) <= 0
        ? texts.oneOffUntilPayout
        : texts.oneOffFor(
            text(start),
            text(dayOf(DateTime(next.year, next.month, next.day - 1))),
          );
  }

  /// Another device has marked it, or has opened the next period.
  Widget? _refusal(DomainError error) {
    final isGone = switch (error.code) {
      DomainErrorCode.closedPeriodsNotRewritten ||
      DomainErrorCode.notFound => true,
      DomainErrorCode.invalidPayload =>
        error.params['field'] != 'payload.reason',
      _ => false,
    };
    final texts = AppLocalizations.of(context);

    return isGone
        ? Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.bad,
              title: texts.oneOffGone,
              text: texts.oneOffGoneText,
            ),
          )
        : null;
  }

  /// What was changed in this period before. Null when it is as in the plan.
  Widget? _changed(
    BuildContext context,
    String Function(LocalDate day) dayText,
  ) {
    final texts = AppLocalizations.of(context);
    final _OneOffForm(:item, :now, :oneOffs) = widget;
    final _Now(:amount, :planned, :isSkipped) = now;
    final occurrence = item.occurrence;
    final day = _isEvent ? oneOffs.dayOf(item) : null;
    final change = oneOffs.changeOf(item);
    final isChanged = isSkipped || planned != null && amount != planned;
    final isMoved = day != occurrence && _isEvent;
    final lines = [
      if (isSkipped)
        texts.oneOffNowSkipped
      else if (isChanged)
        texts.oneOffNowAmount(
          moneyText(context, amount),
          moneyText(context, planned!),
        ),
      if (isMoved) texts.oneOffMoved(dayText(occurrence!), dayText(day!)),
    ];
    final reasons = [
      if (isChanged) ?change?.reason,
      if (isMoved) ?oneOffs.moveOf(item)?.reason,
    ];

    return lines.isEmpty
        ? null
        : WarningBlock(
            tone: Tone.info,
            title: lines.join('\n'),
            text: reasons.isEmpty
                ? null
                : reasons.map(texts.planReasonSaid).join('\n'),
          );
  }

  /// A contribution above what the payout has left.
  Widget? _tooMuch(BuildContext context, Money? amount) {
    final texts = AppLocalizations.of(context);
    final free = widget.feed.current.allocation?.free;
    if (!_isPot ||
        _choice != _Choice.amount ||
        amount == null ||
        free == null) {
      return null;
    }

    final more = amount - widget.now.amount;
    final over = free.isNegative ? more : more - free;

    return more.minor > 0 && over.minor > 0
        ? WarningBlock(
            tone: Tone.warn,
            title: texts.oneOffTooMuch(moneyText(context, over)),
            text: texts.oneOffTooMuchText,
          )
        : null;
  }

  /// What it does, and that the plan stays. Null until a new day is chosen.
  Widget? _effect(BuildContext context, Money? amount) {
    final texts = AppLocalizations.of(context);
    final _Now(:content, :deposited) = widget.now;
    final day = _day;
    final title = switch (_choice) {
      _Choice.move when day == null => null,
      _Choice.move => _movesTo(texts, day!),
      _Choice.skip => texts.oneOffNothing,
      _Choice.amount => texts.oneOffPlan,
    };
    final next = _choice == _Choice.skip
        ? Money(0, widget.currency)
        : amount ?? widget.now.amount;

    return title == null
        ? null
        : WarningBlock(
            tone: Tone.info,
            icon: Icons.flag_outlined,
            title: title,
            text: [
              _later(texts, content, next),
              if (deposited != null && deposited.minor > next.minor)
                texts.oneOffDeposited(moneyText(context, deposited)),
            ].join(' '),
          );
  }

  String _movesTo(AppLocalizations texts, LocalDate day) {
    final _OneOffForm(:feed, :today) = widget;
    final next = feed.canSpend.nextExpectedPayout;
    if (next == null || day.compareTo(next) < 0) return texts.oneOffStays;

    final payouts = [
      for (final PayoutView(:expectedDate) in feed.payouts) expectedDate,
    ];
    final start = payouts.where((date) => date.compareTo(day) <= 0).lastOrNull;
    final isAhead =
        start == null ||
        start == payouts.last &&
            day.compareTo(inNextMonth(start, start.day)) >= 0;

    return isAhead
        ? texts.oneOffMovesLater
        : texts.oneOffMovesTo(dayText(context, start, today: today));
  }

  /// What the next ones are like when this one is [amount].
  String _later(AppLocalizations texts, PlanItemData content, Money amount) {
    final _Now(amount: now, :planned) = widget.now;
    final change = amount.minor - (planned ?? now).minor;

    return switch (content) {
      YearlyEvent(repeats: true) => texts.oneOffYears,
      YearlyEvent() => texts.paymentPlanSame,
      MandatoryPayment() => texts.oneOffNextPayments,
      Goal(date: != null) when change != 0 =>
        change < 0 ? texts.oneOffCatchUp : texts.oneOffLighter,
      Goal() when change < 0 =>
        '${texts.oneOffGoalLater} ${texts.oneOffNextContributions}',
      Goal() || Cushion() => texts.oneOffNextContributions,
      _ => _again(texts),
    };
  }

  /// When the amount of the plan comes back.
  String _again(AppLocalizations texts) {
    final _OneOffForm(:feed, :today, :now) = widget;
    final next = feed.canSpend.nextExpectedPayout;
    if (now.later == null) return texts.paymentPlanSame;

    final amount = moneyText(context, now.later!);

    return next!.compareTo(today) <= 0
        ? texts.oneOffAgain(amount)
        : texts.oneOffAgainFrom(dayText(context, next, today: today), amount);
  }
}

/// The field of the amount, which begins with [text].
class _Amount extends StatefulWidget {
  const _Amount({
    required this.text,
    required this.currency,
    required this.hint,
    required this.onChanged,
    super.key,
  });

  final String text;
  final Currency currency;
  final String? hint;
  final ValueChanged<String> onChanged;

  @override
  State<_Amount> createState() => _AmountState();
}

class _AmountState extends State<_Amount> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AmountField(
    label: AppLocalizations.of(context).entryAmount,
    controller: _controller,
    currency: widget.currency,
    hint: widget.hint,
    textInputAction: TextInputAction.next,
    onChanged: (_) => widget.onChanged(_controller.text),
  );
}
