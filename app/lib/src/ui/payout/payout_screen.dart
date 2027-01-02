import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/debt.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../feed/can_spend.dart';
import '../feed/feed_builder.dart';
import '../feed/feed_notes.dart';
import '../plan/one_offs.dart';
import '../screen_layout.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'payout_card.dart';
import 'payout_details.dart';
import 'payout_text.dart';

/// What the forecast of one payout is made of (UC-7).
class PayoutScreen extends StatelessWidget {
  const PayoutScreen({
    required this.data,
    required this.currency,
    required this.timeZone,
    required this.date,
    super.key,
  });

  final UserData data;

  /// The primary one.
  final Currency currency;

  /// Of the user.
  final String timeZone;

  /// The expected one.
  final LocalDate date;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => StreamBuilder(
        stream: data.counterparties,
        builder: (_, people) => OneOffBuilder(
          data: data,
          builder: (_, oneOffs) => FeedDataBuilder(
            data: data,
            timeZone: timeZone,
            builder: (context, shown) {
              if (shown == null) {
                return ScreenLayout(
                  header: BackHeader(title: texts.payouts),
                  children: [AppCard(child: Text(texts.devicesLoading))],
                );
              }

              final today = dayOf(shown.now);
              final feed = shown.feed;
              final payouts = feed?.payouts ?? const [];
              final index = payouts.indexWhere(
                (payout) => payout.expectedDate == date,
              );
              final next = index < 0
                  ? null
                  : payouts.elementAtOrNull(index + 1);
              String text(LocalDate day) =>
                  payoutDayText(context, day, today: today);

              final day = feed == null
                  ? PayoutDay.none
                  : PayoutDay.of(feed.canSpend, today);
              final canConfirm =
                  index == 0 &&
                  (day == PayoutDay.today || day == PayoutDay.delayed);

              return ScreenLayout(
                actions: [
                  if (canConfirm)
                    MainButton(
                      label: texts.payoutConfirm,
                      onPressed: () => openConfirmPayout(
                        context,
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        expected: date,
                        today: today,
                      ),
                    ),
                ],
                header: BackHeader(
                  title: texts.payoutOn(text(date)),
                  subtitle: next == null
                      ? null
                      : texts.payoutUntil(text(_dayBefore(next.expectedDate))),
                ),
                children: [
                  if (shown.offlineSince != null) OfflineMark(shown: shown),
                  if (feed == null)
                    NoFeedBlock(
                      isUnreadable: shown.isUnreadable,
                      data: data,
                      currency: currency,
                      timeZone: timeZone,
                    )
                  else if (index < 0)
                    WarningBlock(tone: Tone.info, title: texts.payoutGone)
                  else
                    ...payoutCards(
                      context,
                      feed: feed,
                      index: index,
                      today: today,
                      isDelayed: index == 0 && day == PayoutDay.delayed,
                      plan: planItems.data ?? const [],
                      people: {
                        for (final Counterparty(:id, :name)
                            in people.data ?? const <Counterparty>[])
                          id: name,
                      },
                      oneOffs: oneOffs,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

LocalDate _dayBefore(LocalDate day) =>
    dayOf(DateTime.utc(day.year, day.month, day.day - 1));
