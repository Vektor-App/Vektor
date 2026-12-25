import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/confirmed_payout.dart';
import '../../local/period.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../day_text.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_notes.dart';
import '../money_text.dart';
import '../screen_layout.dart';
import 'closed_period_screen.dart';
import 'payout_data_builder.dart';
import 'payout_plan.dart';

/// The closed periods, the last one first: what was expected and what came
/// (UC-7).
class ClosedPeriodsScreen extends StatelessWidget {
  const ClosedPeriodsScreen({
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
  Widget build(BuildContext context) => PayoutDataBuilder(
    data: data,
    timeZone: timeZone,
    builder: (context, shown) {
      final texts = AppLocalizations.of(context);
      final header = BackHeader(
        title: texts.closedPeriods,
        subtitle: texts.closedPeriodsText,
      );
      if (shown == null) {
        return ScreenLayout(
          header: header,
          children: [AppCard(child: Text(texts.devicesLoading))],
        );
      }

      final today = dayOf(shown.shown.now);
      final closed = [
        for (final period in shown.periods)
          if (period.end != null) period,
      ]..sort((a, b) => b.start.compareTo(a.start));

      return ScreenLayout(
        header: header,
        children: [
          if (shown.shown.offlineSince != null) OfflineMark(shown: shown.shown),
          if (closed.isEmpty)
            EmptyState(title: texts.closedNone, text: texts.closedNoneText)
          else
            AppCard(
              hasRows: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final period in closed)
                    _row(
                      context,
                      period,
                      shown.payouts
                          .where((payout) => payout.id == period.payoutId)
                          .firstOrNull,
                      today,
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Widget _row(
    BuildContext context,
    Period period,
    ConfirmedPayout? payout,
    LocalDate today,
  ) => Entry(
    title: periodText(context, period, today: today),
    text: forecastOfText(context, payout),
    value: payout == null
        ? null
        : moneyText(context, Money(payout.amount, currency)),
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClosedPeriodScreen(
          data: data,
          currency: currency,
          timeZone: timeZone,
          periodId: period.id,
        ),
      ),
    ),
  );
}

/// `Dec 15 – Jan 14`.
String periodText(
  BuildContext context,
  Period period, {
  required LocalDate today,
}) {
  final last = dayBefore(period.end!);
  final start = dayText(context, period.start, today: today);

  return last.compareTo(period.start) <= 0
      ? start
      : AppLocalizations.of(context)
            .payoutDays(start, dayText(context, last, today: today));
}

/// What the period had expected of its [payout]. The initial one has none.
String forecastOfText(BuildContext context, ConfirmedPayout? payout) {
  final texts = AppLocalizations.of(context);
  if (payout == null) return texts.closedInitial;

  return switch (payout.forecast) {
    null => texts.closedNoForecast,
    Corridor(:final usual, :final cautious) when usual == cautious =>
      texts.closedForecast(moneyText(context, usual)),
    Corridor(:final usual, :final cautious) => texts.closedForecast(
      texts.payoutCorridor(
        moneyText(context, cautious),
        moneyText(context, usual),
      ),
    ),
  };
}
