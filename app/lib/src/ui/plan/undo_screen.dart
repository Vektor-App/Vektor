import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/plan_row.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'plan_item_text.dart';
import 'plan_note.dart';

/// Asks before a change of the plan is undone: the undo itself cannot be
/// undone (UC-10).
class UndoScreen extends StatefulWidget {
  const UndoScreen({
    required this.data,
    required this.timeZone,
    required this.itemId,
    required this.versionId,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final String itemId;

  /// The last one of the item that is not undone.
  final String versionId;

  @override
  State<UndoScreen> createState() => _UndoScreenState();
}

class _UndoScreenState extends State<UndoScreen> {
  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final UndoScreen(:data, :timeZone, :itemId, :versionId) = widget;

    return StreamBuilder(
      stream: data.planHistory,
      builder: (_, history) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final rows = [
            for (final row in history.data ?? const <PlanRow>[])
              if (row.itemId == itemId) row,
          ];
          final row = rows
              .where((row) => row.version.id == versionId)
              .firstOrNull;

          if (shown == null || row == null) {
            return ScreenLayout(
              header: BackHeader(title: texts.planUndoTitle),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          final made = planItemsOf(rows).single.made;
          final index = made.indexWhere((version) => version.id == versionId);

          if (_isUnconfirmed && index < 0) {
            return DoneScreen(
              title: texts.planUndoTitle,
              text: texts.planUndone,
            );
          }

          return CommandForm(
            data: data,
            command: (id) =>
                UndoPlanVersion(id, itemId: itemId, versionId: versionId),
            header: (_) => BackHeader(title: texts.planUndoTitle),
            label: texts.undo,
            runningLabel: texts.planUndoRunning,
            // Its answer closes the screen.
            onSubmit: () => setState(() => _isUnconfirmed = false),
            onFailed: ({required isUnconfirmed}) =>
                setState(() => _isUnconfirmed = isUnconfirmed),
            onDone: () => closeWith(context, texts.planUndone),
            finalRefusal: (error) => switch (error.code) {
              DomainErrorCode.undoUnavailable ||
              DomainErrorCode.notFound => Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.bad,
                  title: texts.planUndoGone,
                  text: texts.planUndoGoneText,
                ),
              ),
              _ => null,
            },
            secondary: ({required mayBeApplied}) => TextButton(
              onPressed: mayBeApplied
                  ? null
                  : () => Navigator.of(context).pop(),
              child: Text(texts.endDeviceKeep),
            ),
            builder: (_, _) => [
              _Effect(
                version: row.version,
                was: row.was,
                before: PlanItem(
                  id: itemId,
                  versions: index < 0 ? made : made.sublist(0, index),
                ).at(row.version.effectiveFrom),
                shown: shown,
              ),
              WarningBlock(tone: Tone.info, title: texts.planUndoText),
            ],
          );
        },
      ),
    );
  }
}

/// What the plan has now and what it will have again.
class _Effect extends StatelessWidget {
  const _Effect({
    required this.version,
    required this.was,
    required this.before,
    required this.shown,
  });

  final PlanVersion version;

  /// As the server has kept it: only for the name of what was deleted.
  final PlanItemData? was;

  /// What comes back. Null: nothing.
  final PlanItemData? before;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final accounts = shown.accounts;
    final today = dayOf(shown.now);
    final now = version.data;
    final change = planDataChange(context, now, before, accounts, today);
    final only = now ?? before;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Text(
            planDataName(texts, now ?? was) ?? '',
            style: textTheme.titleMedium,
          ),
          if (change != null)
            BecameText(
              was: change.was,
              became: change.became,
              style: textTheme.bodyLarge!,
            )
          else if (only != null)
            Text(
              planDataText(context, only, accounts, today),
              style: textTheme.bodyLarge,
            ),
          Text(
            [
              texts.planUndoFrom(
                dayText(context, version.effectiveFrom, today: today),
              ),
              if (before == null) texts.planUndoAdded,
              if (now == null) texts.planUndoDeleted,
            ].join('\n'),
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
