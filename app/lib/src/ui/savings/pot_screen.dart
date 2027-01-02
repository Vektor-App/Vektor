import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../assign/paid_with_screen.dart';
import '../entry/entry_screen.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../pill.dart';
import '../plan/date_field.dart';
import '../plan/change_scope.dart';
import '../plan/one_off_screen.dart';
import '../plan/plan_note.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';
import 'cushion_form_screen.dart';
import 'goal_form_screen.dart';
import 'pot_deletion.dart';
import 'pot_history.dart';
import 'savings_bar.dart';
import 'savings_text.dart';

/// A goal or the cushion: how it goes and what came to it (UC-6).
class PotScreen extends StatelessWidget {
  const PotScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.itemId,
    this.from,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String itemId;

  /// The day that a change of the plan begins with. Null: that of the next
  /// payout.
  final LocalDate? from;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (_, planItems) => FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        final texts = AppLocalizations.of(context);
        final items = planItems.data;
        if (shown == null || items == null) {
          return ScreenLayout(
            header: BackHeader(title: texts.savings),
            children: [AppCard(child: Text(texts.devicesLoading))],
          );
        }

        final feed = shown.feed;
        final view = feed?.savings
            .where((view) => view.itemId == itemId)
            .firstOrNull;
        if (feed != null && view != null) {
          return _build(context, shown, feed, view, items);
        }

