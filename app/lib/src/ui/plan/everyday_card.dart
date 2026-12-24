import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../entry.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'everyday_screen.dart';
import 'plan_item_name.dart';

/// The everyday spending: planned, actual and usual (UC-4.5).
class EverydayCard extends StatelessWidget {
  const EverydayCard({
    required this.data,
    required this.currency,
    required this.item,
    required this.shown,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Null: not set.
  final PlanItem? item;
  final FeedData shown;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final PlanItem? item = this.item;
    final feed = shown.feed;
    final today = dayOf(shown.now);
    final planned = item?.contentFrom(today).firstOrNull as EverydaySpending?;
    final spent = feed?.current.everydaySpent;
    final plannedNow = _plannedNow(today);
    final over = spent == null || plannedNow == null
        ? null
        : spent - plannedNow;
    void openForm({Money? amount}) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EverydayScreen(
          data: data,
          currency: currency,
          today: today,
          firstDay: feed?.current.start,
          from: item == null
              ? today
              : changeFrom(item, feed?.canSpend.nextExpectedPayout, today),
          item: item,
          amount: amount,
        ),
      ),
    );

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Entry(
            title: texts.payoutEveryday,
            value: planned == null ? null : moneyText(context, planned.amount),
            text: item == null
                ? '${texts.everydayNotSet}\n${texts.everydayWhat}'
                : planItemLines<EverydaySpending>(
                    context,
                    item,
                    today,
                    (_) => texts.everydayEachText,
                    laterOf: (data) => moneyText(context, data.amount),
                  ),
            onTap: openForm,
          ),
          if (feed?.current case CurrentPeriodView(
            :final start?,
            :final everydaySpent?,
          ))
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AmountLine(
                    label: texts.everydaySpentSince(
                      dayText(context, start, today: today),
                    ),
                    amount: everydaySpent,
                    style: textTheme.bodyMedium!,
                    amountStyle: textTheme.titleMedium,
                  ),
                  if (over != null && over.minor > 0)
                    Text(
                      texts.everydayOver(moneyText(context, over)),
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (everydaySpent.isNegative)
                    Text(
                      texts.everydayBack,
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (feed!.provisional) const ProvisionalMark(),
                ],
              ),
            ),
          if (feed != null)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppCard.rowPadding,
              ),
              child: _Hint(
                hint: feed.hints.everyday,
                planned: planned?.amount,
                onUse: (amount) => openForm(amount: amount),
              ),
            ),
        ],
      ),
    );
  }

  /// Of the current period. As on the server: until a late payout is confirmed,
  /// the plan of the day before it.
  Money? _plannedNow(LocalDate today) {
    final feed = shown.feed;
    final payout = feed?.canSpend.nextExpectedPayout;
    final start = feed?.current.start;
    var day = payout == null || today.compareTo(payout) < 0
        ? today
        : dayOf(DateTime(payout.year, payout.month, payout.day - 1));
    if (start != null && day.compareTo(start) < 0) day = start;

    return (item?.at(day) as EverydaySpending?)?.amount;
  }
}

/// The average of the closed periods. It changes nothing by itself.
class _Hint extends StatelessWidget {
  const _Hint({required this.hint, required this.planned, required this.onUse});

  final Hint hint;
  final Money? planned;

  /// Opens the form with this amount.
  final ValueChanged<Money> onUse;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final Hint(:amount, :periods) = hint;

    if (amount == null) {
      return WarningBlock(
        tone: Tone.info,
        title: texts.everydayNoData,
        text: texts.everydayNoDataText,
      );
    }

    return WarningBlock(
      tone: Tone.info,
      title: texts.everydayUsually(moneyText(context, amount)),
      text: [
        texts.everydayAverage(periods),
        if (amount.isNegative) texts.everydayBack,
      ].join('\n'),
      actions: [
        if (amount.minor > 0 && amount != planned)
          TextButton(
            onPressed: () => onUse(amount),
            child: Text(texts.everydayUse),
          ),
      ],
    );
  }
}
