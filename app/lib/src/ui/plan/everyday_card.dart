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
import 'hint_block.dart';
import 'change_scope.dart';
import 'one_off_screen.dart';
import 'one_offs.dart';
import 'period_amount_screen.dart';
import 'plan_item_name.dart';

/// The everyday spending: planned, actual and usual (UC-4.5).
class EverydayCard extends StatelessWidget {
  const EverydayCard({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.item,
    required this.shown,
    required this.oneOffs,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// Null: not set.
  final PlanItem? item;
  final FeedData shown;
  final OneOffs oneOffs;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final PlanItem? item = this.item;
    final feed = shown.feed;
    final today = dayOf(shown.now);
    final planned = item?.contentFrom(today).firstOrNull as EverydaySpending?;
    final spent = feed?.current.everydaySpent;
    final now = item?.at(planDay(feed, today)) as EverydaySpending?;
    final oneOffs = now == null ? null : this.oneOffs;
    final plannedNow = item == null || now == null
        ? null
        : oneOffs?.amountOf(ItemRef(item.id), now.amount);
    final over = spent == null || plannedNow == null
        ? null
        : spent - plannedNow;
    // The amount of a hint is one for the plan.
    void openForm({Money? amount}) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          Widget form([Widget? scope]) => PeriodAmountScreen(
            kind: PeriodAmount.everyday,
            data: data,
            currency: currency,
            today: today,
            feed: feed,
            from: item == null
                ? today
                : changeFrom(item, feed?.canSpend.nextExpectedPayout, today),
            item: item,
            amount: amount,
            scope: scope,
          );

          return item == null || amount != null || oneOffs?.periodId == null
              ? form()
              : ChangeScope(
                  title: texts.payoutEveryday,
                  once: [
                    (
                      label: texts.oneOffPeriodOnly,
                      form: (scope) => OneOffScreen(
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        itemId: item.id,
                        scope: scope,
                      ),
                    ),
                  ],
                  plan: (label: planScopeText(texts, feed), form: form),
                );
        },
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
                : [
                    planItemLines<EverydaySpending>(
                      context,
                      item,
                      today,
                      (_) => texts.everydayEachText,
                      laterOf: (data) => moneyText(context, data.amount),
                    ),
                    if (oneOffs != null)
                      ?oneOffText(
                        context,
                        oneOffs,
                        ItemRef(item.id),
                        now!.amount,
                        today: today,
                      ),
                  ].join('\n'),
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
              child: HintBlock(
                hint: feed.hints.everyday,
                planned: planned?.amount,
                noData: texts.everydayNoDataText,
                onUse: (amount) => openForm(amount: amount),
              ),
            ),
        ],
      ),
    );
  }
}
