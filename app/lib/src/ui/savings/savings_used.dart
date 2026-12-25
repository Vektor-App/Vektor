import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/user_data.dart';
import '../plan/plan_item_name.dart';
import '../tone.dart';
import '../warning_block.dart';

/// The goals or the cushion that do not have the money of a transfer any more.
class SavingsUsedBlock extends StatelessWidget {
  const SavingsUsedBlock({
    required this.data,
    required this.ids,
    required this.savings,
    super.key,
  });

  final UserData data;

  /// Of the plan items, as the server has sent them.
  final Object? ids;

  /// The goals and the cushion of the plan. Null when there is no feed.
  final List<SavingsView>? savings;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final SavingsUsedBlock(:ids, :savings) = this;

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, items) {
        final spent = <String>[];
        final gone = <String>[];

        if (ids is List && savings != null) {
          for (final item in items.data ?? const <PlanItem>[]) {
            if (!ids.contains(item.id)) continue;

            final isInPlan = savings.any((view) => view.itemId == item.id);
            if (planItemName(texts, item) case final name?) {
              (isInPlan ? spent : gone).add(name);
            }
          }
        }

        final reasons = [
          if (spent.isNotEmpty) texts.savingsUsedSpent(spent.join(', ')),
          if (gone.isNotEmpty) texts.savingsUsedGone(gone.join(', ')),
        ];

        return Semantics(
          liveRegion: true,
          child: WarningBlock(
            tone: Tone.bad,
            title: texts.savingsUsed,
            // Null while this device does not have the items yet.
            text: reasons.isEmpty ? null : reasons.join('\n'),
          ),
        );
      },
    );
  }
}
