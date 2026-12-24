import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../whole_words.dart';
import 'can_spend.dart';
import 'feed_notes.dart';

/// More of them do not fit on a phone.
const _maxDots = 62;

/// The main number of the feed: "per day", or "until payout" when there is no
/// day to divide by or the number is negative (UC-8).
class CanSpendBlock extends StatelessWidget {
  const CanSpendBlock({
    required this.feed,
    required this.today,
    required this.balanceAsOf,
    required this.onOpen,
    required this.onAdd,
    super.key,
  });

  final FeedView feed;
  final LocalDate today;

  /// Of a balance that is too old, on the clocks of the user.
  final LocalDate? balanceAsOf;

  /// Opens the breakdown.
  final VoidCallback onOpen;

  /// Opens the quick entry.
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final FeedView(:canSpend, :current) = feed;
    final CanSpendView(:untilPayout, :terms) = canSpend;
    final isNegative = untilPayout.isNegative;

    return SunBlock(
      isNegative: isNegative,
      hasRows: true,
      // Any place of the block; the button at its end is the one to be seen.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onOpen,
        child: Builder(
          builder: (context) {
            final texts = AppLocalizations.of(context);
            final ThemeData(:textTheme, :colorScheme) = Theme.of(context);
            final bold = textTheme.bodyLarge!.copyWith(
              fontWeight: FontWeight.w700,
            );
            final day = PayoutDay.of(canSpend, today);
            final perDay = canSpend.perDay(today);
            final payout = canSpend.nextExpectedPayout;
            final period = _period(context, day);
            final (unit, line) = switch (day) {
              PayoutDay.none => (
                null,
                switch ({for (final term in terms) term.kind}
                  ..remove(CanSpendTermKind.balances)) {
                  final others when others.isEmpty => texts.feedInAccounts,
                  final others
                      when others.length == 1 &&
                          others.contains(CanSpendTermKind.payments) =>
                    texts.feedAfterPayments,
                  _ => texts.feedAfterPlan,
                },
              ),
              PayoutDay.ahead when isNegative => (
                null,
                texts.feedUntilPayoutPerDay(moneyText(context, perDay!)),
              ),
              PayoutDay.ahead => (
                texts.feedPerDay(today.daysUntil(payout!)),
                texts.feedAmountUntilPayout(moneyText(context, untilPayout)),
              ),
              _ when isNegative => (null, texts.feedUntilPayout),
              _ => (texts.feedUntilPayout, null),
            };

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SunBlock.rowPadding,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpace.inline,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: WholeWords(
                                    day == PayoutDay.delayed
                                        ? texts.feedDelayed
                                        : texts.feedCanSpend,
                                    style: textTheme.titleMedium!,
                                  ),
                                ),
                                if (period != null)
                                  Text(period, style: textTheme.bodySmall),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: onAdd,
                            tooltip: texts.feedAdd,
                            style:
                                controlStyle(
                                  colorScheme,
                                  content: colorScheme.onPrimary,
                                  fill: colorScheme.primary,
                                ).copyWith(
                                  fixedSize: const WidgetStatePropertyAll(
                                    Size.square(48),
                                  ),
                                ),
                            icon: const Icon(Icons.add_rounded, size: 24),
                          ),
                        ],
                      ),
                      if (balanceAsOf case final asOf?)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpace.inline),
                          child: OldBalanceMark(asOf: asOf, today: today),
                        ),
                      if (feed.provisional)
                        const Padding(
                          padding: EdgeInsets.only(top: AppSpace.inline),
                          child: ProvisionalMark(),
                        ),
                      MergeSemantics(
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: AppSpace.inline,
                          children: [
                            MainNumber(
                              amount: isNegative
                                  ? untilPayout
                                  : perDay ?? untilPayout,
                              style: textTheme.displayLarge,
                            ),
                            if (unit != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Text(unit, style: textTheme.bodyMedium),
                              ),
                          ],
                        ),
                      ),
                      if (!isNegative && day == PayoutDay.ahead)
                        if (current.start case final start?
                            when start.daysUntil(payout!) <= _maxDots)
                          _Days(
                            count: start.daysUntil(payout),
                            left: today.daysUntil(payout),
                          ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.betweenCards),
                if (line != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SunBlock.rowPadding,
                    ),
                    child: WholeWords(line, style: bold),
                  ),
                if (isNegative)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SunBlock.rowPadding,
                      vertical: AppSpace.inline,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.inline,
                      children: [
                        for (final CanSpendTerm(:kind, :amount) in terms)
                          AmountLine(
                            label: termText(texts, kind),
                            amount: amount,
                            style: textTheme.bodyMedium!,
                            amountStyle: bold,
                          ),
                      ],
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: onOpen,
                    style: controlStyle(
                      colorScheme,
                      content: colorScheme.primary,
                    ),
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.chevron_right_rounded, size: 24),
                    label: Text(texts.feedMadeOf),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String? _period(BuildContext context, PayoutDay day) {
    final texts = AppLocalizations.of(context);
    final CurrentPeriodView(:kind, :start) = feed.current;
    final payout = feed.canSpend.nextExpectedPayout;
    if (payout == null) return null;

    String text(LocalDate day) => dayText(context, day, today: today);
    if (day == PayoutDay.delayed) {
      return texts.feedDelayedText(text(payout), text(today));
    }
    if (start == null) return null;
    if (kind == PeriodKind.initial) return texts.feedInitialPeriod(text(start));

    final last = DateTime.utc(payout.year, payout.month, payout.day - 1);

    return texts.feedPeriod(text(start), text(dayOf(last)));
  }
}

/// A dot for each day of the period, the ones that are [left] are dark.
class _Days extends StatelessWidget {
  const _Days({required this.count, required this.left});

  final int count;
  final int left;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.inline),
      child: Row(
        children: [
          for (var i = 0; i < count; i++)
            Expanded(
              child: Center(
                child: Container(
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: ShapeDecoration(
                    color: i < count - left
                        ? color.withValues(alpha: 0.2)
                        : color,
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
