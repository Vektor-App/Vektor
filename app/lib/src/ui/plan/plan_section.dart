import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../app_card.dart';
import '../empty_state.dart';
import '../entry.dart';
import '../feed/feed_builder.dart';
import '../money_text.dart';
import '../payment/payment_screen.dart';
import '../payment/period_payments.dart';
import '../section.dart';
import '../theme.dart';
import 'everyday_card.dart';
import 'income_screen.dart';
import 'payments_card.dart';
import 'payout_setup_screen.dart';
import 'plan_item_name.dart';
import 'schedule_screen.dart';

/// The payouts, the payments and the everyday spending. The rest of the plan
/// comes with its phases.
class PlanSection extends StatelessWidget {
  const PlanSection({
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

    return StreamBuilder(
      stream: data.planItems,
      builder: (_, planItems) => FeedDataBuilder(
        data: data,
        timeZone: timeZone,
        builder: (context, shown) {
          final items = planItems.data;
          if (shown == null || items == null) return Section(title: texts.plan);

          final feed = shown.feed;
          final today = dayOf(shown.now);
          final schedule = planItemOf<IncomeSchedule>(items, today);
          final income = planItemOf<ExpectedIncome>(items, today);

          return Section(
            title: texts.plan,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpace.betweenCards,
              children: [
                if (schedule == null || income == null)
                  EmptyState(
                    title: texts.planStart,
                    text: texts.planStartText,
                    action: (
                      label: texts.payoutsSetUp,
                      onPressed: () => _open(
                        context,
                        PayoutSetupScreen(
                          data: data,
                          currency: currency,
                          timeZone: timeZone,
                        ),
                      ),
                    ),
                  ),
                if (schedule != null || income != null)
                  AppCard(
                    hasRows: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpace.inline,
                      children: [
                        if (schedule != null)
                          _schedule(context, schedule, shown, today),
                        if (income != null)
                          _income(context, income, shown, today),
                      ],
                    ),
                  ),
                if (feed != null && feed.current.payments.isNotEmpty)
                  PeriodPayments(
                    feed: feed,
                    items: items,
                    today: today,
                    onOpen: (payment) => _open(
                      context,
                      PaymentScreen(
                        data: data,
                        currency: currency,
                        timeZone: timeZone,
                        itemId: payment.itemId,
                        occurrence: payment.occurrence,
                      ),
                    ),
                  ),
                PaymentsCard(
                  data: data,
                  currency: currency,
                  items: items,
                  shown: shown,
                ),
                EverydayCard(
                  data: data,
                  currency: currency,
                  item: planItemOf<EverydaySpending>(items, today),
                  shown: shown,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _schedule(
    BuildContext context,
    PlanItem item,
    FeedData shown,
    LocalDate today,
  ) {
    final texts = AppLocalizations.of(context);
    final accounts = shown.accounts;
    final now =
        (item.at(today) ?? item.contentFrom(today).first) as IncomeSchedule;

    return Entry(
      title: texts.payoutDay,
      text: planItemLines<IncomeSchedule>(
        context,
        item,
        today,
        (data) => [
          texts.payoutDayOf('${data.day}'),
          ?_nameOf(accounts, data.accountId),
        ].join(', '),
      ),
      onTap: accounts.isEmpty
          ? null
          : () => _open(
              context,
              ScheduleScreen(
                data: data,
                itemId: item.id,
                schedule: now,
                accounts: accounts,
                today: today,
                nextPayout: shown.feed?.canSpend.nextExpectedPayout,
              ),
            ),
    );
  }

  Widget _income(
    BuildContext context,
    PlanItem item,
    FeedData shown,
    LocalDate today,
  ) {
    final texts = AppLocalizations.of(context);
    final next = shown.feed?.canSpend.nextExpectedPayout;
    // A late payout still gets the income of today.
    final from = next == null || next.compareTo(today) < 0 ? today : next;

    return Entry(
      title: texts.incomeExpected,
      text: planItemLines<ExpectedIncome>(
        context,
        item,
        today,
        (data) => texts.planIncomeOf(
          moneyText(context, data.usual.amount()),
          moneyText(context, data.cautious.amount()),
        ),
      ),
      onTap: () => _open(
        context,
        IncomeScreen(
          data: data,
          currency: currency,
          item: item,
          today: today,
          firstDay: shown.feed?.current.start,
          from: from,
        ),
      ),
    );
  }
}

String? _nameOf(List<Account> accounts, String id) =>
    accounts.where((account) => account.id == id).firstOrNull?.name;

void _open(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
