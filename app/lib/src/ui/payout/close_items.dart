import 'package:material_ui/material_ui.dart' hide Chip;
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../app_card.dart';
import '../chip.dart';
import '../control.dart';
import '../day_text.dart';
import '../feed/can_spend.dart';
import '../plan/one_offs.dart';
import '../plan/plan_item_name.dart';
import '../savings/savings_text.dart';
import '../theme.dart';
import 'payout_plan.dart';

/// What the user says about one item that is still open when the period closes.
class OpenItemCard extends StatelessWidget {
  const OpenItemCard({
    required this.item,
    required this.plan,
    required this.oneOffs,
    required this.view,
    required this.mark,
    required this.today,
    required this.actual,
    required this.onMark,
    required this.onTransfer,
    required this.hasHint,
    super.key,
  });

  final OpenItem item;
  final List<PlanItem> plan;

  /// Null until they are read.
  final OneOffs? oneOffs;

  /// Of a contribution.
  final SavingsView? view;

  /// Null: no answer.
  final ClosingMarkKind? mark;
  final LocalDate today;

  /// The first day of the new period.
  final LocalDate actual;
  final ValueChanged<ClosingMarkKind?> onMark;

  /// Opens the entry of the transfer of a contribution. Null without a
  /// connection.
  final VoidCallback? onTransfer;

  /// Says which day the transfer gets: enough once in the list.
  final bool hasHint;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final isContribution = item.kind == PayoutDeductionKind.contributions;
    final (name, note) = _words(context, texts);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.betweenCards,
        children: [
          MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AmountLine(
                  label: name,
                  amount: item.amount,
                  style: textTheme.titleMedium!,
                ),
                Text(note, style: muted),
              ],
            ),
          ),
          // The chips of every card have the same words.
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: name,
            child: Wrap(
              spacing: AppSpace.inline,
              runSpacing: AppSpace.inline,
              children: [
                for (final kind in ClosingMarkKind.values)
                  if (switch (kind) {
                    ClosingMarkKind.outside => !isContribution,
                    ClosingMarkKind.skipped => true,
                    ClosingMarkKind.carried => item.canBeCarried,
                  })
                    Chip(
                      label: switch (kind) {
                        ClosingMarkKind.outside
                            when item.kind == PayoutDeductionKind.events =>
                          texts.payoutMarkHappened,
                        ClosingMarkKind.outside => texts.payoutMarkOutside,
                        ClosingMarkKind.skipped => texts.payoutMarkSkipped,
                        ClosingMarkKind.carried => texts.payoutMarkCarried,
                      },
                      isSelected: kind == mark,
                      // A second tap takes the answer back.
                      onTap: () => onMark(kind == mark ? null : kind),
                    ),
              ],
            ),
          ),
          if (isContribution) ...[
            if (!item.canBeCarried) Text(texts.payoutCatchUp, style: muted),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton(
                  onPressed: Locked.of(context) ? null : onTransfer,
                  child: Text(texts.payoutTransferDone),
                ),
                if (hasHint)
                  Text(
                    texts.payoutTransferHint(
                      dayText(context, actual, today: today),
                    ),
                    style: muted,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  (String, String) _words(BuildContext context, AppLocalizations texts) {
    final ItemRef(:itemId, :occurrence) = item.ref;
    String text(LocalDate day) => dayText(context, day, today: today);

    return switch (item.kind) {
      PayoutDeductionKind.payments => (
        paymentOn(plan, itemId, occurrence!)?.name ?? texts.paymentKind,
        '${texts.paymentKind}, ${text(occurrence)}',
      ),
      PayoutDeductionKind.events => (
        eventOn(plan, itemId, occurrence!)?.name ?? texts.eventKind,
        '${texts.eventKind}, ${eventDayText(context, oneOffs, item.ref, eventOn(plan, itemId, occurrence), today: today)}',
      ),
      _ => (
        potName(texts, plan, itemId),
        switch (view?.date) {
          null => texts.payoutNotSet,
          final date => texts.payoutNotSetBy(text(date)),
        },
      ),
    };
  }
}