        return ScreenLayout(
          header: BackHeader(title: texts.savings),
          children: [
            if (shown.offlineSince != null) OfflineMark(shown: shown),
            if (feed == null)
              NoFeedBlock(
                isUnreadable: shown.isUnreadable,
                data: data,
                currency: currency,
                timeZone: timeZone,
              )
            else
              EmptyState(title: texts.potGone, text: texts.planGoneText),
          ],
        );
      },
    ),
  );

  Widget _build(
    BuildContext context,
    FeedData shown,
    FeedView feed,
    SavingsView view,
    List<PlanItem> items,
  ) {
    final texts = AppLocalizations.of(context);
    final today = dayOf(shown.now);
    final isOffline = shown.offlineSince != null;
    final isCushion = view.target.itemId == null;
    final item = items.where((item) => item.id == itemId).firstOrNull;
    final deletedFrom = item?.deletedFrom;
    Widget form({
      GoalKind? kind,
      LocalDate? date,
      bool isAmountFirst = false,
      Scope? scope,
    }) => isCushion
        ? CushionFormScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            item: item,
            from: from,
            scope: scope,
          )
        : GoalFormScreen(
            data: data,
            currency: currency,
            timeZone: timeZone,
            item: item,
            kind: kind,
            date: date,
            isAmountFirst: isAmountFirst,
            from: from,
            scope: scope,
          );
    void open(Widget screen) =>
        Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => screen));
    void handlePlan({
      GoalKind? kind,
      LocalDate? date,
      bool isAmountFirst = false,
    }) => open(form(kind: kind, date: date, isAmountFirst: isAmountFirst));
    Future<void> handleMoveDate() async {
      final date = await pickDay(
        context,
        initial: view.date!,
        today: today,
        first: today,
      );

      if (date != null && context.mounted) handlePlan(date: date);
    }

    Future<void> handleRecord() => openTransfer(
      context,
      data: data,
      currency: currency,
      timeZone: timeZone,
      toId: view.accountId,
      target: view.target,
      amount: view.left,
    );

    final account = shown.accounts
        .where((account) => account.id == view.accountId)
        .firstOrNull;
    final isReached = view.status == SavingsStatus.reached;
    Future<void> handleSpend() async {
      await openPurchase(
        context,
        data: data,
        currency: currency,
        timeZone: timeZone,
        account: account!,
        target: view.target,
        amount: isReached ? view.accumulated : null,
      );
      final feed = (await data.feed.first).view;

      // It was closed after the purchase.
      if (feed != null &&
          feed.savings.every((view) => view.itemId != itemId) &&
          context.mounted &&
          ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop();
      }
    }

    final hasContribution =
        feed.current.kind == PeriodKind.regular &&
        item?.at(today) != null &&
        (view.contribution.minor > 0 || (view.planned?.minor ?? 0) > 0);
    void handleEdit() => open(
      hasContribution
          ? ChangeScope(
              title: targetName(texts, items, view.target),
              once: [
                (
                  label: texts.oneOffPeriodOnly,
                  form: (scope) => OneOffScreen(
                    data: data,
                    currency: currency,
                    timeZone: timeZone,
                    itemId: itemId,
                    scope: scope,
                  ),
                ),
              ],
              plan: (label: texts.inPlan, form: (scope) => form(scope: scope)),
            )
          : form(),
    );

    final edit = isOffline || item == null || deletedFrom != null
        ? null
        : handleEdit;
    final record = isOffline || deletedFrom != null ? null : handleRecord;
    final spend = isOffline || account == null || deletedFrom != null
        ? null
        : handleSpend;
    final spendLabel = isCushion ? texts.potTakeOut : texts.potPurchase;
    final hasMoney = view.accumulated.minor > 0;
    final isDue = view.left.minor > 0;
    final isPast = view.status == SavingsStatus.deadlinePassed;

    return ScreenLayout(
      header: BackHeader(
        title: targetName(texts, items, view.target),
        subtitle: switch (view) {
          SavingsView(:final date?) => texts.potByDate(
            dayText(context, date, today: today),
          ),
          _ when isCushion => texts.cushionWhat,
          _ => texts.potAsap,
        },
      ),
      actions: [
        if (isOffline)
          ButtonNote(texts.savingsOffline)
        else if (isDue)
          ButtonNote(texts.potRecordHint),
        if (isPast) ...[
          MainButton(
            label: texts.potNewDate,
            onPressed: edit == null ? null : handlePlan,
          ),
          SecondaryButton(
            label: texts.potGoOn,
            onPressed: edit == null
                ? null
                : () => handlePlan(kind: GoalKind.asap),
          ),
        ] else if (isDue)
          MainButton(label: texts.potRecord, onPressed: record)
        else ...[
          if (isReached) MainButton(label: spendLabel, onPressed: spend),
          SecondaryButton(label: texts.potRecord, onPressed: record),
        ],
        if (hasMoney && !isReached)
          SecondaryButton(label: spendLabel, onPressed: spend),
        TextButton(onPressed: edit, child: Text(texts.potEdit)),
        if (deletedFrom == null)
          PotDeletion(
            data: data,
            currency: currency,
            timeZone: timeZone,
            itemId: itemId,
            target: view.target,
            isOffline: isOffline,
          ),
      ],
      children: [
        if (isOffline) OfflineMark(shown: shown),
        if (deletedFrom != null)
          PlannedDeletion(day: deletedFrom, today: today),
        CardGroup(
          children: [
            _Accumulated(view: view),
            ?_state(
              context,
              view,
              today,
              onMoveDate: edit == null ? null : handleMoveDate,
              onReduce: edit == null
                  ? null
                  : () => handlePlan(isAmountFirst: true),
            ),
          ],
        ),
        _Facts(
          view: view,
          accountName: accountName(texts, shown.accounts, view.accountId),
          isInitial: feed.current.kind == PeriodKind.initial,
          today: today,
        ),
        PotHistory(
          data: data,
          currency: currency,
          timeZone: timeZone,
          target: view.target,
          shown: shown,
          items: items,
        ),
      ],
    );
  }

  /// How it goes, and what can be done. Null when there is nothing to say.
  Widget? _state(
    BuildContext context,
    SavingsView view,
    LocalDate today, {
    required VoidCallback? onMoveDate,
    required VoidCallback? onReduce,
  }) {
    final texts = AppLocalizations.of(context);
    final SavingsView(:status, :date, :accumulated, :size) = view;
    final day = date == null ? '' : dayText(context, date, today: today);

    return switch (status) {
      SavingsStatus.building when date != null && view.forecast != null =>
        WarningBlock(tone: Tone.ok, title: texts.potOnTrack(day)),
      SavingsStatus.building || SavingsStatus.recovering => null,
      SavingsStatus.notOnTrack => WarningBlock(
        tone: Tone.bad,
        title: texts.potNotOnTrack(day),
        text: shortfallText(context, view.shortfall, today: today),
        actions: [
          TextButton(onPressed: onMoveDate, child: Text(texts.potMoveDate)),
          TextButton(onPressed: onReduce, child: Text(texts.potReduce)),
        ],
      ),
      SavingsStatus.reached => WarningBlock(
        tone: Tone.ok,
        icon: Icons.flag_outlined,
        title: texts.potReached,
        text: texts.potReachedText,
      ),
      SavingsStatus.deadlinePassed => WarningBlock(
        tone: Tone.warn,
        title: texts.potDeadline(
          moneyText(context, accumulated),
          moneyText(context, size),
        ),
        text: texts.potDeadlineText,
      ),
      SavingsStatus.full => WarningBlock(
        tone: Tone.ok,
        icon: Icons.flag_outlined,
        title: texts.cushionFull,
        text: texts.cushionFullText,
      ),
    };
  }
}

