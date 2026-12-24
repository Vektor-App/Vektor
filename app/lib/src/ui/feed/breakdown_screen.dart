import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import '../sun_block.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'can_spend.dart';
import 'feed_builder.dart';
import 'feed_notes.dart';

/// What "can spend" is made of (UC-8).
class BreakdownScreen extends StatelessWidget {
  const BreakdownScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return FeedDataBuilder(
      data: data,
      timeZone: timeZone,
      builder: (context, shown) {
        if (shown == null) {
          return ScreenLayout(
            header: BackHeader(title: texts.feedMadeOf),
            children: [AppCard(child: Text(texts.devicesLoading))],
          );
        }

        final feed = shown.feed;
        final offline = shown.offlineSince == null
            ? null
            : OfflineMark(shown: shown);
        if (feed == null) {
          return ScreenLayout(
            header: BackHeader(title: texts.feedMadeOf),
            children: [
              ?offline,
              NoFeedBlock(
                isUnreadable: shown.isUnreadable,
                data: data,
                currency: currency,
                timeZone: timeZone,
              ),
            ],
          );
        }

        final today = dayOf(shown.now);
        final canSpend = feed.canSpend;
        final payout = canSpend.nextExpectedPayout;
        final day = PayoutDay.of(canSpend, today);
        final payoutText = payout == null
            ? ''
            : dayText(context, payout, today: today);

        return ScreenLayout(
          header: BackHeader(
            title: texts.feedMadeOf,
            subtitle: switch (day) {
              PayoutDay.none => null,
              PayoutDay.ahead =>
                (feed.current.kind == PeriodKind.initial
                    ? texts.breakdownPerDayInitial
                    : texts.breakdownPerDay)(
                  moneyText(context, canSpend.perDay(today)!),
                  today.daysUntil(payout!),
                ),
              PayoutDay.today => texts.feedPayoutToday,
              PayoutDay.delayed => texts.breakdownDelayed(payoutText),
            },
          ),
          children: [
            ?offline,
            _Total(
              canSpend: canSpend,
              label: day == PayoutDay.none
                  ? texts.feedCanSpend
                  : texts.breakdownUntilPayout,
              isProvisional: feed.provisional,
              today: today,
              balanceAsOf: shown.balanceAsOf,
            ),
            AppCard(
              child: _Terms(
                terms: canSpend.terms,
                names: {
                  for (final account in shown.accounts)
                    account.id: account.name,
                },
                today: today,
              ),
            ),
            day == PayoutDay.delayed
                ? WarningBlock(
                    tone: Tone.info,
                    icon: Icons.flag_outlined,
                    title: texts.breakdownNextPeriod(payoutText),
                    text: texts.breakdownNextPeriodText,
                  )
                : WarningBlock(
                    tone: Tone.info,
                    icon: Icons.shield_outlined,
                    title: texts.breakdownNotCounted,
                    text: day == PayoutDay.none
                        ? texts.breakdownNotCountedNoIncome
                        : texts.breakdownNotCountedText,
                  ),
          ],
        );
      },
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.canSpend,
    required this.label,
    required this.isProvisional,
    required this.today,
    required this.balanceAsOf,
  });

  final CanSpendView canSpend;
  final String label;
  final bool isProvisional;
  final LocalDate today;
  final LocalDate? balanceAsOf;

  @override
  Widget build(BuildContext context) => SunBlock(
    isNegative: canSpend.untilPayout.isNegative,
    child: Builder(
      builder: (context) {
        final textTheme = Theme.of(context).textTheme;

        return MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(label, style: textTheme.bodyLarge),
              if (balanceAsOf case final asOf?)
                OldBalanceMark(asOf: asOf, today: today),
              if (isProvisional) const ProvisionalMark(),
              MainNumber(
                amount: canSpend.untilPayout,
                style: textTheme.displayMedium,
              ),
            ],
          ),
        );
      },
    ),
  );
}

class _Terms extends StatelessWidget {
  const _Terms({required this.terms, required this.names, required this.today});

  final List<CanSpendTerm> terms;

  /// Of the accounts by their ids.
  final Map<String, String> names;
  final LocalDate today;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final itemStyle = textTheme.bodyMedium!.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpace.inline,
      children: [
        for (final (index, CanSpendTerm(:kind, :amount, :items))
            in terms.indexed) ...[
          if (index > 0) const Divider(height: AppSpace.cardPadding),
          AmountLine(
            label: termText(texts, kind),
            amount: amount,
            style: textTheme.titleMedium!,
            amountStyle: kind == CanSpendTermKind.balances && !amount.isNegative
                ? textTheme.titleMedium?.copyWith(
                    color: AppColors.of(context).ok,
                  )
                : null,
          ),
          for (final CanSpendItem(:id, :amount, :occurrence) in items)
            switch (kind) {
              CanSpendTermKind.balances => AmountLine(
                label: names[id] ?? '',
                amount: amount,
                style: itemStyle,
              ),
              // Its name is in the plan, which this device does not have yet.
              CanSpendTermKind.payments => AmountLine(
                label: texts.breakdownPayment(
                  dayText(context, occurrence!, today: today),
                ),
                amount: Money(0, amount.currency) - amount,
                style: itemStyle,
              ),
            },
        ],
      ],
    );
  }
}
