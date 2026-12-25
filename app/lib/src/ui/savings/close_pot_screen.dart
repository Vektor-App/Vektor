import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../command_form.dart';
import '../done_message.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'savings_text.dart';

/// Asks before an empty goal is closed: its contributions stop. Closes with true
/// when it is (UC-11).
class ClosePotScreen extends StatelessWidget {
  const ClosePotScreen({
    required this.data,
    required this.goalId,
    this.isSpent = false,
    super.key,
  });

  final UserData data;
  final String goalId;

  /// The spending that was saved a moment ago has emptied it.
  final bool isSpent;

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: data.planItems,
    builder: (context, items) {
      final texts = AppLocalizations.of(context);
      final name = potName(texts, items.data ?? const [], goalId);

      return CommandForm(
        data: data,
        command: (id) => ArchiveGoal(id, goalId: goalId),
        header: (_) => BackHeader(title: texts.potCloseTitle, subtitle: name),
        label: texts.potClose,
        runningLabel: texts.saving,
        finalRefusal: (error) => switch (error.code) {
          DomainErrorCode.moveToRequired => WarningBlock(
            tone: Tone.bad,
            title: texts.potCloseMoney,
            text: texts.potCloseEmptyOnly,
          ),
          DomainErrorCode.notFound => WarningBlock(
            tone: Tone.bad,
            title: texts.potCloseGone,
          ),
          _ => null,
        },
        onDone: () => closeWith(context, texts.potClosed, true),
        // Nobody has asked to close it, and it cannot be opened again yet.
        mainAction: isSpent
            ? (
                label: texts.potCloseKeep,
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        secondary: isSpent
            ? null
            : ({required mayBeApplied}) => TextButton(
                onPressed: mayBeApplied
                    ? null
                    : () => Navigator.of(context).pop(),
                child: Text(texts.potCloseKeep),
              ),
        builder: (_, _) => [
          if (isSpent)
            WarningBlock(
              tone: Tone.ok,
              title: texts.spendSaved,
              text: texts.potCloseSpent(name),
            ),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                Text(texts.potCloseText),
                Text(texts.potCloseHistory),
                Text(texts.potCloseLater),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Asks whether to close the goal that a purchase has emptied. [saved] is what
/// the purchase was from.
Future<void> offerClosing(
  NavigatorState navigator,
  UserData data,
  Assignment saved,
) async {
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
      builder: (_) => ClosePotScreen(data: data, goalId: goalId, isSpent: true),
    ),
  );
}
