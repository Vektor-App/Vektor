import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/period.dart';
import '../../local/plan_row.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../history/history_road.dart';
import '../savings/savings_text.dart';
import '../screen_layout.dart';
import 'plan_item_text.dart';
import 'plan_items.dart';
import '../savings/priority_text.dart';
import 'undo_screen.dart';

/// Every change of the plan, the last one first (UC-10).
class PlanHistoryScreen extends StatelessWidget {
  const PlanHistoryScreen({
    required this.data,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planHistory,
      builder: (_, history) => StreamBuilder(
        stream: data.periods,
        builder: (_, periods) => FeedDataBuilder(
          data: data,
          timeZone: timeZone,
          builder: (context, shown) {
            final rows = history.data;
            final closed = periods.data;
            final header = BackHeader(
              title: texts.planHistory,
              subtitle: texts.planNote,
            );

            if (shown == null || rows == null || closed == null) {
              return ScreenLayout(
                header: header,
                children: [AppCard(child: Text(texts.devicesLoading))],
              );
            }

            return ScreenLayout(
              header: header,
              children: [
                if (shown.offlineSince != null) OfflineMark(shown: shown),
                HistoryRoad(events: _events(context, rows, closed, shown)),
              ],
            );
          },
        ),
      ),
    );
  }

  List<RoadEvent> _events(
    BuildContext context,
    List<PlanRow> rows,
    List<Period> periods,
    FeedData shown,
  ) {
    final texts = AppLocalizations.of(context);
    final isLoaded = data.isLoaded;
    // Until then the closed periods are not known.
    final undoable = isLoaded
        ? undoableVersions(rows, periods)
        : const <String>{};
    final items = planItemsOf(rows);
    final closedGoals = {
      for (final item in items)
        if (isClosedGoal(item, shown.feed)) item.id,
    };
    final known = [
      for (final row in rows)
        if (planDataName(texts, row.version.data ?? row.was) case final name?)
          (row, name),
    ];

    return [
      for (final (index, (row, name)) in known.indexed)
        _event(
          context,
          row,
          name,
          shown,
          items,
          undoable.contains(row.version.id) && !closedGoals.contains(row.itemId)
              ? TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => UndoScreen(
                        data: data,
                        timeZone: timeZone,
                        itemId: row.itemId,
                        versionId: row.version.id,
                      ),
                    ),
                  ),
                  child: Text(
                    texts.undo,
                    semanticsLabel: texts.planUndoOf(name),
                  ),
                )
              : index == 0 && isLoaded && undoable.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(left: AppCard.rowPadding),
                  child: ButtonNote(texts.planUndoNote),
                )
              : null,
        ),
    ];
  }

  RoadEvent _event(
    BuildContext context,
    PlanRow row,
    String name,
    FeedData shown,
    List<PlanItem> items,
    Widget? action,
  ) {
    final texts = AppLocalizations.of(context);
    final (:version, :was, :goalDates, :reason, :madeAt, itemId: _, seq: _) =
        row;
    final PlanVersion(:kind, data: became, :effectiveFrom) = version;
    final List<Account> accounts = shown.allAccounts;
    final today = dayOf(shown.now);
    final day = dayOf(inTimeZone(madeAt, timeZone));
    final dayMade = dayText(context, day, today: today);
    final change = planDataChange(context, was, became, accounts, today);
    final only = became ?? was;

    return RoadEvent(
      title: switch (kind) {
        PlanVersionKind.added => texts.planHistoryAdded(name),
        PlanVersionKind.changed => name,
        PlanVersionKind.deleted => texts.planHistoryDeleted(name),
        PlanVersionKind.undo => texts.planHistoryUndone(name),
      },
      time: kind == PlanVersionKind.undo || effectiveFrom == day
          ? dayMade
          : texts.planChangedFrom(
              dayMade,
              dayText(context, effectiveFrom, today: today),
            ),
      change: change,
      value: change != null || only == null
          ? null
          : only is Priorities
          ? orderText(texts, items, only)
          : planDataText(context, only, accounts, today),
      dates: _datesOf(context, goalDates, today),
      text: reason == null ? null : texts.planReasonSaid(reason),
      action: action,
      isMuted: kind == PlanVersionKind.undo,
    );
  }

  /// When the goal is reached. Null when that has not changed.
  static RoadChange? _datesOf(
    BuildContext context,
    GoalDates? dates,
    LocalDate today,
  ) {
    if (dates case GoalDates(:final before?, :final after?)) {
      final was = forecastText(context, before, today: today);
      final became = forecastText(context, after, today: today);

      return was == became ? null : (was: was, became: became);
    }

    return null;
  }
}

/// The ids of the versions that can be undone: the last one of each item, when
/// no period was closed after it.
Set<String> undoableVersions(List<PlanRow> rows, List<Period> periods) {
  final closings = [for (final period in periods) ?period.closedAt]..sort();
  final madeAt = {for (final row in rows) row.version.id: row.madeAt};

  return {
    for (final item in planItemsOf(rows))
      if (item.made.lastOrNull case PlanVersion(:final id))
        if (closings.isEmpty || madeAt[id]!.isAfter(closings.last)) id,
  };
}
