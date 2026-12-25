import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../leave_form_screen.dart';
import '../money_text.dart';
import '../plan/date_field.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'priority_text.dart';

/// What a short payout is spent on first (UC-6.6). The lines are dragged, or
/// moved with buttons.
class PrioritiesScreen extends StatefulWidget {
  const PrioritiesScreen({
    required this.data,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  @override
  State<PrioritiesScreen> createState() => _PrioritiesScreenState();
}

class _PrioritiesScreenState extends State<PrioritiesScreen> {
  final _reason = TextEditingController();

  /// Of the user. Null until something is moved.
  List<PriorityRef>? _order;

  /// The saved one that [_order] was made from.
  List<PriorityRef>? _base;

  /// Null: the day that is offered first.
  LocalDate? _from;

  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _handleMove(
    List<PriorityRef> shown,
    List<PriorityRef> saved,
    int from,
    int to,
    String name,
  ) {
    final order = [...shown];
    order.insert(to, order.removeAt(from));

    setState(() {
      _base ??= saved;
      _order = order;
    });
    SemanticsService.sendAnnouncement(
      View.of(context),
      AppLocalizations.of(context).priorityPlace(name, to + 1, order.length),
      Directionality.of(context),
    );
  }

  /// Of the other device.
  void _handleTheirs() => setState(() {
    _order = null;
    _base = null;
  });

  void _handleMine(List<PriorityRef> saved) => setState(() => _base = saved);

  @override
  Widget build(BuildContext context) {
    final PrioritiesScreen(:data, :timeZone) = widget;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final texts = AppLocalizations.of(context);
          final all = items.data;

          return shown == null || all == null
              ? ScreenLayout(
                  header: BackHeader(title: texts.priorities),
                  children: [AppCard(child: Text(texts.devicesLoading))],
                )
              : _buildForm(context, shown, all);
        },
      ),
    );
  }

  Widget _buildForm(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items,
  ) {
    final texts = AppLocalizations.of(context);
    final PrioritiesScreen(:data) = widget;
    final feed = shown.feed;
    final today = dayOf(shown.now);
    List<PriorityRef> rank(List<PriorityRef> order) =>
        rankingOf(items, order, today, feed);

    final item = planItemOf<Priorities>(items, today);
    // Also one that is planned for later.
    final last = item?.versions.last;
    final saved = rank((last?.data as Priorities?)?.order ?? const []);
    final order = rank(_order ?? saved);
    final isSaved = listEquals(order, saved);

    if (_isUnconfirmed && _order != null && isSaved) {
      return DoneScreen(title: texts.priorities, text: texts.prioritiesSaved);
    }

    final isConflict =
        !isSaved && _base != null && !listEquals(rank(_base!), saved);
    final next = item == null
        ? today
        : changeFrom(item, feed?.canSpend.nextExpectedPayout, today);
    final lastFrom = last?.effectiveFrom;
    // An earlier one would be in force only until the last change.
    final from =
        _from ??
        (lastFrom != null && lastFrom.compareTo(next) > 0 ? lastFrom : next);
    final reason = _reason.text.trim();
    final missing = isConflict
        ? texts.prioritiesChoose
        : isSaved
        ? texts.planUnchanged
        : item != null && reason.isEmpty
        ? texts.planReasonMissing
        : null;
    final content = Priorities(order);
    final names = {
      for (final ref in order) ref: priorityName(texts, items, ref),
    };

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : (id) => item == null
                ? AddPlanItem(id, data: content, effectiveFrom: from)
                : RevisePlanItem(
                    id,
                    itemId: item.id,
                    data: content,
                    effectiveFrom: from,
                    reason: reason,
                  ),
      missing: missing,
      header: (_) => BackHeader(
        onBack: () => Navigator.of(context).maybePop(),
        title: texts.priorities,
        subtitle: texts.prioritiesNote,
      ),
      label: texts.prioritiesSave,
      runningLabel: texts.saving,
      staysAboveKeyboard: true,
      fieldErrors: {
        'reason': texts.planReasonRefused,
        'kind': texts.prioritiesRace,
      },
      // Its answer closes the screen.
      onSubmit: () => setState(() => _isUnconfirmed = false),
      onFailed: ({required isUnconfirmed}) =>
          setState(() => _isUnconfirmed = isUnconfirmed),
      unconfirmedText: item == null ? texts.planUnconfirmed : null,
      unconfirmedLeave: item == null
          ? (_) => LeaveFormScreen(
              warning: texts.potLeaveWarning,
              text: texts.accountLeaveWarningText,
            )
          : null,
      finalRefusal: (error) => planRefusal(texts, error),
      onDone: () => closeWith(context, texts.prioritiesSaved),
      builder: (errorOf, _) => [
        if (isConflict)
          Semantics(
            liveRegion: true,
            child: WarningBlock(
              tone: Tone.warn,
              title: texts.prioritiesChanged,
              text: texts.prioritiesThere(
                [
                  for (final (index, ref) in saved.indexed)
                    '${index + 1}. ${names[ref]}',
                ].join(', '),
              ),
              actions: [
                TextButton(
                  onPressed: _handleTheirs,
                  child: Text(texts.prioritiesTheirs),
                ),
                TextButton(
                  onPressed: () => _handleMine(saved),
                  child: Text(texts.prioritiesMine),
                ),
              ],
            ),
          )
        else if (errorOf('kind') case final error?)
          Semantics(
            liveRegion: true,
            child: WarningBlock(tone: Tone.warn, title: error),
          )
        else
          WarningBlock(
            tone: Tone.info,
            title: texts.prioritiesCalm,
            text: texts.prioritiesCut,
          ),
        AppCard(
          hasRows: true,
          child: ReorderableListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) =>
                _handleMove(order, saved, from, to, names[order[from]]!),
            children: [
              for (final (index, ref) in order.indexed)
                _PriorityRow(
                  key: ValueKey(ref),
                  index: index,
                  count: order.length,
                  name: names[ref]!,
                  amount: ref.kind == PriorityKind.events
                      ? texts.priorityByDate
                      : switch (_amountOf(feed, ref)) {
                          null => null,
                          final amount => moneyText(context, amount),
                        },
                  onMove: (to) =>
                      _handleMove(order, saved, index, to, names[ref]!),
                ),
            ],
          ),
        ),
        if (item != null && !isSaved)
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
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
                  onChanged: () => setState(() {}),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// What it takes from the next payout. Null when there is nothing.
  static Money? _amountOf(FeedView? feed, PriorityRef ref) {
    if (feed == null) return null;

    final kind = switch (ref.kind) {
      PriorityKind.payments => PayoutDeductionKind.payments,
      PriorityKind.everyday => PayoutDeductionKind.everyday,
      PriorityKind.line => PayoutDeductionKind.line,
      _ => null,
    };
    if (kind != null) {
      final amount = feed.payouts.firstOrNull?.deductions
          .where((deduction) => deduction.kind == kind)
          .firstOrNull
          ?.amount;

      return amount == null ? null : Money(amount.minor.abs(), amount.currency);
    }

    final target = ref.itemId == null
        ? SavingsTarget.cushion
        : SavingsTarget.goal(ref.itemId!);
    final contribution = feed.savings
        .where((view) => view.target == target)
        .firstOrNull
        ?.contribution;

    return contribution?.minor == 0 ? null : contribution;
  }
}

