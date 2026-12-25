import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/plan_row.dart';
import '../../local/user_data.dart';
import '../plan/plan_history_screen.dart';
import '../plan/undo_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';

/// Deletes a goal or the cushion that has no transfers and spends, else says
/// that this comes later: its creation is undone, as in the plan history.
class PotDeletion extends StatelessWidget {
  const PotDeletion({
    required this.data,
    required this.timeZone,
    required this.itemId,
    required this.target,
    required this.isOffline,
    super.key,
  });

  final UserData data;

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
            final creation = made?.length == 1 ? made!.single.id : null;
            final canUndo =
                !isUsed &&
                undoableVersions(rows, periods.data!).contains(creation);

            return _build(
              context,
              canUndo ? creation : null,
              hasOpening: own.isNotEmpty,
            );
          },
        ),
      ),
    ),
  );

  Widget _build(
    BuildContext context,
    String? creation, {
    required bool hasOpening,
  }) {
    final texts = AppLocalizations.of(context);
    if (creation == null) return ButtonNote(texts.potDeleteLater);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        TextButton(
          onPressed: isOffline
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => UndoScreen(
                      data: data,
                      timeZone: timeZone,
                      itemId: itemId,
                      versionId: creation,
                    ),
                  ),
                ),
          child: Text(
            target.itemId == null ? texts.cushionDelete : texts.potDelete,
            textAlign: TextAlign.center,
          ),
        ),
        if (hasOpening) ButtonNote(texts.potOpeningFix),
      ],
    );
  }
}
