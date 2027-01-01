import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../amount_field.dart';
import '../chip.dart';
import '../control.dart';
import '../money_text.dart';
import '../savings/savings_text.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'payout_text.dart';

/// Whether the payout is enough, in words.
class AllocationResult extends StatelessWidget {
  const AllocationResult({required this.allocation, super.key});

  final AllocationView allocation;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final AllocationView(:payout, :free, :cuts) = allocation;
    final AppColors(:ok, :warn) = AppColors.of(context);
    final Money(:minor, :currency) = free;
    final cut = cuts.fold(0, (sum, cut) => sum + cut.from.minor - cut.to.minor);
    final rest = Money(-minor - cut, currency);

    return switch (minor) {
      0 => _Words(
        title: texts.payoutFits,
        text: texts.payoutFitsText,
        color: ok,
      ),
      > 0 => _Words(
        title: texts.payoutLeft(moneyText(context, free)),
        text: texts.payoutLeftText,
        color: ok,
      ),
      _ => _Words(
        title: texts.payoutShort(missingText(context, free)),
        text: [
          texts.payoutPlanNeeds(moneyText(context, payout - free)),
          if (cuts.isNotEmpty) texts.payoutCutText,
          if (rest.minor > 0)
            cuts.isEmpty
                ? texts.payoutNoCutText
                : texts.payoutStillShort(moneyText(context, rest)),
        ].join(' '),
        color: warn,
      ),
    };
  }
}

class _Words extends StatelessWidget {
  const _Words({required this.title, required this.text, required this.color});

  final String title;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenEdge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: WholeWords(
              title,
              style: textTheme.titleLarge!.copyWith(color: color),
            ),
          ),
          Text(text, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}

/// Where what is not allocated can go, all of it or a part.
class SurplusField extends StatelessWidget {
  const SurplusField({
    required this.rooms,
    required this.plan,
    required this.chosen,
    required this.part,
    required this.isPart,
    required this.onChoose,
    required this.onPart,
    required this.onChanged,
    super.key,
  });

  /// The most that each pot can take, the most important one first.
  final Map<SavingsTarget, Money> rooms;
  final List<PlanItem> plan;
  final SavingsTarget chosen;
  final TextEditingController part;
  final bool isPart;
  final ValueChanged<SavingsTarget> onChoose;
  final ValueChanged<bool> onPart;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final room = rooms[chosen]!;
    final isLocked = Locked.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.screenEdge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenFields,
        children: [
          Wrap(
            spacing: AppSpace.inline,
            runSpacing: AppSpace.inline,
            children: [
              for (final target in rooms.keys)
                Chip(
                  label: targetName(texts, plan, target),
                  isSelected: target == chosen,
                  onTap: () => onChoose(target),
                ),
            ],
          ),
          if (isPart)
            AmountField(
              label: texts.payoutPartAmount,
              controller: part,
              currency: room.currency,
              hint: texts.payoutPartHint(moneyText(context, room)),
              onChanged: (_) => onChanged(),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: isLocked ? null : () => onPart(!isPart),
              child: Text(isPart ? texts.payoutWhole : texts.payoutPart),
            ),
          ),
        ],
      ),
    );
  }
}

/// How much goes to the chosen pot. Null while the part is not filled in or is
/// too large.
Money? surplusOf({
  required Money room,
  required bool isPart,
  required String part,
}) {
  if (!isPart) return room;

  final amount = AmountField.parse(part, room.currency);

  return amount == null || amount.minor == 0 || amount.minor > room.minor
      ? null
      : amount;
}

/// The most that each pot can take of what is [free], in the [order] of the
/// priorities. [roomOf] is what a goal can still take; more than the size of the
/// cushion is no mistake.
Map<SavingsTarget, Money> surplusRooms(
  List<PriorityRef> order,
  List<SavingsView> savings,
  Money free,
  Money Function(SavingsView view) roomOf,
) {
  Money room(SavingsView view) {
    if (view.target == SavingsTarget.cushion) return free;

    final room = roomOf(view);

    return room.minor < free.minor ? room : free;
  }

  final ranked = [...savings]
    ..sort((a, b) => _place(order, a) - _place(order, b));

  return {
    if (free.minor > 0)
      for (final view in ranked)
        if (room(view) case final room when room.minor > 0) view.target: room,
  };
}

int _place(List<PriorityRef> order, SavingsView view) =>
    order.indexOf(switch (view.target.itemId) {
      null => PriorityRef.cushion,
      final id => PriorityRef.goal(id),
    });