class _PriorityRow extends StatelessWidget {
  const _PriorityRow({
    required this.index,
    required this.count,
    required this.name,
    required this.amount,
    required this.onMove,
    super.key,
  });

  final int index;
  final int count;
  final String name;
  final String? amount;
  final ValueChanged<int> onMove;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);

    // A long press: a swipe over the names scrolls the screen.
    final line = ReorderableDelayedDragStartListener(
      index: index,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSize.touchTarget),
        color: Colors.transparent,
        child: Row(
          spacing: AppSpace.inline,
          children: [
            ReorderableDragStartListener(
              index: index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Container(
                  height: AppSize.touchTarget,
                  color: Colors.transparent,
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    size: 24,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Semantics(
                label: [
                  texts.priorityPlace(name, index + 1, count),
                  ?amount,
                ].join(', '),
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WholeWords(
                      '${index + 1}. $name',
                      style: textTheme.bodyLarge!,
                    ),
                    if (amount case final amount?)
                      Text(
                        amount,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final buttons = [
      IconButton(
        onPressed: index == 0 ? null : () => onMove(index - 1),
        tooltip: texts.priorityUp(name),
        icon: const Icon(Icons.keyboard_arrow_up_rounded),
      ),
      IconButton(
        onPressed: index == count - 1 ? null : () => onMove(index + 1),
        tooltip: texts.priorityDown(name),
        icon: const Icon(Icons.keyboard_arrow_down_rounded),
      ),
    ];
    // Beside large letters the buttons leave no room for the name.
    final isLarge = MediaQuery.textScalerOf(context).scale(1) > 1.3;

    return Material(
      color: colorScheme.surface,
      child: isLarge
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                line,
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: buttons,
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: line),
                ...buttons,
              ],
            ),
    );
  }
}
