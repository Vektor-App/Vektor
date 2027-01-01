import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../chip.dart';
import '../chip_field.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../money_text.dart';
import '../plan/plan_item_name.dart';
import '../plan/plan_note.dart';
import '../plan/reason_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_text.dart';

/// Asks before a goal is archived or deleted, and where its money goes. Closes
/// with true when it is done (UC-25).
class ClosePotScreen extends StatefulWidget {
  const ClosePotScreen({
    required this.data,
    required this.timeZone,
    required this.goalId,
    this.isDeletion = false,
    this.isSpent = false,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final String goalId;

  /// Else it can be restored.
  final bool isDeletion;

  /// The spending that was saved a moment ago has emptied it.
  final bool isSpent;

  @override
  State<ClosePotScreen> createState() => _ClosePotScreenState();
}

class _ClosePotScreenState extends State<ClosePotScreen> {
  final _reason = TextEditingController();

  /// Where its money goes. Null: not chosen yet.
  ({MoveToKind kind, String? goalId})? _place;

  /// The server knows of money in it that this device does not.
  var _hasMoreMoney = false;

  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _handleSend(Command command) async {
    try {
      await widget.data.submit(command);
    } on DomainError catch (error) {
      if (error.code == DomainErrorCode.moveToRequired && mounted) {
        setState(() {
          _hasMoreMoney = true;
          _place = null;
        });
      }

      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: widget.data.planItems,
    builder: (_, items) => StreamBuilder(
      stream: widget.data.transferRules,
      builder: (_, rules) => FeedDataBuilder(
        data: widget.data,
        timeZone: widget.timeZone,
        builder: (context, shown) {
          final texts = AppLocalizations.of(context);
          final all = items.data;
          final saved = rules.data;
          final item = all
              ?.where((item) => item.id == widget.goalId)
              .firstOrNull;

          if (shown == null || all == null || saved == null || item == null) {
            return ScreenLayout(
              header: BackHeader(title: _title(texts)),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          if (_isUnconfirmed && (item.isArchived || item.deletedFrom != null)) {
            return DoneScreen(title: _title(texts), text: _done(texts));
          }

          return _build(
            context,
            shown,
            all,
            hasRule: saved.any(
              (rule) => rule.target == SavingsTarget.goal(widget.goalId),
            ),
          );
        },
      ),
    ),
  );

  String _title(AppLocalizations texts) =>
      widget.isDeletion ? texts.potDeleteTitle : texts.potCloseTitle;

  String _done(AppLocalizations texts) =>
      widget.isDeletion ? texts.potDeleted : texts.potClosed;

  /// [hasRule]: a transfer rule sets aside for it.
  Widget _build(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items, {
    required bool hasRule,
  }) {
    final texts = AppLocalizations.of(context);
    final ClosePotScreen(:data, :goalId, :isDeletion, :isSpent) = widget;
    final name = potName(texts, items, goalId);
    final savings = shown.feed?.savings ?? const <SavingsView>[];
    final view = savings.where((view) => view.itemId == goalId).firstOrNull;
    final hasMoney = _hasMoreMoney || (view?.accumulated.minor ?? 0) > 0;
    final reason = _reason.text.trim();
    final place = _place;
    final missing = hasMoney && place == null
        ? texts.potMoveMissing
        : isDeletion && reason.isEmpty
        ? texts.planReasonMissing
        : null;
    final moveTo = hasMoney && place != null
        ? MoveTo(place.kind, goalId: place.goalId)
        : null;
    final from = planDay(shown.feed, dayOf(shown.now));
    final keep = isDeletion ? texts.endDeviceKeep : texts.potCloseKeep;

    return CommandForm(
      data: data,
      command: missing != null
          ? null
          : isDeletion
          ? (id) => DeletePlanItem(
              id,
              itemId: goalId,
              effectiveFrom: from,
              reason: reason,
              moveTo: moveTo,
            )
          : (id) => ArchiveGoal(id, goalId: goalId, moveTo: moveTo),
      missing: missing,
      send: _handleSend,
      header: (_) => BackHeader(title: _title(texts), subtitle: name),
      label: isDeletion ? texts.deleteAction : texts.potClose,
      runningLabel: isDeletion ? texts.deleteRunning : texts.saving,
      isDestructive: isDeletion,
      staysAboveKeyboard: isDeletion,
      fieldErrors: {if (isDeletion) 'reason': texts.planReasonRefused},
      finalRefusal: (error) => switch (error.code) {
        // It is asked below.
        DomainErrorCode.moveToRequired => const SizedBox.shrink(),
        DomainErrorCode.notFound => WarningBlock(
          tone: Tone.bad,
          title: texts.potCloseGone,
          text: hasMoney ? texts.potCloseGoneText : null,
        ),
        _ => null,
      },
      onSubmit: () => setState(() => _isUnconfirmed = false),
      onFailed: ({required isUnconfirmed}) =>
          setState(() => _isUnconfirmed = isUnconfirmed),
      onDone: () => closeWith(context, _done(texts), true),
      // Nobody has asked to archive it.
      mainAction: isSpent
          ? (label: keep, onPressed: () => Navigator.of(context).pop())
          : null,
      secondary: isSpent
          ? null
          : ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied
                  ? null
                  : () => Navigator.of(context).pop(),
              child: Text(keep),
            ),
      builder: (errorOf, _) => [
        if (isSpent)
          WarningBlock(
            tone: Tone.ok,
            title: texts.spendSaved,
            text: texts.potCloseSpent(name),
          ),
        if (hasMoney)
          AppCard(child: _buildPlace(context, shown, items, savings, view)),
        if (isDeletion)
          AppCard(
            child: ReasonField(
              controller: _reason,
              error: errorOf('reason'),
              onChanged: () => setState(() {}),
            ),
          ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.betweenCards,
            children: [
              Text(texts.potCloseText),
              if (hasRule)
                Text(isDeletion ? texts.potDeleteRules : texts.potCloseRules),
              Text(isDeletion ? texts.potDeleteClosed : texts.potCloseHistory),
              if (isDeletion)
                Text(texts.potDeleteFinal)
              else
                Text(hasMoney ? texts.potCloseLaterEmpty : texts.potCloseLater),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPlace(
    BuildContext context,
    FeedData shown,
    List<PlanItem> items,
    List<SavingsView> savings,
    SavingsView? view,
  ) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    final amount = view?.accumulated;
    final ending = {
      for (final item in items)
        if (item.deletedFrom != null) item.id,
    };
    final others = [
      for (final other in savings)
        if (other.itemId != widget.goalId && !ending.contains(other.itemId))
          other,
    ];
    final place = _place;
    final target = others
        .where(
          (other) =>
              place != null &&
              place.kind != MoveToKind.release &&
              other.target.itemId == place.goalId,
        )
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.betweenFields,
      children: [
        if (amount != null && amount.minor > 0)
          Text(
            texts.potMoveAmount(moneyText(context, amount)),
            style: textTheme.titleMedium,
          ),
        ChipField(
          label: texts.potMoveWhere,
          chips: [
            for (final other in others)
              Chip(
                label: targetName(texts, items, other.target),
                isSelected: other == target,
                onTap: () => setState(
                  () => _place = other.target.itemId == null
                      ? (kind: MoveToKind.cushion, goalId: null)
                      : (kind: MoveToKind.goal, goalId: other.itemId),
                ),
              ),
            Chip(
              label: texts.potMoveRelease,
              isSelected: place?.kind == MoveToKind.release,
              onTap: () => setState(
                () => _place = (kind: MoveToKind.release, goalId: null),
              ),
            ),
          ],
        ),
        if (place?.kind == MoveToKind.release)
          Text(texts.potMoveReleaseText)
        else if (target != null && amount != null) ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(targetName(texts, items, target.target)),
              BecameText(
                was: moneyText(context, target.accumulated),
                became: moneyText(context, target.accumulated + amount),
                style: textTheme.bodyLarge!,
              ),
            ],
          ),
          // The app moves nothing in the bank.
          if (target.accountId != view!.accountId)
            Text(
              texts.potMoveBank(
                accountName(texts, shown.accounts, view.accountId),
                accountName(texts, shown.accounts, target.accountId),
              ),
            ),
        ],
      ],
    );
  }
}

/// Asks whether to archive the goal that a purchase has emptied. [saved] is what
/// the purchase was from.
Future<void> offerClosing(
  NavigatorState navigator,
  UserData data,
  Assignment saved, {
  required String timeZone,
}) async {
  if (saved is! FromGoal) return;

  final goalId = saved.goalId;
  final feed = await data.feed.first;
  final items = await data.planItems.first;
  final view = feed.view?.savings
      .where((view) => view.itemId == goalId)
      .firstOrNull;
  final isEnding = items.any(
    (item) => item.id == goalId && item.deletedFrom != null,
  );
  if (view?.accumulated.minor != 0 || isEnding || !navigator.mounted) return;

  await navigator.push(
    MaterialPageRoute<bool>(
      builder: (_) => ClosePotScreen(
        data: data,
        timeZone: timeZone,
        goalId: goalId,
        isSpent: true,
      ),
    ),
  );
}
