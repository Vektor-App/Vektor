import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/plan_row.dart';
import '../../local/user_data.dart';
import '../money_text.dart';
import '../plan/plan_history_screen.dart';
import '../plan/undo_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import 'close_pot_screen.dart';

/// Archives or deletes a goal. When it has no transfers and spends, its creation
/// is undone, as in the plan history: then nothing of it is left. The cushion can
/// only go that way.
class PotDeletion extends StatelessWidget {
  const PotDeletion({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.itemId,
    required this.target,
    required this.isOffline,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;
  final String itemId;
  final SavingsTarget target;

  final bool isOffline;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.savingsEvents,
    builder: (_, events) => StreamBuilder(
      stream: data.transfers,
      builder: (_, transfers) => StreamBuilder(
        stream: data.planHistory,
        builder: (_, history) => StreamBuilder(
          stream: data.periods,
          builder: (context, periods) {
            final rows = history.data;
            if (!events.hasData ||
                !transfers.hasData ||
                !periods.hasData ||
                rows == null ||
                !data.isLoaded) {
              return const SizedBox.shrink();
            }

            final own = events.data!.where((event) => event.target == target);
            final isUsed =
                own.any((event) => !event.isOpening) ||
                transfers.data!.any(
                  (transfer) => switch (transfer.assignment) {
                    ToSavings(:final splits) => splits.any(
                      (split) => split.target == target,
                    ),
                    _ => false,
                  },
                );
            final made = planItemsOf(rows)
                .where((item) => item.id == itemId)
                .firstOrNull
                ?.made;
            final creation = made?.firstOrNull?.id;
            // As if it had not been changed since.
            final canUndo =
                !isUsed &&
                undoableVersions([
                  for (final row in rows)
                    if (row.version.id == creation) row,
                ], periods.data!).contains(creation);

            return _build(
              context,
              canUndo ? creation : null,
              isChanged: (made?.length ?? 0) > 1,
              opening: own.firstOrNull?.amount ?? 0,
            );
          },
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    String? creation, {
    required bool isChanged,
    required int opening,
  }) {
    final texts = AppLocalizations.of(context);
    final isCushion = target.itemId == null;

    Future<void> handleClose({required bool isDeletion}) async {
      final navigator = Navigator.of(context);
      final isClosed = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) => ClosePotScreen(
            data: data,
            timeZone: timeZone,
            goalId: itemId,
            isDeletion: isDeletion,
          ),
        ),
      );

      if (isClosed == true && navigator.mounted) navigator.pop();
    }

    final archive = TextButton(
      onPressed: isOffline ? null : () => handleClose(isDeletion: false),
      child: Text(texts.potClose, textAlign: TextAlign.center),
    );

    if (creation == null || isChanged) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          if (!isCushion) ...[
            archive,
            TextButton(
              onPressed: isOffline ? null : () => handleClose(isDeletion: true),
              child: Text(texts.potDelete, textAlign: TextAlign.center),
            ),
          ] else if (creation == null)
            ButtonNote(texts.cushionStays)
          else ...[
            ButtonNote(texts.potDeleteChanged),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PlanHistoryScreen(data: data, timeZone: timeZone),
                ),
              ),
              child: Text(texts.planHistory),
            ),
          ],
        ],
      );
    }

    Future<void> handleDelete() async {
      final navigator = Navigator.of(context);
      final isDeleted = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (context) => UndoScreen(
            data: data,
            timeZone: timeZone,
            itemId: itemId,
            versionId: creation,
            deletion: (
              title: isCushion
                  ? texts.cushionDeleteTitle
                  : texts.potDeleteTitle,
              done: isCushion ? texts.cushionDeleted : texts.potDeleted,
              money: opening == 0
                  ? null
                  : texts.potDeleteMoney(
                      moneyText(context, Money(opening, currency)),
                    ),
            ),
          ),
        ),
      );

      // Its screen has nothing to show any more, also when it knows that already.
      if (isDeleted == true && navigator.mounted) navigator.pop();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        if (!isCushion) archive,
        TextButton(
          onPressed: isOffline ? null : handleDelete,
          child: Text(
            isCushion ? texts.cushionDelete : texts.potDelete,
            textAlign: TextAlign.center,
          ),
        ),
        if (opening != 0) ButtonNote(texts.potOpeningFix),
      ],
    );
  }
}
