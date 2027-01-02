import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/plan_row.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../command_form.dart';
import '../day_text.dart';
import '../done_message.dart';
import '../feed/feed_builder.dart';
import '../history/became_text.dart';
import '../savings/priority_text.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'plan_item_name.dart';
import 'plan_item_text.dart';
import 'plan_note.dart';

/// [money]: what happens to that of the item. Null when there is none.
typedef DeletionTexts = ({String title, String done, String? money});

/// Asks before a change of the plan is undone: the undo itself cannot be
/// undone (UC-10). Closes with true when it is.
class UndoScreen extends StatefulWidget {
  const UndoScreen({
    required this.data,
    required this.timeZone,
    required this.itemId,
    required this.versionId,
    this.deletion,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;
  final String itemId;

  /// The last one of the item that is not undone.
  final String versionId;

  /// The words when this deletes a goal or the cushion, which was only added.
  final DeletionTexts? deletion;

  @override
  State<UndoScreen> createState() => _UndoScreenState();
}

class _UndoScreenState extends State<UndoScreen> {
  /// The answer to the last try was lost.
  var _isUnconfirmed = false;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final UndoScreen(:data, :timeZone, :itemId, :versionId, :deletion) = widget;
    final title = deletion?.title ?? texts.planUndoTitle;
    final done = deletion?.done ?? texts.planUndone;

    return StreamBuilder(
      stream: data.planHistory,
      builder: (_, history) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final all = history.data ?? const <PlanRow>[];
          final rows = [
            for (final row in all)
              if (row.itemId == itemId) row,
          ];
          final row = rows
              .where((row) => row.version.id == versionId)
              .firstOrNull;

          if (shown == null || row == null) {
            return ScreenLayout(
              header: BackHeader(title: title),
              children: [AppCard(child: Text(texts.devicesLoading))],
            );
          }

          final made = planItemsOf(rows).single.made;
          final index = made.indexWhere((version) => version.id == versionId);

          if (_isUnconfirmed && index < 0) {
            return DoneScreen(title: title, text: done);
          }

          final now = row.version.data;
          final before = PlanItem(
            id: itemId,
            versions: index < 0 ? made : made.sublist(0, index),
          );

          return CommandForm(
            data: data,
            command: (id) =>
                UndoPlanVersion(id, itemId: itemId, versionId: versionId),
            header: (_) => BackHeader(title: title),
            label: deletion == null ? texts.undo : texts.deleteAction,
            runningLabel: deletion == null
                ? texts.planUndoRunning
                : texts.deleteRunning,
            isDestructive: deletion != null,
            // Its answer closes the screen.
            onSubmit: () => setState(() => _isUnconfirmed = false),
            onFailed: ({required isUnconfirmed}) =>
                setState(() => _isUnconfirmed = isUnconfirmed),
            onDone: () => closeWith(context, done, true),
            finalRefusal: (error) => switch (error.code) {
              DomainErrorCode.undoUnavailable ||
              DomainErrorCode.notFound => Semantics(
                liveRegion: true,
                child: WarningBlock(
                  tone: Tone.bad,
                  title: texts.planUndoGone,
                  text: now is Goal || now is Cushion
                      ? texts.planUndoHasMoney
                      : texts.planUndoGoneText,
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
                before: before,
                items: planItemsOf(all),
                shown: shown,
                text: deletion == null ? null : texts.potDeleteText,
              ),
              if (before.made.isEmpty &&
                  (now is IncomeSchedule || now is ExpectedIncome))
                WarningBlock(
                  tone: Tone.warn,
                  title: texts.planUndoIncome,
                  text: texts.planUndoIncomeText,
                ),
              if (deletion == null)
                WarningBlock(
                  tone: Tone.info,
                  title: texts.planUndoText,
                  text: now == null && row.was is Goal
                      ? texts.potBackEmpty
                      : null,
                )
              else if (deletion.money case final money?)
                WarningBlock(tone: Tone.info, title: money),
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
    required this.items,
    required this.shown,
    required this.text,
  });

  final PlanVersion version;

  /// As the server has kept it: only for the name of what was deleted.
  final PlanItemData? was;

  /// The item without [version]. Without versions it goes from the plan.
  final PlanItem before;

  /// Of every kind.
  final List<PlanItem> items;
  final FeedData shown;

  /// Instead of what the undo does.
  final String? text;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final accounts = shown.allAccounts;
    final today = dayOf(shown.now);
    final now = version.data;
    // Null also when a change begins before the item was there.
    final back = before.at(version.effectiveFrom);
    final change = planDataChange(context, now, back, accounts, today);
    final only = now ?? back;
    final from = dayText(context, version.effectiveFrom, today: today);
    final first = before.versions.firstOrNull?.effectiveFrom;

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
            AtMost.of(
              Text(
                only is Priorities
                    ? orderText(texts, items, only)
                    : planDataText(context, only, accounts, today),
                style: textTheme.bodyLarge,
              ),
            ),
          Text(
            text ??
                [
                  if (first == null)
                    _reserveText(texts) ?? texts.planUndoAdded(from)
                  else
                    texts.planUndoFrom(from),
                  if (now == null)
                    texts.planUndoDeleted
                  else if (first != null && back == null)
                    texts.planUndoLater(dayText(context, first, today: today)),
                ].join('\n'),
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  /// Without an account of its own the reserve is on that of the payouts, else
  /// on the first everyday one. Null for anything else, and without an account.
  String? _reserveText(AppLocalizations texts) {
    if (version.data is! ReserveAccount) return null;

    final FeedData(:accounts, now: moment) = shown;
    final today = dayOf(moment);
    final schedule =
        planItemOf<IncomeSchedule>(items, today)?.at(today) as IncomeSchedule?;
    final ofPayouts = accounts
        .where((account) => account.id == schedule?.accountId)
        .firstOrNull;
    final account =
        ofPayouts ??
        accounts
            .where((account) => account.type == AccountType.everyday)
            .firstOrNull;

    return account == null
        ? null
        : texts.planUndoReserve('${ofPayouts != null}', account.name);
  }
}