class _Accumulated extends StatelessWidget {
  const _Accumulated({required this.view});

  final SavingsView view;

  @override
  Widget build(BuildContext context) => SunBlock(
    child: Builder(
      builder: (context) {
        final texts = AppLocalizations.of(context);
        final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
        final SavingsView(:accumulated, :size) = view;
        final status = statusOf(texts, view);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.inline,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpace.inline,
                    children: [
                      WholeWords(
                        texts.potAccumulated,
                        style: textTheme.titleMedium!,
                      ),
                      if (status case (:final label, :final tone))
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Pill(label: label, tone: tone),
                        ),
                    ],
                  ),
                  MainNumber(
                    amount: accumulated,
                    style: textTheme.displayMedium,
                  ),
                  Text(
                    texts.savingsOf(moneyText(context, size)),
                    style: textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
            SavingsBar(
              accumulated: accumulated,
              size: size,
              color: colorScheme.onSurface,
              rest: colorScheme.onSurface.withValues(alpha: 0.25),
            ),
          ],
        );
      },
    ),
  );
}

class _Facts extends StatelessWidget {
  const _Facts({
    required this.view,
    required this.accountName,
    required this.isInitial,
    required this.today,
  });

  final SavingsView view;
  final String accountName;

  /// The first payout has not come yet: there are no contributions.
  final bool isInitial;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final SavingsView(
      :status,
      :contribution,
      :planned,
      :payoutsLeft,
      :forecast,
    ) = view;
    final isOther = planned != null && planned != contribution && !isInitial;
    final isReached = status == SavingsStatus.reached;
    final state = contributionOf(context, view);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          for (final (label, value) in [
            (texts.entryAccount, accountName),
            if (!isReached)
              (
                texts.potPeriod,
                isInitial
                    ? texts.potStartsLater
                    : isOther && contribution.minor == 0
                    ? texts.potSkipped
                    : state == null
                    ? moneyText(context, contribution)
                    : texts.potPeriodState(
                        moneyText(context, contribution),
                        state.label,
                      ),
              ),
            if (isOther && !isReached)
              (texts.inPlan, moneyText(context, planned)),
            if (payoutsLeft != null && !isReached)
              (texts.potPayoutsLeft, '$payoutsLeft'),
            if (forecast != null && !isReached && status != SavingsStatus.full)
              (
                view.target.itemId == null
                    ? texts.cushionFullOn
                    : texts.potReachedOn,
                forecastText(context, forecast, today: today),
              ),
          ])
            EndLine(
              label: label,
              style: textTheme.bodyMedium!.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              end: Text(value, style: textTheme.bodyLarge),
            ),
        ],
      ),
    );
  }
}
